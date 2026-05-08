import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/web_push_logout_cleanup.dart';
import '../../widgets/constrained_content.dart';
import '../../modules/unidades_lotacao/models/galpao_model.dart';
import '../../modules/unidades_lotacao/models/governo_model.dart';
import '../../modules/unidades_lotacao/models/secretaria_adjunta_model.dart';
import '../../modules/unidades_lotacao/models/secretaria_model.dart';
import '../../modules/unidades_lotacao/models/setor_model.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../modules/unidades_lotacao/repositories/galpao_repository.dart';
import '../../modules/unidades_lotacao/repositories/governo_repository.dart';
import '../../modules/unidades_lotacao/repositories/secretaria_adjunta_repository.dart';
import '../../modules/unidades_lotacao/repositories/secretaria_repository.dart';
import '../../modules/unidades_lotacao/repositories/setor_repository.dart';
import '../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../unidades/unidade_hospitalar_form_screen.dart';
import 'governo_form_screen.dart';
import 'organograma_tree.dart'; // OrganogramaData
import 'organograma_destino_vinculo_dialog.dart';
import 'organograma_canvas_view.dart';
import 'organograma_tree_expansivel.dart';

/// Limite de requisições HTTP em paralelo ao montar o organograma (evita saturar rede/servidor).
const int _kOrganogramaLoteParalelo = 28;

/// Executa [run] em paralelo por lotes de [tamanhoLote] itens.
Future<void> _paraleloPorLotes<T>(
  List<T> itens,
  int tamanhoLote,
  Future<void> Function(T item) run,
) async {
  if (itens.isEmpty) return;
  for (var i = 0; i < itens.length; i += tamanhoLote) {
    final end = i + tamanhoLote < itens.length ? i + tamanhoLote : itens.length;
    await Future.wait(
      List<Future<void>>.generate(end - i, (j) => run(itens[i + j])),
    );
  }
}

/// Valor interno do dropdown “Outro (digitar)”.
const String _kVinculoSuperOutro = '__galpao_super_outro__';

