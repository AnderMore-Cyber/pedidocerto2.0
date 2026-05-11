import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_cadastro_dto_factory.dart';
import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_models.dart';
import '../domain/paciente_classificacao_etaria_vinculo_liminar.dart';
import 'sis_liminar_theme.dart';
import 'widgets/liminar_vara_tjmt_picker_dialog.dart';

/// Assessor altera comarca e vara de registro; observação obrigatória e registro no histórico.
Future<void> showLiminarTrocarVaraComarcaDialog({
  required BuildContext context,
  required LiminaresRepository repo,
  required Liminar liminar,
  UsuarioModel? usuarioLogado,
  required VoidCallback onConcluido,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _TrocarVaraBody(
      repo: repo,
      liminar: liminar,
      usuarioLogado: usuarioLogado,
      onConcluido: () {
        Navigator.pop(ctx);
        onConcluido();
      },
    ),
  );
}

class _TrocarVaraBody extends StatefulWidget {
  const _TrocarVaraBody({
    required this.repo,
    required this.liminar,
    required this.onConcluido,
    this.usuarioLogado,
  });

  final LiminaresRepository repo;
  final Liminar liminar;
  final UsuarioModel? usuarioLogado;
  final VoidCallback onConcluido;

  @override
  State<_TrocarVaraBody> createState() => _TrocarVaraBodyState();
}

class _TrocarVaraBodyState extends State<_TrocarVaraBody> {
  bool _carregando = true;
  bool _carregandoVaras = false;
  String? _erro;

  List<LiminarComarcaTjmt> _comarcas = [];
  Map<String, bool> _comarcaTemVaras = {};
  List<LiminarVaraTjmt> _varas = [];

