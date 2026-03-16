import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/blocos_hospitalares/models/bloco_hospitalar_model.dart';
import '../../modules/blocos_hospitalares/repositories/bloco_hospitalar_repository.dart';
import '../../modules/renem/repositories/renem_repository.dart';
import '../../modules/salas_hospitalares/models/sala_hospitalar_model.dart';
import '../../modules/salas_hospitalares/repositories/sala_equipamento_padrao_repository.dart';
import '../../modules/salas_hospitalares/repositories/sala_hospitalar_repository.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../modules/unidade_blocos/models/unidade_bloco_model.dart';
import '../../modules/unidade_blocos/models/unidade_bloco_sala_model.dart';
import '../../modules/unidade_blocos/repositories/unidade_bloco_repository.dart';
import '../../modules/unidade_blocos/repositories/unidade_bloco_sala_repository.dart';

/// Gerencia blocos e salas (instâncias) da unidade. Ao adicionar sala, traz lista pré-definida de equipamentos.
class UnidadeBlocosSalasScreen extends StatefulWidget {
  const UnidadeBlocosSalasScreen({
    super.key,
    required this.unidade,
    this.onAlterado,
  });

  final UnidadeHospitalarModel unidade;
  final VoidCallback? onAlterado;

  @override
  State<UnidadeBlocosSalasScreen> createState() =>
      _UnidadeBlocosSalasScreenState();
}