/// Lista adjuntas, unidades e setores cadastrados sob a secretaria (organograma).
List<DropdownMenuItem<String?>> _itensVinculosSecretaria(
  OrganogramaData data,
  String secretariaId,
) {
  final out = <DropdownMenuItem<String?>>[
    const DropdownMenuItem<String?>(
      value: null,
      child: Text('Nenhum'),
    ),
  ];
  final adjuntas = data.adjuntasBySecretaria[secretariaId] ?? [];
  final unidades = data.unidadesBySecretaria[secretariaId] ?? [];

  for (final a in adjuntas) {
    if (a.id == null) continue;
    out.add(
      DropdownMenuItem<String?>(
        value: 'Secretaria Adjunta: ${a.nome}',
        child: Text(
          'Adjunta: ${a.nome}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
    for (final st in data.setoresByAdjunta[a.id!] ?? <SetorModel>[]) {
      out.add(
        DropdownMenuItem<String?>(
          value: '${a.nome} › ${st.nome}',
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Text(
              'Setor: ${st.nome}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
    }
  }

  for (final u in unidades) {
    if (u.id == null) continue;
    out.add(
      DropdownMenuItem<String?>(
        value: 'Unidade Hospitalar: ${u.nome}',
        child: Text(
          'Unidade: ${u.nome}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
    for (final st in data.setoresByUnidade[u.id!] ?? <SetorModel>[]) {
      out.add(
        DropdownMenuItem<String?>(
          value: '${u.nome} › ${st.nome}',
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Text(
              'Setor: ${st.nome}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
    }
  }

  return out;
}

class OrganogramaScreen extends StatefulWidget {
  const OrganogramaScreen({
    super.key,
    this.usuarioLogado,
    this.onAbrirMeusDados,
    this.onSair,
    this.onBack,
  });

  /// Usado para permitir edição do organograma apenas a administradores.
  final UsuarioModel? usuarioLogado;
  final VoidCallback? onAbrirMeusDados;
  final VoidCallback? onSair;

  /// Quando preenchido, o botão voltar chama este callback (ex.: tela embarcada no dashboard).
  final VoidCallback? onBack;

  @override
  State<OrganogramaScreen> createState() => _OrganogramaScreenState();
}

class _OrganogramaScreenState extends State<OrganogramaScreen> {
  /// Só administradores podem alterar o organograma (inclui vínculos e alterações).
  bool get _podeEditar => widget.usuarioLogado?.isAdministrador ?? false;

  final _governoRepo = GovernoRepository();
  final _secretariaRepo = SecretariaRepository();
  final _adjuntaRepo = SecretariaAdjuntaRepository();
  final _unidadeRepo = UnidadeHospitalarRepository();
  final _setorRepo = SetorRepository();
  final _galpaoRepo = GalpaoRepository();

  GovernoModel? _governo;
  OrganogramaData? _data;
  String? _erro;
  bool _carregando = true;
  bool _modoLote = false;

  /// `true` = lista expansível; `false` = diagrama em canvas (desenhar posições e ver ligações).
  bool _modoListaOrganograma = true;
  final Set<String> _loteSelecionados = {};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final gov = await _governoRepo.getFirst();
      if (gov == null) {
        if (!mounted) return;
        setState(() {
          _governo = null;
          _data = null;
          _carregando = false;
        });
        return;
      }
      final secretarias = await _secretariaRepo.getByGovernoId(gov.id!);
      final adjuntasBySecretaria = <String, List<SecretariaAdjuntaModel>>{};
      final unidadesBySecretaria = <String, List<UnidadeHospitalarModel>>{};
      final secretariasComId =
          secretarias.where((s) => s.id != null).map((s) => s.id!).toList();

      // Paralelo por secretaria: adjuntas e unidades ao mesmo tempo.
      await Future.wait(
        secretariasComId.map((id) async {
          final pair = await Future.wait([
            _adjuntaRepo.getBySecretariaId(id),
            _unidadeRepo.getBySecretariaId(id),
          ]);
          adjuntasBySecretaria[id] = pair[0] as List<SecretariaAdjuntaModel>;
          unidadesBySecretaria[id] = pair[1] as List<UnidadeHospitalarModel>;
        }),
      );

      final setoresByAdjunta = <String, List<SetorModel>>{};
      final adjuntasComId = adjuntasBySecretaria.values
          .expand((e) => e)
          .where((a) => a.id != null)
          .toList();
      await _paraleloPorLotes(
        adjuntasComId,
        _kOrganogramaLoteParalelo,
        (a) async {
          final id = a.id!;
          setoresByAdjunta[id] = await _setorRepo.getBySecretariaAdjuntaId(id);
        },
      );

      final setoresByUnidade = <String, List<SetorModel>>{};
      final unidadesComId = unidadesBySecretaria.values
          .expand((e) => e)
          .where((u) => u.id != null)
          .toList();
      await _paraleloPorLotes(
        unidadesComId,
        _kOrganogramaLoteParalelo,
        (u) async {
          final id = u.id!;
          setoresByUnidade[id] = await _setorRepo.getByUnidadeHospitalarId(id);
        },
      );

      final galpoesBySecretaria = <String, List<GalpaoModel>>{};
      final secretariasLogisticas = secretarias
          .where((s) => s.id != null && s.isCentroLogisticoOrganograma)
          .toList();
      await Future.wait(
        secretariasLogisticas.map((s) async {
          final id = s.id!;
          try {
            galpoesBySecretaria[id] = await _galpaoRepo.getBySecretariaId(id);
          } catch (_) {
            galpoesBySecretaria[id] = [];
          }
        }),
      );

      if (!mounted) return;
      setState(() {
        _governo = gov;
        _data = OrganogramaData(
          governo: gov,
          secretarias: secretarias,
          adjuntasBySecretaria: adjuntasBySecretaria,
          unidadesBySecretaria: unidadesBySecretaria,
          setoresByAdjunta: setoresByAdjunta,
          setoresByUnidade: setoresByUnidade,
          galpoesBySecretaria: galpoesBySecretaria,
        );
        _carregando = false;
      });
    } catch (e, st) {
      if (!mounted) return;
      setState(() {
        _erro = '$e\n$st';
        _carregando = false;
      });
    }
  }

  /// Agrupa chaves de seleção em lote (adjuntas + unidades compartilham destino: secretaria).
  String? _grupoChaveLote(String k) {
    if (k.startsWith('unidade:') || k.startsWith('adjunta:')) return 'sec';
    if (k.startsWith('secretaria:')) return 'gov';
    if (k.startsWith('setor:')) return 'setor';
    return null;
  }

  UnidadeHospitalarModel? _unidadePorId(String id) {
    if (_data == null) return null;
    for (final list in _data!.unidadesBySecretaria.values) {
      for (final u in list) {
        if (u.id == id) return u;
      }
    }
    return null;
  }

  SecretariaAdjuntaModel? _adjuntaPorId(String id) {
    if (_data == null) return null;
    for (final list in _data!.adjuntasBySecretaria.values) {
      for (final a in list) {
        if (a.id == id) return a;
      }
    }
    return null;
  }

  SecretariaModel? _secretariaPorId(String id) {
    if (_data == null) return null;
    for (final s in _data!.secretarias) {
      if (s.id == id) return s;
    }
    return null;
  }

  SetorModel? _setorPorId(String id) {
    if (_data == null) return null;
    for (final list in _data!.setoresByAdjunta.values) {
      for (final s in list) {
        if (s.id == id) return s;
      }
    }
    for (final list in _data!.setoresByUnidade.values) {
      for (final s in list) {
        if (s.id == id) return s;
      }
    }
    return null;
  }

  /// Setor deve pertencer a adjunta ou unidade desta secretaria no organograma carregado.
  bool _setorPertenceAoOrganogramaDaSecretaria(
    OrganogramaData data,
    String secretariaId,
    String setorId,
  ) {
    final adjuntas = data.adjuntasBySecretaria[secretariaId] ?? [];
    for (final a in adjuntas) {
      if (a.id == null) continue;
      for (final st in data.setoresByAdjunta[a.id!] ?? <SetorModel>[]) {
        if (st.id == setorId) return true;
      }
    }
    final unidades = data.unidadesBySecretaria[secretariaId] ?? [];
    for (final u in unidades) {
      if (u.id == null) continue;
      for (final st in data.setoresByUnidade[u.id!] ?? <SetorModel>[]) {
        if (st.id == setorId) return true;
      }
    }
    return false;
  }

  UnidadeHospitalarModel _unidadeComNovaSecretaria(
    UnidadeHospitalarModel u,
    String secretariaId, {
    String? setorOrganizacionalId,
  }) {
    return UnidadeHospitalarModel(
      id: u.id,
      secretariaId: secretariaId,
      setorOrganizacionalId: setorOrganizacionalId,
      cnes: u.cnes,
      nome: u.nome,
      cnpj: u.cnpj,
      nomeEmpresarial: u.nomeEmpresarial,
      naturezaJuridica: u.naturezaJuridica,
      cep: u.cep,
      logradouro: u.logradouro,
      numero: u.numero,
      bairro: u.bairro,
      municipio: u.municipio,
      uf: u.uf,
      complemento: u.complemento,
      classificacaoEstabelecimento: u.classificacaoEstabelecimento,
      gestao: u.gestao,
      tipoEstrutura: u.tipoEstrutura,
      latitude: u.latitude,
      longitude: u.longitude,
      responsavelTecnico: u.responsavelTecnico,
      telefone: u.telefone,
      email: u.email,
      cadastradoEm: u.cadastradoEm,
      atualizacaoBaseLocal: u.atualizacaoBaseLocal,
      ultimaAtualizacaoNacional: u.ultimaAtualizacaoNacional,
      horarioFuncionamento: u.horarioFuncionamento,
      dataDesativacao: u.dataDesativacao,
      motivoDesativacao: u.motivoDesativacao,
      logoUrl: u.logoUrl,
      sigla: u.sigla,
      descricao: u.descricao,
    );
  }

  Future<void> _cadastrarOuEditarGoverno({GovernoModel? gov}) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => GovernoFormScreen(
          governo: gov ?? _governo,
          onSaved: _carregar,
        ),
      ),
    );
    if (ok == true && mounted) _carregar();
  }

  Future<void> _adicionarSecretaria() async {
    if (_governo?.id == null) return;
    final nomeCtrl = TextEditingController();
    final siglaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nova Secretaria'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome'),
                autofocus: true),
            const SizedBox(height: 12),
            TextField(
                controller: siglaCtrl,
                decoration:
                    const InputDecoration(labelText: 'Sigla (opcional)')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (nomeCtrl.text.trim().isEmpty) return;
              Navigator.pop(context, true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _secretariaRepo.insert(SecretariaModel(
        governoId: _governo!.id,
        nome: nomeCtrl.text.trim(),
        sigla: siglaCtrl.text.trim().isEmpty ? null : siglaCtrl.text.trim(),
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Secretaria adicionada')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _onAddFilhoSecretaria(SecretariaModel secretaria) async {
    if (secretaria.isCentroLogisticoOrganograma) {
      await _dialogGalpao(centro: secretaria);
      return;
    }
    await _escolherAdjuntaOuUnidade(secretaria);
  }

  Future<void> _escolherAdjuntaOuUnidade(SecretariaModel secretaria) async {
    final escolha = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adicionar sob esta Secretaria'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: const Text('Secretaria Adjunta'),
                onTap: () => Navigator.pop(context, 'adjunta')),
            ListTile(
                leading: const Icon(Icons.business),
                title: const Text('Unidade Hospitalar'),
                onTap: () => Navigator.pop(context, 'unidade')),
          ],
        ),
      ),
    );
    if (escolha == 'adjunta' && mounted) _adicionarAdjunta(secretaria.id!);
    if (escolha == 'unidade' && mounted) _adicionarUnidade(secretaria);
  }

  Future<void> _dialogGalpao({
    required SecretariaModel centro,
    GalpaoModel? existente,
  }) async {
    if (_data == null || !mounted) return;
    final numCtrl = TextEditingController(text: existente?.numero ?? '');
    final tipoCtrl =
        TextEditingController(text: existente?.tipoArmazenamento ?? '');
    final superOutroCtrl = TextEditingController();
    final opcoesVinculo = _data!.secretarias
        .where((s) => s.id != null && s.id != centro.id)
        .toList();

    String? vinculoSecretariaId = existente?.vinculoSecretariaId;
    String? selSuper;

    if (existente != null) {
      final sid = existente.vinculoSecretariaId;
      final sup = existente.vinculoSuperintendencia?.trim();
      if (sid != null && sup != null && sup.isNotEmpty) {
        final itens = _itensVinculosSecretaria(_data!, sid);
        final permitidos = <String>{
          for (final i in itens)
            if (i.value != null) i.value!,
        };
        if (permitidos.contains(sup)) {
          selSuper = sup;
        } else {
          selSuper = _kVinculoSuperOutro;
          superOutroCtrl.text = sup;
        }
      }
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final itensSuper = vinculoSecretariaId != null
                ? _itensVinculosSecretaria(_data!, vinculoSecretariaId!)
                : <DropdownMenuItem<String?>>[];
            var itensSuperComOutro = <DropdownMenuItem<String?>>[
              ...itensSuper,
              const DropdownMenuItem<String?>(
                value: _kVinculoSuperOutro,
                child: Text('Outro (digitar…)'),
              ),
            ];
            if (selSuper != null &&
                selSuper != _kVinculoSuperOutro &&
                !itensSuperComOutro.any((e) => e.value == selSuper)) {
              itensSuperComOutro = [
                itensSuperComOutro.first,
                DropdownMenuItem<String?>(
                  value: selSuper,
                  child: Text(
                    '(salvo) $selSuper',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...itensSuperComOutro.skip(1),
              ];
            }

            return AlertDialog(
              title: Text(existente == null
                  ? 'Novo galpão — ${centro.nome}'
                  : 'Editar galpão'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: numCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Número / identificação do galpão',
                        hintText: 'Ex.: 6 ou Galpão 6',
                      ),
                      autofocus: existente == null,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tipoCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de armazenamento',
                        hintText:
                            'Ex.: Medicamentos, Equipamentos hospitalares',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      // ignore: deprecated_member_use — valor controlado pelo StatefulBuilder
                      value: vinculoSecretariaId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Vincular à secretaria (ex.: Saúde)',
                        helperText:
                            'Opcional: define a qual secretaria este armazenamento atende',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Nenhuma'),
                        ),
                        ...opcoesVinculo.map(
                          (s) => DropdownMenuItem<String?>(
                            value: s.id,
                            child: Text(
                              s.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => setLocal(() {
                        vinculoSecretariaId = v;
                        selSuper = null;
                        superOutroCtrl.clear();
                      }),
                    ),
                    if (vinculoSecretariaId != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Vínculo na secretaria selecionada',
                        style: Theme.of(ctx).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Adjuntas, unidades e setores já cadastrados no organograma dessa secretaria.',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: Theme.of(ctx).colorScheme.outline,
                            ),
                      ),
                      const SizedBox(height: 8),
                      if (itensSuper.length <= 1)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Nenhuma adjunta, unidade ou setor encontrado sob esta secretaria no organograma. '
                            'Cadastre-os no organograma ou use “Outro (digitar…)”.',
                            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(ctx).colorScheme.error,
                                ),
                          ),
                        ),
                      DropdownButtonFormField<String?>(
                        // ignore: deprecated_member_use
                        value: selSuper,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Superintendência / setor (opcional)',
                          helperText:
                              'Escolha um vínculo ou “Outro” para texto livre',
                        ),
                        items: itensSuperComOutro,
                        onChanged: (v) => setLocal(() {
                          selSuper = v;
                          if (v != _kVinculoSuperOutro) {
                            superOutroCtrl.clear();
                          }
                        }),
                      ),
                      if (selSuper == _kVinculoSuperOutro) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: superOutroCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Descreva o vínculo',
                            hintText:
                                'Ex.: Superintendência de Gestão Hospitalar',
                          ),
                          maxLines: 2,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    if (numCtrl.text.trim().isEmpty ||
                        tipoCtrl.text.trim().isEmpty) {
                      return;
                    }
                    if (vinculoSecretariaId != null &&
                        selSuper == _kVinculoSuperOutro &&
                        superOutroCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Preencha o vínculo ou escolha outra opção.',
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(ctx, true);
                  },
                  child: Text(existente == null ? 'Cadastrar' : 'Salvar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok != true || !mounted) return;

    String? supFinal;
    if (vinculoSecretariaId == null) {
      supFinal = null;
    } else if (selSuper == null || selSuper == '') {
      supFinal = null;
    } else if (selSuper == _kVinculoSuperOutro) {
      supFinal = superOutroCtrl.text.trim().isEmpty
          ? null
          : superOutroCtrl.text.trim();
    } else {
      supFinal = selSuper;
    }

    try {
      if (existente == null) {
        await _galpaoRepo.insert(GalpaoModel(
          secretariaId: centro.id!,
          numero: numCtrl.text.trim(),
          tipoArmazenamento: tipoCtrl.text.trim(),
          vinculoSecretariaId: vinculoSecretariaId,
          vinculoSuperintendencia: supFinal,
        ));
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Galpão cadastrado')));
        }
      } else {
        await _galpaoRepo.update(GalpaoModel(
          id: existente.id,
          secretariaId: existente.secretariaId,
          numero: numCtrl.text.trim(),
          tipoArmazenamento: tipoCtrl.text.trim(),
          vinculoSecretariaId: vinculoSecretariaId,
          vinculoSuperintendencia: supFinal,
        ));
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Galpão atualizado')));
        }
      }
      _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao salvar galpão: $e')));
      }
    }
  }

  Future<void> _editarGalpao(GalpaoModel g) async {
    if (_data == null) return;
    SecretariaModel? centro;
    for (final s in _data!.secretarias) {
      if (s.id == g.secretariaId) {
        centro = s;
        break;
      }
    }
    if (centro?.id == null) return;
    await _dialogGalpao(centro: centro!, existente: g);
  }

  Future<void> _excluirGalpao(GalpaoModel g) async {
    if (g.id == null) return;
    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir galpão?'),
        content: Text('Remover o galpão ${g.numero} (${g.tipoArmazenamento})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (conf != true || !mounted) return;
    try {
      await _galpaoRepo.delete(g.id!);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Galpão removido')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _adicionarAdjunta(String secretariaId) async {
    final nomeCtrl = TextEditingController();
    final siglaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nova Secretaria Adjunta'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome'),
                autofocus: true),
            const SizedBox(height: 12),
            TextField(
                controller: siglaCtrl,
                decoration:
                    const InputDecoration(labelText: 'Sigla (opcional)')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                if (nomeCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _adjuntaRepo.insert(SecretariaAdjuntaModel(
        secretariaId: secretariaId,
        nome: nomeCtrl.text.trim(),
        sigla: siglaCtrl.text.trim().isEmpty ? null : siglaCtrl.text.trim(),
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Secretaria Adjunta adicionada')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _adicionarUnidade(SecretariaModel secretaria) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => UnidadeHospitalarFormScreen(
          unidade:
              UnidadeHospitalarModel(secretariaId: secretaria.id!, nome: ''),
          onSaved: _carregar,
        ),
      ),
    );
    if (ok == true && mounted) _carregar();
  }

  Future<void> _adicionarSetor(String parentId, bool isAdjunta) async {
    final nomeCtrl = TextEditingController();
    final siglaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isAdjunta
            ? 'Novo Setor (Secretaria Adjunta)'
            : 'Novo Setor (Unidade)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome'),
                autofocus: true),
            const SizedBox(height: 12),
            TextField(
                controller: siglaCtrl,
                decoration:
                    const InputDecoration(labelText: 'Sigla (opcional)')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                if (nomeCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _setorRepo.insert(SetorModel(
        nome: nomeCtrl.text.trim(),
        sigla: siglaCtrl.text.trim().isEmpty ? null : siglaCtrl.text.trim(),
        secretariaAdjuntaId: isAdjunta ? parentId : null,
        unidadeHospitalarId: isAdjunta ? null : parentId,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Setor adicionado')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _editarSecretaria(SecretariaModel s) async {
    final nomeCtrl = TextEditingController(text: s.nome);
    final siglaCtrl = TextEditingController(text: s.sigla ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar Secretaria'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome')),
            const SizedBox(height: 12),
            TextField(
                controller: siglaCtrl,
                decoration: const InputDecoration(labelText: 'Sigla')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                if (nomeCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !mounted || s.id == null) return;
    try {
      await _secretariaRepo.update(SecretariaModel(
          id: s.id,
          governoId: s.governoId,
          nome: nomeCtrl.text.trim(),
          sigla: siglaCtrl.text.trim().isEmpty ? null : siglaCtrl.text.trim(),
          descricao: s.descricao,
          organogramaModo: s.organogramaModo));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Secretaria atualizada')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _editarAdjunta(SecretariaAdjuntaModel a) async {
    final nomeCtrl = TextEditingController(text: a.nome);
    final siglaCtrl = TextEditingController(text: a.sigla ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar Secretaria Adjunta'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome')),
            const SizedBox(height: 12),
            TextField(
                controller: siglaCtrl,
                decoration: const InputDecoration(labelText: 'Sigla')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                if (nomeCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !mounted || a.id == null) return;
    try {
      await _adjuntaRepo.update(SecretariaAdjuntaModel(
          id: a.id,
          secretariaId: a.secretariaId,
          nome: nomeCtrl.text.trim(),
          sigla: siglaCtrl.text.trim().isEmpty ? null : siglaCtrl.text.trim(),
          descricao: a.descricao));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Atualizada')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _editarUnidade(UnidadeHospitalarModel u) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (context) =>
              UnidadeHospitalarFormScreen(unidade: u, onSaved: _carregar)),
    );
    if (ok == true && mounted) _carregar();
  }

  Future<void> _editarSetor(SetorModel s) async {
    final nomeCtrl = TextEditingController(text: s.nome);
    final siglaCtrl = TextEditingController(text: s.sigla ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar Setor'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome')),
            const SizedBox(height: 12),
            TextField(
                controller: siglaCtrl,
                decoration: const InputDecoration(labelText: 'Sigla')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                if (nomeCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !mounted || s.id == null) return;
    try {
      await _setorRepo.update(SetorModel(
          id: s.id,
          nome: nomeCtrl.text.trim(),
          sigla: siglaCtrl.text.trim().isEmpty ? null : siglaCtrl.text.trim(),
          descricao: s.descricao,
          secretariaAdjuntaId: s.secretariaAdjuntaId,
          unidadeHospitalarId: s.unidadeHospitalarId));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Setor atualizado')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _alterarVinculoSecretaria(SecretariaModel s) async {
    final governos = await _governoRepo.getAll();
    if (!mounted) return;
    if (governos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhum Governo cadastrado')));
      return;
    }
    final g = await showDialog<GovernoModel>(
      context: context,
      builder: (context) => _DialogoBuscaGovernos(governos: governos),
    );
    if (g == null || !mounted || s.id == null) return;
    try {
      await _secretariaRepo.update(SecretariaModel(
          id: s.id,
          governoId: g.id,
          nome: s.nome,
          sigla: s.sigla,
          descricao: s.descricao,
          organogramaModo: s.organogramaModo));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Vínculo atualizado')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _alterarVinculoAdjunta(SecretariaAdjuntaModel a) async {
    if (_data == null || _data!.secretarias.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma Secretaria disponível')));
      return;
    }
    final dest = await showDestinoVinculoSecretariaSetorDialog(
      context,
      _data!,
      title: 'Alterar vínculo da Secretaria Adjunta',
    );
    if (dest == null || !mounted || a.id == null) return;
    try {
      await _adjuntaRepo.update(SecretariaAdjuntaModel(
          id: a.id,
          secretariaId: dest.secretariaId,
          nome: a.nome,
          sigla: a.sigla,
          descricao: a.descricao));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Vínculo atualizado')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _alterarVinculoUnidade(UnidadeHospitalarModel u) async {
    if (_data == null || _data!.secretarias.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma Secretaria disponível')));
      return;
    }
    final dest = await showDestinoVinculoSecretariaSetorDialog(
      context,
      _data!,
      title: 'Alterar vínculo da Unidade',
    );
    if (dest == null || !mounted || u.id == null) return;
    if (dest.setorId != null &&
        !_setorPertenceAoOrganogramaDaSecretaria(
            _data!, dest.secretariaId, dest.setorId!)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Setor inválido para esta secretaria. Recarregue o organograma.'),
        ),
      );
      return;
    }
    try {
      final atual = _unidadeComNovaSecretaria(
        u,
        dest.secretariaId,
        setorOrganizacionalId: dest.setorId,
      );
      await _unidadeRepo.update(atual);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Vínculo atualizado')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _alterarVinculoSetor(SetorModel setor) async {
    final adjuntas = await _adjuntaRepo.getAll();
    final unidades = await _unidadeRepo.getAll();
    if (!mounted) return;
    if (adjuntas.isEmpty && unidades.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Nenhuma Secretaria Adjunta ou Unidade disponível')));
      return;
    }
    final escolha = await showDialog<String>(
      context: context,
      builder: (context) => _DialogoBuscaParentSetor(
        adjuntas: adjuntas,
        unidades: unidades,
      ),
    );
    if (escolha == null || !mounted || setor.id == null) return;
    final parts = escolha.split(':');
    if (parts.length != 2) return;
    final isAdjunta = parts[0] == 'adjunta';
    final parentId = parts[1];
    try {
      await _setorRepo.update(SetorModel(
          id: setor.id,
          nome: setor.nome,
          sigla: setor.sigla,
          descricao: setor.descricao,
          secretariaAdjuntaId: isAdjunta ? parentId : null,
          unidadeHospitalarId: isAdjunta ? null : parentId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Vínculo do setor atualizado')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  void _onToggleLote(String key, bool selected) {
    setState(() {
      if (selected) {
        _loteSelecionados.add(key);
      } else {
        _loteSelecionados.remove(key);
      }
    });
  }

  /// Garante que o [showDialog] de carregamento já está na pilha antes de
  /// operações assíncronas (evita `pop` remover a rota errada).
  Future<void> _mostrarDialogoCarregando() async {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (c) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Text('Atualizando…', style: Theme.of(c).textTheme.bodyLarge),
            ],
          ),
        ),
      ),
    );
    await SchedulerBinding.instance.endOfFrame;
  }

  void _fecharDialogoCarregandoSePossivel() {
    if (!mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    if (nav.canPop()) {
      nav.pop();
    }
  }

  /// Seleciona todos os setores do organograma (para vínculo em lote).
  void _selecionarTodosSetores() {
    if (_data == null) return;
    final chaves = <String>{};
    for (final list in _data!.setoresByAdjunta.values) {
      for (final s in list) {
        if (s.id != null) chaves.add('setor:${s.id}');
      }
    }
    for (final list in _data!.setoresByUnidade.values) {
      for (final s in list) {
        if (s.id != null) chaves.add('setor:${s.id}');
      }
    }
    if (chaves.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum setor cadastrado no organograma.'),
        ),
      );
      return;
    }
    setState(() {
      _loteSelecionados
        ..clear()
        ..addAll(chaves);
    });
  }

  Future<void> _vincularSelecionadosEmLote() async {
    if (_data == null || _loteSelecionados.isEmpty) return;
    final keys = _loteSelecionados.toList();
    final g0 = _grupoChaveLote(keys.first);
    if (g0 == null) return;
    for (final k in keys) {
      if (_grupoChaveLote(k) != g0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Selecione apenas adjuntas e/ou unidades, ou só secretarias, ou só setores.',
            ),
          ),
        );
        return;
      }
    }

    if (g0 == 'sec') {
      if (_data == null || _data!.secretarias.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Nenhuma Secretaria disponível')));
        return;
      }
      final dest = await showDestinoVinculoSecretariaSetorDialog(
        context,
        _data!,
        title: 'Vincular em lote',
      );
      if (dest == null || !mounted) return;
      if (dest.setorId != null &&
          !_setorPertenceAoOrganogramaDaSecretaria(
              _data!, dest.secretariaId, dest.setorId!)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Setor inválido para esta secretaria. Recarregue o organograma.',
            ),
          ),
        );
        return;
      }
      await _mostrarDialogoCarregando();
      var ok = 0;
      var erros = 0;
      try {
        for (final k in keys) {
          if (k.startsWith('unidade:')) {
            final id = k.substring('unidade:'.length);
            final u = _unidadePorId(id);
            if (u != null) {
              try {
                await _unidadeRepo.update(_unidadeComNovaSecretaria(
                  u,
                  dest.secretariaId,
                  setorOrganizacionalId: dest.setorId,
                ));
                ok++;
              } catch (_) {
                erros++;
              }
            }
          } else if (k.startsWith('adjunta:')) {
            final id = k.substring('adjunta:'.length);
            final a = _adjuntaPorId(id);
            if (a != null && a.id != null) {
              try {
                await _adjuntaRepo.update(SecretariaAdjuntaModel(
                  id: a.id,
                  secretariaId: dest.secretariaId,
                  nome: a.nome,
                  sigla: a.sigla,
                  descricao: a.descricao,
                ));
                ok++;
              } catch (_) {
                erros++;
              }
            }
          }
        }
      } finally {
        _fecharDialogoCarregandoSePossivel();
      }
      if (!mounted) return;
      setState(() {
        _loteSelecionados.clear();
        _modoLote = false;
      });
      await _carregar();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            erros > 0
                ? 'Vínculos atualizados: $ok. Falhas: $erros.'
                : 'Vínculos atualizados: $ok.',
          ),
        ),
      );
      return;
    }

    if (g0 == 'gov') {
      final governos = await _governoRepo.getAll();
      if (!mounted) return;
      if (governos.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Nenhum Governo cadastrado')));
        return;
      }
      final dest = await showDialog<GovernoModel>(
        context: context,
        builder: (c) => _DialogoBuscaGovernos(governos: governos),
      );
      if (dest == null || !mounted || dest.id == null) return;
      await _mostrarDialogoCarregando();
      var ok = 0;
      var erros = 0;
      try {
        for (final k in keys) {
          if (!k.startsWith('secretaria:')) continue;
          final id = k.substring('secretaria:'.length);
          final s = _secretariaPorId(id);
          if (s != null && s.id != null) {
            try {
              await _secretariaRepo.update(SecretariaModel(
                id: s.id,
                governoId: dest.id,
                nome: s.nome,
                sigla: s.sigla,
                descricao: s.descricao,
                organogramaModo: s.organogramaModo,
              ));
              ok++;
            } catch (_) {
              erros++;
            }
          }
        }
      } finally {
        _fecharDialogoCarregandoSePossivel();
      }
      if (!mounted) return;
      setState(() {
        _loteSelecionados.clear();
        _modoLote = false;
      });
      await _carregar();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            erros > 0
                ? 'Vínculos atualizados: $ok. Falhas: $erros.'
                : 'Vínculos atualizados: $ok.',
          ),
        ),
      );
      return;
    }

    if (g0 == 'setor') {
      final adjuntas = await _adjuntaRepo.getAll();
      final unidades = await _unidadeRepo.getAll();
      if (!mounted) return;
      if (adjuntas.isEmpty && unidades.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Nenhuma Secretaria Adjunta ou Unidade disponível')));
        return;
      }
      final escolha = await showDialog<String>(
        context: context,
        builder: (c) => _DialogoBuscaParentSetor(
          adjuntas: adjuntas,
          unidades: unidades,
        ),
      );
      if (escolha == null || !mounted) return;
      final parts = escolha.split(':');
      if (parts.length != 2) return;
      final isAdjunta = parts[0] == 'adjunta';
      final parentId = parts[1];
      await _mostrarDialogoCarregando();
      var ok = 0;
      var erros = 0;
      try {
        for (final k in keys) {
          if (!k.startsWith('setor:')) continue;
          final id = k.substring('setor:'.length);
          final s = _setorPorId(id);
          if (s != null && s.id != null) {
            try {
              await _setorRepo.update(SetorModel(
                id: s.id,
                nome: s.nome,
                sigla: s.sigla,
                descricao: s.descricao,
                secretariaAdjuntaId: isAdjunta ? parentId : null,
                unidadeHospitalarId: isAdjunta ? null : parentId,
              ));
              ok++;
            } catch (_) {
              erros++;
            }
          }
        }
      } finally {
        _fecharDialogoCarregandoSePossivel();
      }
      if (!mounted) return;
      setState(() {
        _loteSelecionados.clear();
        _modoLote = false;
      });
      await _carregar();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            erros > 0
                ? 'Vínculos atualizados: $ok. Falhas: $erros.'
                : 'Vínculos atualizados: $ok.',
          ),
        ),
      );
    }
  }

  Widget _barraSelecaoLote() {
    final n = _loteSelecionados.length;
    final theme = Theme.of(context);
    return Material(
      elevation: 6,
      color: theme.colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 120, maxWidth: 220),
                  child: Text(
                    '$n selecionado${n == 1 ? '' : 's'}',
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: _selecionarTodosSetores,
                  child: const Text('Todos os setores'),
                ),
                TextButton(
                  onPressed: () => setState(() => _loteSelecionados.clear()),
                  child: const Text('Limpar'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _vincularSelecionadosEmLote,
                  icon: const Icon(Icons.link, size: 20),
                  label: const Text('Vincular a…'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Organograma'),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: widget.onBack ?? () => Navigator.of(context).pop()),
        actions: [
          if (widget.onAbrirMeusDados != null)
            IconButton(
                icon: const Icon(Icons.person),
                tooltip: 'Meus dados',
                onPressed: widget.onAbrirMeusDados),
          if (!_modoLote)
            IconButton(
              icon: Icon(_modoListaOrganograma
                  ? Icons.polyline_outlined
                  : Icons.view_list_outlined),
              tooltip:
                  _modoListaOrganograma ? 'Ver diagrama (canvas)' : 'Ver lista',
              onPressed: () {
                setState(() => _modoListaOrganograma = !_modoListaOrganograma);
              },
            ),
          if (_podeEditar)
            IconButton(
              icon: Icon(
                  _modoLote ? Icons.checklist_rtl : Icons.checklist_outlined),
              tooltip: _modoLote ? 'Sair do modo em lote' : 'Seleção em lote',
              onPressed: () {
                setState(() {
                  _modoLote = !_modoLote;
                  if (!_modoLote) _loteSelecionados.clear();
                  if (_modoLote) _modoListaOrganograma = true;
                });
              },
            ),
          IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _carregando ? null : _carregar),
          if (widget.onSair != null)
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await limparInscricoesPushWebAntesDoLogout();
                await Supabase.instance.client.auth.signOut();
                widget.onSair?.call();
              },
            ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? ConstrainedContent(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 48, color: Colors.red),
                          const SizedBox(height: 16),
                          Text('Erro ao carregar',
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          Expanded(
                              child: SingleChildScrollView(
                                  child: SelectableText(_erro!,
                                      style: const TextStyle(fontSize: 12)))),
                        ],
                      ),
                    ),
                  ),
                )
              : _governo == null
                  ? ConstrainedContent(child: _buildCadastreGoverno())
                  : _data == null
                      ? const Center(child: CircularProgressIndicator())
                      : ColoredBox(
                          color: const Color(0xFFF0F4F8),
                          child: ConstrainedContent(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _modoListaOrganograma
                                      ? OrganogramaTreeExpansivel(
                                          data: _data!,
                                          governoRepo: _governoRepo,
                                          unidadeRepo: _unidadeRepo,
                                          modoSelecaoLote:
                                              _podeEditar && _modoLote,
                                          selecionadosLote: _loteSelecionados,
                                          onToggleSelecaoLote:
                                              _podeEditar && _modoLote
                                                  ? _onToggleLote
                                                  : null,
                                          somenteLeitura: !_podeEditar,
                                          onGovernoEdit: _podeEditar
                                              ? () => _cadastrarOuEditarGoverno(
                                                  gov: _governo)
                                              : null,
                                          onAddSecretaria: _podeEditar
                                              ? _adicionarSecretaria
                                              : null,
                                          onAddFilhoSecretaria: _podeEditar
                                              ? _onAddFilhoSecretaria
                                              : null,
                                          onGalpaoEdit: _podeEditar
                                              ? _editarGalpao
                                              : null,
                                          onGalpaoDelete: _podeEditar
                                              ? _excluirGalpao
                                              : null,
                                          onSecretariaEdit: _podeEditar
                                              ? _editarSecretaria
                                              : null,
                                          onAdjuntaEdit: _podeEditar
                                              ? _editarAdjunta
                                              : null,
                                          onUnidadeEdit: _podeEditar
                                              ? _editarUnidade
                                              : null,
                                          onSetorAdd: _podeEditar
                                              ? _adicionarSetor
                                              : null,
                                          onSetorEdit:
                                              _podeEditar ? _editarSetor : null,
                                          onAlterarVinculoSecretaria:
                                              _podeEditar
                                                  ? _alterarVinculoSecretaria
                                                  : null,
                                          onAlterarVinculoAdjunta: _podeEditar
                                              ? _alterarVinculoAdjunta
                                              : null,
                                          onAlterarVinculoUnidade: _podeEditar
                                              ? _alterarVinculoUnidade
                                              : null,
                                          onAlterarVinculoSetor: _podeEditar
                                              ? _alterarVinculoSetor
                                              : null,
                                        )
                                      : OrganogramaCanvasView(
                                          data: _data!,
                                          somenteLeitura: !_podeEditar,
                                          onGovernoEdit: _podeEditar
                                              ? () => _cadastrarOuEditarGoverno(
                                                  gov: _governo)
                                              : null,
                                          onAddSecretaria: _podeEditar
                                              ? _adicionarSecretaria
                                              : null,
                                          onAddFilhoSecretaria: _podeEditar
                                              ? _onAddFilhoSecretaria
                                              : null,
                                          onGalpaoEdit: _podeEditar
                                              ? _editarGalpao
                                              : null,
                                          onGalpaoDelete: _podeEditar
                                              ? _excluirGalpao
                                              : null,
                                          onSecretariaEdit: _podeEditar
                                              ? _editarSecretaria
                                              : null,
                                          onAdjuntaEdit: _podeEditar
                                              ? _editarAdjunta
                                              : null,
                                          onUnidadeEdit: _podeEditar
                                              ? _editarUnidade
                                              : null,
                                          onSetorAdd: _podeEditar
                                              ? _adicionarSetor
                                              : null,
                                          onSetorEdit:
                                              _podeEditar ? _editarSetor : null,
                                          onAlterarVinculoSecretaria:
                                              _podeEditar
                                                  ? _alterarVinculoSecretaria
                                                  : null,
                                          onAlterarVinculoAdjunta: _podeEditar
                                              ? _alterarVinculoAdjunta
                                              : null,
                                          onAlterarVinculoUnidade: _podeEditar
                                              ? _alterarVinculoUnidade
                                              : null,
                                          onAlterarVinculoSetor: _podeEditar
                                              ? _alterarVinculoSetor
                                              : null,
                                        ),
                                ),
                                if (_podeEditar &&
                                    _modoLote &&
                                    _loteSelecionados.isNotEmpty)
                                  _barraSelecaoLote(),
                              ],
                            ),
                          ),
                        ),
    );
  }

  Widget _buildCadastreGoverno() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.account_balance,
                size: 80,
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.6)),
            const SizedBox(height: 24),
            Text('Cadastre o Governo primeiro',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text(
              'O Governo é a raiz do organograma. Depois você adiciona Secretarias, Secretarias Adjuntas, Unidades Hospitalares e Setores.',
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(color: Colors.grey[700]),
              textAlign: TextAlign.center,
            ),
            if (!_podeEditar) ...[
              const SizedBox(height: 20),
              Card(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline,
                          color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Somente administradores podem cadastrar o Governo e editar o organograma.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_podeEditar) ...[
              const SizedBox(height: 32),
              FilledButton.icon(
                  onPressed: () => _cadastrarOuEditarGoverno(),
                  icon: const Icon(Icons.add),
                  label: const Text('Cadastrar Governo')),
            ],
          ],
        ),
      ),
    );
  }
}