  String? _comarcaId;
  String? _varaId;
  final _varaLivre = TextEditingController();
  final _filtroComarcaBusca = TextEditingController();
  final _obs = TextEditingController();

  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _varaLivre.dispose();
    _filtroComarcaBusca.dispose();
    _obs.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final list = await widget.repo.listarComarcasTjMt();
      final mapa = await widget.repo.mapaComarcasTjmtTemVarasCadastradas(comarcas: list);
      if (!mounted) return;
      setState(() {
        _comarcas = list;
        _comarcaTemVaras = mapa;
        _carregando = false;
      });
      await _alinharComLiminarAtual();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = '$e';
          _carregando = false;
        });
      }
    }
  }

  Future<void> _alinharComLiminarAtual() async {
    final l = widget.liminar;
    final comAlvo = l.comarca.trim().toLowerCase();
    LiminarComarcaTjmt? comMatch;
    for (final c in _comarcas) {
      if (c.rotulo.trim().toLowerCase() == comAlvo) {
        comMatch = c;
        break;
      }
    }
    if (comMatch != null) {
      await _onComarcaChanged(comMatch.id);
      if (!mounted) return;
      final varaNome = l.vara.trim();
      if (_varas.isNotEmpty) {
        LiminarVaraTjmt? vMatch;
        for (final v in _varas) {
          if (v.nome.trim() == varaNome) {
            vMatch = v;
            break;
          }
        }
        setState(() {
          if (vMatch != null) {
            _varaId = vMatch.id;
          } else {
            _varaLivre.text = varaNome;
          }
        });
      } else {
        setState(() => _varaLivre.text = varaNome);
      }
    } else {
      setState(() => _varaLivre.text = l.vara.trim());
    }
  }

  Future<void> _onComarcaChanged(String? id) async {
    LiminarComarcaTjmt? com;
    if (id != null) {
      for (final c in _comarcas) {
        if (c.id == id) {
          com = c;
          break;
        }
      }
    }
    setState(() {
      _comarcaId = id;
      _varaId = null;
      _varaLivre.clear();
      _varas = [];
    });
    if (id == null || id.isEmpty) return;
    setState(() => _carregandoVaras = true);
    try {
      final list = await widget.repo.listarVarasTjMtPorComarca(
        id,
        codigoTjmt: com?.codigo,
      );
      if (!mounted) return;
      setState(() {
        _varas = list;
        _carregandoVaras = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _varas = [];
          _carregandoVaras = false;
        });
      }
    }
  }

  Widget _linhaComarca(LiminarComarcaTjmt c, {bool umaLinha = false}) {
    final tem = _comarcaTemVaras[c.id] == true;
    const corOk = Color(0xFF2E7D32);
    const corX = Color(0xFFC62828);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 34,
          child: Text(
            tem ? 'OK' : 'X',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: tem ? corOk : corX,
            ),
          ),
        ),
        Expanded(
          child: Text(
            c.rotulo,
            maxLines: umaLinha ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  List<LiminarComarcaTjmt> _comarcasFiltradasParaDropdown() {
    final q = _filtroComarcaBusca.text.trim().toLowerCase();
    Iterable<LiminarComarcaTjmt> iter = _comarcas;
    if (q.isNotEmpty) {
      iter = _comarcas.where((c) {
        final rot = c.rotulo.toLowerCase();
        final nom = c.nome.toLowerCase();
        final cod = c.codigo.toString();
        return rot.contains(q) || nom.contains(q) || cod.contains(q);
      });
    }
    final list = iter.toList();
    final selId = _comarcaId;
    if (selId != null &&
        selId.isNotEmpty &&
        !list.any((c) => c.id == selId)) {
      for (final c in _comarcas) {
        if (c.id == selId) {
          return [c, ...list];
        }
      }
    }
    return list;
  }

  Future<void> _salvar() async {
    final obs = _obs.text.trim();
    if (obs.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe a observação (mínimo 8 caracteres).')),
      );
      return;
    }
    if (_comarcaId == null || _comarcaId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione a comarca.')),
      );
      return;
    }
    LiminarComarcaTjmt? comSel;
    for (final c in _comarcas) {
      if (c.id == _comarcaId) {
        comSel = c;
        break;
      }
    }
    if (comSel == null) return;
    final comarcaNova = comSel.rotulo.trim();
    late final String varaNova;
    if (_varas.isNotEmpty) {
      if (_varaId == null || _varaId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecione a vara.')),
        );
        return;
      }
      LiminarVaraTjmt? vSel;
      for (final v in _varas) {
        if (v.id == _varaId) {
          vSel = v;
          break;
        }
      }
      if (vSel == null) return;
      varaNova = vSel.nome.trim();
    } else {
      final tv = _varaLivre.text.trim();
      if (tv.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Informe a vara em texto.')),
        );
        return;
      }
      varaNova = tv;
    }

    final l = widget.liminar;
    if (comarcaNova == l.comarca.trim() && varaNova == l.vara.trim()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nada alterado em relação ao cadastro atual.')),
      );
      return;
    }

    setState(() => _salvando = true);
    try {
      final base = liminarCadastroDtoFromLiminar(l);
      final dto2 = LiminarCadastroDto(
        processoSigadoc: base.processoSigadoc,
        pacientesTodosIdsOrdenados: List<String>.from(base.pacientesTodosIdsOrdenados),
        categoriaRegistro: base.categoriaRegistro,
        representante: base.representante,
        componente: base.componente,
        atendimentoItens: base.atendimentoItens,
        prioridade: base.prioridade,
        prioridadeDpEstadual: base.prioridadeDpEstadual,
        faixaEtaria: base.faixaEtaria,
        processoJudicial: base.processoJudicial,
        numeroOficio: base.numeroOficio,
        natureza: base.natureza,
        patrono: base.patrono,
        vara: varaNova,
        comarca: comarcaNova,
        assessorJuridicoId: base.assessorJuridicoId,
        assessorJuridicoNome: base.assessorJuridicoNome,
        dataRecebimento: base.dataRecebimento,
        meioRecebimento: base.meioRecebimento,
        situacaoGeral: base.situacaoGeral,
        registradoEm: base.registradoEm,
        registranteNome: base.registranteNome,
        registranteMatricula: base.registranteMatricula,
        processoApenso: base.processoApenso,
        processoInicial: base.processoInicial,
        valorCausa: base.valorCausa,
        setorCompetente: base.setorCompetente,
        setorCompetenteId: base.setorCompetenteId,
        classificacaoSituacao: base.classificacaoSituacao,
        classificacaoSituacaoComplemento: base.classificacaoSituacaoComplemento,
        urgencia: base.urgencia,
        ligadaSecretarioSaudeMt: base.ligadaSecretarioSaudeMt,
        notificarAssessorParaInicioFluxo: base.notificarAssessorParaInicioFluxo,
        assessorPastaDirecionadoUsuarioId: base.assessorPastaDirecionadoUsuarioId,
        pastasDefinirAssessorDepois: base.pastasDefinirAssessorDepois,
        pacientesClassEtariaPorPacienteId:
            Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
                base.pacientesClassEtariaPorPacienteId),
      );

      final agora = DateTime.now();
      final extra = <HistoricoAlteracaoLiminar>[
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-vara',
          quando: agora,
          usuario: widget.usuarioLogado?.nome.trim().isNotEmpty == true
              ? widget.usuarioLogado!.nome.trim()
              : 'Usuário',
          usuarioMatricula: widget.usuarioLogado?.matricula?.trim().isNotEmpty == true
              ? widget.usuarioLogado!.matricula!.trim()
              : null,
          campo: 'cadastro.troca_vara_comarca',
          valorAnterior: '',
          valorNovo: 'Comarca e vara de registro atualizadas.',
          detalhes: [
            HistoricoDetalheItem(rotulo: 'Comarca anterior', valor: l.comarca.trim()),
            HistoricoDetalheItem(rotulo: 'Vara anterior', valor: l.vara.trim()),
            HistoricoDetalheItem(rotulo: 'Nova comarca', valor: comarcaNova),
            HistoricoDetalheItem(rotulo: 'Nova vara', valor: varaNova),
            HistoricoDetalheItem(rotulo: 'Observação (obrigatória)', valor: obs),
          ],
        ),
      ];

      await widget.repo.atualizarLiminarCadastro(
        l.id,
        dto2,
        editorNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
            ? widget.usuarioLogado!.nome.trim()
            : 'Usuário',
        editorMatricula: widget.usuarioLogado?.matricula?.trim(),
        historicoAdicionalAntesDaEdicao: extra,
      );
      if (!mounted) return;
      widget.onConcluido();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Trocar comarca e vara de registro'),
      content: SizedBox(
        width: 520,
        child: _carregando
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            : _erro != null
                ? Text(_erro!, style: TextStyle(color: theme.colorScheme.error))
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Selecione a nova comarca (TJMT) e a vara. A observação é obrigatória e fica no histórico.',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade800, height: 1.35),
                        ),
                        const SizedBox(height: 12),
                        if (_comarcas.isEmpty)
                          const Text('Não foi possível carregar comarcas.')
                        else ...[
                          TextField(
                            controller: _filtroComarcaBusca,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Buscar comarca',
                              prefixIcon: Icon(Icons.search, size: 22),
                              border: OutlineInputBorder(),
                              isDense: true,
                              helperText:
                                  'Filtra por código, nome ou rótulo TJMT.',
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (_comarcasFiltradasParaDropdown().isEmpty)
                            Text(
                              'Nenhuma comarca coincide com a busca.',
                              style: TextStyle(
                                color: theme.colorScheme.error,
                                fontSize: 13,
                              ),
                            )
                          else
                            DropdownButtonFormField<String?>(
                              // ignore: deprecated_member_use — valor controlado ao trocar comarca
                              value: _comarcaId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Comarca *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              selectedItemBuilder: (context) => [
                                for (final c in _comarcasFiltradasParaDropdown())
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: _linhaComarca(c, umaLinha: true),
                                  ),
                              ],
                              items: [
                                for (final c in _comarcasFiltradasParaDropdown())
                                  DropdownMenuItem<String?>(
                                    value: c.id,
                                    child: _linhaComarca(c),
                                  ),
                              ],
                              onChanged: _salvando ? null : (v) => _onComarcaChanged(v),
                            ),
                        ],
                        const SizedBox(height: 12),
                        if (_carregandoVaras)
                          const LinearProgressIndicator()
                        else if (_comarcaId != null && _comarcaId!.isNotEmpty) ...[
                          if (_varas.isEmpty)
                            TextField(
                              controller: _varaLivre,
                              decoration: const InputDecoration(
                                labelText: 'Vara * (texto)',
                                border: OutlineInputBorder(),
                                helperText: 'Sem lista cadastrada para esta comarca.',
                              ),
                              maxLines: 2,
                            )
                          else
                            FormField<String?>(
                              key: ValueKey<String>('vara_${_comarcaId}_$_varaId'),
                              initialValue: _varaId,
                              builder: (fieldState) {
                                String rotulo() {
                                  if (_varaId == null) return 'Toque para escolher a vara…';
                                  for (final v in _varas) {
                                    if (v.id == _varaId) return v.nome;
                                  }
                                  return 'Escolha novamente';
                                }

                                return InputDecorator(
                                  decoration: InputDecoration(
                                    labelText: 'Vara *',
                                    border: const OutlineInputBorder(),
                                    errorText: fieldState.errorText,
                                    helperText: 'Lista pesquisável com todas as varas desta comarca.',
                                  ),
                                  child: InkWell(
                                    onTap: _salvando
                                        ? null
                                        : () async {
                                            final picked = await showLiminarVaraTjmtPickerDialog(
                                              context,
                                              varas: _varas,
                                              selectedId: _varaId,
                                            );
                                            if (picked != null) {
                                              setState(() => _varaId = picked.id);
                                              fieldState.didChange(picked.id);
                                            }
                                          },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              rotulo(),
                                              maxLines: 4,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyLarge,
                                            ),
                                          ),
                                          Icon(Icons.manage_search, color: theme.hintColor),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                        const SizedBox(height: 12),
                        TextField(
                          controller: _obs,
                          minLines: 3,
                          maxLines: 6,
                          decoration: const InputDecoration(
                            labelText: 'Observação (obrigatória) *',
                            hintText: 'Justifique a alteração da comarca/vara.',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.primaryBlue),
          onPressed: (_carregando || _erro != null || _salvando) ? null : _salvar,
          child: _salvando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Confirmar'),
        ),
      ],
    );
  }
}