class _UnidadeBlocosSalasScreenState extends State<UnidadeBlocosSalasScreen> {
  final _repoUnidadeBloco = UnidadeBlocoRepository();
  final _repoUnidadeBlocoSala = UnidadeBlocoSalaRepository();
  final _repoBloco = BlocoHospitalarRepository();
  final _repoSala = SalaHospitalarRepository();
  final _repoPadrao = SalaEquipamentoPadraoRepository();
  final _repoRenem = RenemRepository();
  final _nf = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  List<UnidadeBlocoModel> _blocos = [];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (widget.unidade.id == null) {
      setState(() {
        _blocos = [];
        _carregando = false;
        _erro = 'Unidade sem ID. Salve a unidade antes de definir blocos e salas.';
      });
      return;
    }
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list =
          await _repoUnidadeBloco.getByUnidadeId(widget.unidade.id!);
      final comBlocos = <UnidadeBlocoModel>[];
      for (final ub in list) {
        final b = await _repoBloco.getById(ub.blocoId);
        comBlocos.add(ub.copyWith(bloco: b));
      }
      if (mounted) {
        setState(() {
          _blocos = comBlocos;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  Future<void> _adicionarBloco() async {
    final todosBlocos = await _repoBloco.getAll();
    if (todosBlocos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Cadastre blocos em Blocos Hospitalares primeiro.')));
      return;
    }
    final selecionados = await showDialog<Set<String>>(
      context: context,
      builder: (context) => _DialogSelecionarBlocos(
        blocos: todosBlocos,
        jaAdicionados: _blocos.map((b) => b.blocoId).toSet(),
      ),
    );
    if (selecionados == null || selecionados.isEmpty) return;
    try {
      for (final blocoId in selecionados) {
        await _repoUnidadeBloco.insert(UnidadeBlocoModel(
          id: '',
          unidadeId: widget.unidade.id!,
          blocoId: blocoId,
          ordem: _blocos.length,
        ));
      }
      widget.onAlterado?.call();
      _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Bloco(s) adicionado(s).')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _adicionarSala(UnidadeBlocoModel ub) async {
    final salasDoBloco = await _repoSala.getByBlocoId(ub.blocoId);
    if (salasDoBloco.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Este bloco não tem salas cadastradas.')));
      return;
    }
    final sala = await showDialog<SalaHospitalarModel>(
      context: context,
      builder: (context) => _DialogSelecionarSala(salas: salasDoBloco),
    );
    if (sala == null) return;
    final qtdLeitos = await _solicitarQuantidadeLeitos(sala.nomeSala);
    if (qtdLeitos == null) return;
    final proximoNum = await _repoUnidadeBlocoSala.getProximaOrdemInstancia(
        ub.id, sala.nomeSala);
    final nomeInstancia =
        '${sala.nomeSala} ${proximoNum.toString().padLeft(2, '0')}';
    try {
      await _repoUnidadeBlocoSala.insert(UnidadeBlocoSalaModel(
        id: '',
        unidadeBlocoId: ub.id,
        salaId: sala.id,
        nomeInstancia: nomeInstancia,
        quantidadeLeitos: qtdLeitos,
        ordem: 0,
      ));
      widget.onAlterado?.call();
      _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Sala "$nomeInstancia" registrada.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<int?> _solicitarQuantidadeLeitos(String nomeSala) async {
    final c = TextEditingController(text: '1');
    return showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quantidade de leitos'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Quantidade de leitos nesta sala',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(c.text.trim());
              Navigator.of(context).pop(n ?? 0);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _verEquipamentosCalculados(UnidadeBlocoSalaModel instancia) async {
    final padroes = await _repoPadrao.getByIdSala(instancia.salaId);
    if (padroes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Nenhum equipamento padronizado para este tipo de sala. Padronize em Blocos Hospitalares.')));
      return;
    }
    final int leitos = instancia.quantidadeLeitos;
    final itens = <Map<String, dynamic>>[];
    for (final p in padroes) {
      final qtd = p.isFixo
          ? p.quantidade
          : (p.quantidade * leitos);
      final renem = await _repoRenem.getByCodItem(p.codItemRenem);
      itens.add({
        'nome': renem?.item ?? p.codItemRenem,
        'codItem': p.codItemRenem,
        'tipo': p.isFixo ? 'Fixo' : 'Por leito',
        'quantidade': qtd,
        'valorUnit': renem?.valorSugerido,
      });
    }
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => _DialogListaEquipamentos(
        nomeInstancia: instancia.nomeInstancia,
        quantidadeLeitos: leitos,
        itens: itens,
        nf: _nf,
      ),
    );
  }

  Future<void> _removerBloco(UnidadeBlocoModel ub) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover bloco'),
        content: const Text(
          'Remover este bloco da unidade? As salas vinculadas também serão removidas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Não'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sim'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repoUnidadeBloco.delete(ub.id);
      widget.onAlterado?.call();
      _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _removerSala(UnidadeBlocoSalaModel s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover sala'),
        content: Text(
          'Remover "${s.nomeInstancia}" da unidade?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Não'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sim'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repoUnidadeBlocoSala.delete(s.id);
      widget.onAlterado?.call();
      _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blocos e salas'),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_erro!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _carregar,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  ),
                )
              : _blocos.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.domain_add,
                              size: 64,
                              color: Theme.of(context)
                                  .colorScheme
                                  .outline
                                  .withValues(alpha: 0.7),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Nenhum bloco nesta unidade.\nAdicione blocos e, em cada um, as salas com quantidade de leitos.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              onPressed: _adicionarBloco,
                              icon: const Icon(Icons.add),
                              label: const Text('Adicionar bloco'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _carregar,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Blocos e salas da unidade',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                        fontWeight: FontWeight.w600),
                              ),
                              FilledButton.icon(
                                onPressed: _adicionarBloco,
                                icon: const Icon(Icons.add, size: 20),
                                label: const Text('Adicionar bloco'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ..._blocos.map((ub) => _buildBlocoCard(ub)),
                        ],
                      ),
                    ),
    );
  }

  Widget _buildBlocoCard(UnidadeBlocoModel ub) {
    return FutureBuilder<List<UnidadeBlocoSalaModel>>(
      future: _repoUnidadeBlocoSala.getByUnidadeBlocoId(ub.id),
      builder: (context, snap) {
        final salas = snap.data ?? [];
        final nomeBloco = ub.bloco?.nomeBloco ?? ub.blocoId;
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        nomeBloco,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _removerBloco(ub),
                      tooltip: 'Remover bloco',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (salas.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Nenhuma sala. Adicione salas e informe a quantidade de leitos.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                    ),
                  )
                else
                  ...salas.map((s) => ListTile(
                        dense: true,
                        title: Text(s.nomeInstancia),
                        subtitle: Text(
                          '${s.quantidadeLeitos} leito(s)',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.precision_manufacturing_outlined),
                              tooltip: 'Ver equipamentos (padrão)',
                              onPressed: () => _verEquipamentosCalculados(s),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _removerSala(s),
                              tooltip: 'Remover sala',
                            ),
                          ],
                        ),
                      )),
                const Divider(height: 1),
                TextButton.icon(
                  onPressed: () => _adicionarSala(ub),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('Adicionar sala'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DialogSelecionarBlocos extends StatefulWidget {
  const _DialogSelecionarBlocos({
    required this.blocos,
    required this.jaAdicionados,
  });

  final List<BlocoHospitalarModel> blocos;
  final Set<String> jaAdicionados;

  @override
  State<_DialogSelecionarBlocos> createState() => _DialogSelecionarBlocosState();
}

class _DialogSelecionarBlocosState extends State<_DialogSelecionarBlocos> {
  final _selecionados = <String>{};

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final disponiveis = widget.blocos
        .where((b) => !widget.jaAdicionados.contains(b.id))
        .toList();
    if (disponiveis.isEmpty) {
      return AlertDialog(
        title: const Text('Adicionar bloco'),
        content: const Text(
          'Todos os blocos já foram adicionados a esta unidade.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('Selecionar bloco(s)'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: disponiveis
                .map((b) => CheckboxListTile(
                      value: _selecionados.contains(b.id),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selecionados.add(b.id);
                          } else {
                            _selecionados.remove(b.id);
                          }
                        });
                      },
                      title: Text(b.nomeBloco),
                      subtitle: Text(b.id),
                    ))
                .toList(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selecionados),
          child: const Text('Adicionar'),
        ),
      ],
    );
  }
}

class _DialogSelecionarSala extends StatelessWidget {
  const _DialogSelecionarSala({required this.salas});

  final List<SalaHospitalarModel> salas;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tipo de sala'),
      content: SizedBox(
        width: 400,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: salas.length,
          itemBuilder: (context, i) {
            final s = salas[i];
            return ListTile(
              title: Text(s.nomeSala),
              subtitle: Text(s.id),
              onTap: () => Navigator.of(context).pop(s),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

class _DialogListaEquipamentos extends StatelessWidget {
  const _DialogListaEquipamentos({
    required this.nomeInstancia,
    required this.quantidadeLeitos,
    required this.itens,
    required this.nf,
  });

  final String nomeInstancia;
  final int quantidadeLeitos;
  final List<Map<String, dynamic>> itens;
  final NumberFormat nf;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(nomeInstancia),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Equipamentos (padrão RENEM). $quantidadeLeitos leito(s). Fixos permanecem; por leito já multiplicados.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
              const SizedBox(height: 16),
              ...itens.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e['nome'] as String? ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500),
                              ),
                              Text(
                                '${e['tipo']} · Qtd: ${(e['quantidade'] as num).toStringAsFixed((e['quantidade'] as num) == (e['quantidade'] as num).round() ? 0 : 1)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (e['valorUnit'] != null)
                          Text(
                            nf.format((e['valorUnit'] as num) * (e['quantidade'] as num)),
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary),
                          ),
                      ],
                    ),
                  )),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