class _DialogoBuscaGovernos extends StatefulWidget {
  const _DialogoBuscaGovernos({required this.governos});
  final List<GovernoModel> governos;

  @override
  State<_DialogoBuscaGovernos> createState() => _DialogoBuscaGovernosState();
}

class _DialogoBuscaGovernosState extends State<_DialogoBuscaGovernos> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<GovernoModel> get _filtrados {
    final q = _controller.text.trim().toLowerCase();
    if (q.isEmpty) return widget.governos;
    return widget.governos.where((g) {
      final nome = g.nome.toLowerCase();
      final sigla = (g.sigla ?? '').toLowerCase();
      return nome.contains(q) || sigla.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Escolher governo'),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                hintText: 'Buscar por nome ou sigla…',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _filtrados.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhum governo encontrado.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _filtrados.length,
                      itemBuilder: (context, i) {
                        final g = _filtrados[i];
                        return ListTile(
                          title: Text(g.nome),
                          subtitle: g.sigla != null && g.sigla!.isNotEmpty
                              ? Text(g.sigla!)
                              : null,
                          onTap: () => Navigator.pop(context, g),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

class _DialogoBuscaParentSetor extends StatefulWidget {
  const _DialogoBuscaParentSetor({
    required this.adjuntas,
    required this.unidades,
  });

  final List<SecretariaAdjuntaModel> adjuntas;
  final List<UnidadeHospitalarModel> unidades;

  @override
  State<_DialogoBuscaParentSetor> createState() =>
      _DialogoBuscaParentSetorState();
}

class _DialogoBuscaParentSetorState extends State<_DialogoBuscaParentSetor> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<SecretariaAdjuntaModel> get _adjFiltradas {
    final q = _controller.text.trim().toLowerCase();
    if (q.isEmpty) return widget.adjuntas;
    return widget.adjuntas
        .where((a) => a.nome.toLowerCase().contains(q))
        .toList();
  }

  List<UnidadeHospitalarModel> get _uniFiltradas {
    final q = _controller.text.trim().toLowerCase();
    if (q.isEmpty) return widget.unidades;
    return widget.unidades.where((u) {
      final nome = u.nome.toLowerCase();
      final sigla = (u.sigla ?? '').toLowerCase();
      final cnes = (u.cnes ?? '').toLowerCase();
      return nome.contains(q) || sigla.contains(q) || cnes.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Alterar vínculo do Setor'),
      content: SizedBox(
        width: 440,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                hintText: 'Buscar adjunta ou unidade…',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_adjFiltradas.isNotEmpty) ...[
                      Text(
                        'Secretarias adjuntas',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ..._adjFiltradas.map((a) {
                        if (a.id == null) return const SizedBox.shrink();
                        return ListTile(
                          dense: true,
                          title: Text(
                            a.nome,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: a.sigla != null && a.sigla!.isNotEmpty
                              ? Text(a.sigla!)
                              : null,
                          onTap: () =>
                              Navigator.pop(context, 'adjunta:${a.id}'),
                        );
                      }),
                    ],
                    if (_uniFiltradas.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Unidades hospitalares',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ..._uniFiltradas.map((u) {
                        if (u.id == null) return const SizedBox.shrink();
                        return ListTile(
                          dense: true,
                          title: Text(
                            u.nome,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            u.cnes ?? u.sigla ?? u.municipio ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () =>
                              Navigator.pop(context, 'unidade:${u.id}'),
                        );
                      }),
                    ],
                    if (_adjFiltradas.isEmpty && _uniFiltradas.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: Center(
                          child: Text(
                            'Nenhum resultado.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
