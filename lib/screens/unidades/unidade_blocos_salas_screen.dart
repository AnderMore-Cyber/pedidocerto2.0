import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../utils/input_formatters.dart';

import '../../modules/blocos_hospitalares/models/bloco_hospitalar_model.dart';
import '../../modules/blocos_hospitalares/repositories/bloco_hospitalar_repository.dart';
import '../../modules/renem/models/renem_model.dart';
import '../../modules/renem/repositories/renem_repository.dart';
import '../../modules/salas_hospitalares/models/sala_equipamento_padrao_model.dart';
import '../../modules/salas_hospitalares/models/sala_hospitalar_model.dart';
import '../../modules/salas_hospitalares/repositories/sala_equipamento_padrao_repository.dart';
import '../../modules/salas_hospitalares/repositories/sala_hospitalar_repository.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../modules/unidade_blocos/models/unidade_bloco_model.dart';
import '../../modules/unidade_blocos/models/unidade_bloco_sala_equipamento_model.dart';
import '../../modules/unidade_blocos/models/unidade_bloco_sala_model.dart';
import '../../modules/unidade_blocos/repositories/unidade_bloco_repository.dart';
import '../../modules/unidade_blocos/repositories/unidade_bloco_sala_equipamento_repository.dart';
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
  final _repoSalaEquip = UnidadeBlocoSalaEquipamentoRepository();
  final _nf = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  List<UnidadeBlocoModel> _blocos = [];
  bool _carregando = true;
  String? _erro;
  final _valorSalaFutures = <String, Future<double>>{};
  final _valorBlocoFutures = <String, Future<double>>{};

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
    _valorSalaFutures.clear();
    _valorBlocoFutures.clear();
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

  /// Retorna o valor estimado do bloco (soma das salas).
  Future<double> _valorEstimadoBloco(UnidadeBlocoModel ub) async {
    final salas = await _repoUnidadeBlocoSala.getByUnidadeBlocoId(ub.id);
    double total = 0;
    for (final s in salas) {
      total += await _valorEstimadoSala(s);
    }
    return total;
  }

  /// Retorna o valor estimado da sala (padrão + itens adicionados apenas nesta instância).
  Future<double> _valorEstimadoSala(UnidadeBlocoSalaModel instancia) async {
    final leitos = instancia.quantidadeLeitos;
    double total = 0;
    try {
      final padroes = await _repoPadrao.getByIdSala(instancia.salaId);
      final cods = padroes.map((p) => p.codItemRenem).toSet().toList();
      final renemList = await Future.wait(cods.map((cod) => _repoRenem.getByCodItem(cod)));
      final renemPorCod = <String, RenemModel?>{};
      for (var i = 0; i < cods.length; i++) {
        renemPorCod[cods[i]] = renemList[i];
      }
      for (final p in padroes) {
        final qtd = p.isFixo ? p.quantidade : (p.quantidade * leitos);
        final renem = renemPorCod[p.codItemRenem];
        total += qtd * (renem?.valorSugerido ?? 0);
      }
      try {
        final custom = await _repoSalaEquip.getByUnidadeBlocoSalaId(instancia.id);
        final codsC = custom.map((c) => c.codItemRenem).toSet().toList();
        final renemC = await Future.wait(codsC.map((cod) => _repoRenem.getByCodItem(cod)));
        final renemCPorCod = <String, RenemModel?>{};
        for (var i = 0; i < codsC.length; i++) {
          renemCPorCod[codsC[i]] = renemC[i];
        }
        for (final c in custom) {
          final qtd = c.isFixo ? c.quantidade : (c.quantidade * leitos);
          final renem = renemCPorCod[c.codItemRenem];
          total += qtd * (renem?.valorSugerido ?? 0);
        }
      } catch (_) {}
    } catch (_) {}
    return total;
  }

  Future<double> _valorEstimadoSalaCached(UnidadeBlocoSalaModel s) {
    _valorSalaFutures[s.id] ??= _valorEstimadoSala(s);
    return _valorSalaFutures[s.id]!;
  }

  Future<double> _valorEstimadoBlocoCached(UnidadeBlocoModel ub) {
    _valorBlocoFutures[ub.id] ??= _valorEstimadoBloco(ub);
    return _valorBlocoFutures[ub.id]!;
  }

  Future<void> _verEquipamentosCalculados(UnidadeBlocoSalaModel instancia) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => _DialogMapaEquipamentosSala(
        instancia: instancia,
        repoPadrao: _repoPadrao,
        repoRenem: _repoRenem,
        repoSalaEquip: _repoSalaEquip,
        nf: _nf,
        onMapaAlterado: () {
          _valorSalaFutures.clear();
          _valorBlocoFutures.clear();
          widget.onAlterado?.call();
          setState(() {});
        },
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

  /// Extrai o nome base da instância (ex.: "Isolamento UTI 01" -> "Isolamento UTI").
  static String _baseNomeInstancia(String nomeInstancia) {
    return nomeInstancia.replaceAll(RegExp(r'\s*\d+$'), '').trim();
  }

  Future<void> _duplicarSala(UnidadeBlocoModel ub, UnidadeBlocoSalaModel salaOrigem) async {
    final nCopias = await showDialog<int>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController(text: '2');
        return AlertDialog(
          title: const Text('Duplicar sala'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sala: "${salaOrigem.nomeInstancia}". Quantas cópias deseja criar?',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: c,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, QuantidadeInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Número de cópias',
                  hintText: 'Ex.: 3',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final n = int.tryParse(c.text.trim());
                if (n != null && n >= 1 && n <= 50) Navigator.pop(ctx, n);
              },
              child: const Text('Continuar'),
            ),
          ],
        );
      },
    );
    if (nCopias == null || nCopias < 1 || !mounted) return;

    final baseName = _baseNomeInstancia(salaOrigem.nomeInstancia);
    final startNum = await _repoUnidadeBlocoSala.getProximaOrdemInstancia(ub.id, baseName);

    final leitosPorCopia = await showDialog<List<int>>(
      context: context,
      builder: (ctx) => _DialogLeitosPorCopia(
        baseName: baseName,
        startNum: startNum,
        nCopias: nCopias,
        defaultLeitos: salaOrigem.quantidadeLeitos,
      ),
    );
    if (leitosPorCopia == null || leitosPorCopia.length != nCopias || !mounted) return;

    try {
      final customEquip = await _repoSalaEquip.getByUnidadeBlocoSalaId(salaOrigem.id);
      for (var i = 0; i < nCopias; i++) {
        final nomeInstancia = '$baseName ${(startNum + i).toString().padLeft(2, '0')}';
        final inserida = await _repoUnidadeBlocoSala.insert(UnidadeBlocoSalaModel(
          id: '',
          unidadeBlocoId: ub.id,
          salaId: salaOrigem.salaId,
          nomeInstancia: nomeInstancia,
          quantidadeLeitos: leitosPorCopia[i],
          ordem: 0,
        ));
        for (final eq in customEquip) {
          await _repoSalaEquip.insert(UnidadeBlocoSalaEquipamentoModel(
            unidadeBlocoSalaId: inserida.id,
            codItemRenem: eq.codItemRenem,
            tipoQuantidade: eq.tipoQuantidade,
            quantidade: eq.quantidade,
          ));
        }
      }
      widget.onAlterado?.call();
      _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$nCopias sala(s) criada(s): $baseName ${startNum.toString().padLeft(2, '0')} a ${(startNum + nCopias - 1).toString().padLeft(2, '0')}.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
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
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final crossAxisCount = width > 900
                                  ? 5
                                  : width > 640
                                      ? 4
                                      : width > 400
                                          ? 3
                                          : 2;
                              return GridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: crossAxisCount,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 2.0,
                                padding: EdgeInsets.zero,
                                children: _blocos
                                    .map((ub) => _buildBlocoGridCard(ub))
                                    .toList(),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
    );
  }

  void _mostrarSalasBottomSheet(UnidadeBlocoModel ub) {
    final nomeBloco = ub.bloco?.nomeBloco ?? ub.blocoId;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return FutureBuilder<List<UnidadeBlocoSalaModel>>(
            future: _repoUnidadeBlocoSala.getByUnidadeBlocoId(ub.id),
            builder: (context, snap) {
              final salas = snap.data ?? [];
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            nomeBloco,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                          tooltip: 'Fechar',
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: salas.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                'Nenhuma sala. Toque em "Adicionar sala" abaixo.',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context).colorScheme.outline,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            itemCount: salas.length,
                            itemBuilder: (context, i) {
                              final s = salas[i];
                              return ListTile(
                                dense: true,
                                title: Text(s.nomeInstancia),
                                subtitle: FutureBuilder<double>(
                                  future: _valorEstimadoSalaCached(s),
                                  builder: (context, snapVal) {
                                    final linha = '${s.quantidadeLeitos} leito(s)';
                                    if (snapVal.connectionState == ConnectionState.waiting) {
                                      return Text('$linha · Valor est.: ...');
                                    }
                                    final valor = snapVal.data ?? 0;
                                    return Text('$linha · Valor est.: ${_nf.format(valor)}');
                                  },
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.precision_manufacturing_outlined, size: 20),
                                      tooltip: 'Ver equipamentos (padrão)',
                                      onPressed: () => _verEquipamentosCalculados(s),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.copy, size: 20),
                                      tooltip: 'Duplicar sala',
                                      onPressed: () => _duplicarSala(ub, s),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 20),
                                      onPressed: () {
                                        _removerSala(s);
                                        Navigator.pop(context);
                                        _carregar();
                                      },
                                      tooltip: 'Remover sala',
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _adicionarSala(ub);
                          },
                          icon: const Icon(Icons.add, size: 20),
                          label: const Text('Adicionar sala'),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () async {
                            Navigator.pop(context);
                            await _removerBloco(ub);
                            _carregar();
                          },
                          icon: const Icon(Icons.delete_outline, size: 20),
                          label: const Text('Remover bloco'),
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildBlocoGridCard(UnidadeBlocoModel ub) {
    final nomeBloco = ub.bloco?.nomeBloco ?? ub.blocoId;
    return FutureBuilder<List<UnidadeBlocoSalaModel>>(
      future: _repoUnidadeBlocoSala.getByUnidadeBlocoId(ub.id),
      builder: (context, snap) {
        final salas = snap.data ?? [];
        final qtdSalas = salas.length;
        return Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.25),
            ),
          ),
          child: InkWell(
            onTap: () => _mostrarSalasBottomSheet(ub),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nomeBloco,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1F2937),
                                fontSize: 13,
                              ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        onPressed: () => _removerBloco(ub),
                        tooltip: 'Remover bloco',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      ),
                    ],
                  ),
                  FutureBuilder<double>(
                    future: _valorEstimadoBlocoCached(ub),
                    builder: (context, snapValor) {
                      if (snapValor.connectionState == ConnectionState.waiting) {
                        return Text(
                          'Valor est.: ...',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: PedidoCertoTheme.labelGray,
                                fontSize: 11,
                              ),
                        );
                      }
                      final valor = snapValor.data ?? 0;
                      return Text(
                        'Valor est.: ${_nf.format(valor)}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: PedidoCertoTheme.primaryBlue,
                              fontWeight: FontWeight.w500,
                              fontSize: 11,
                            ),
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '$qtdSalas ${qtdSalas == 1 ? "sala" : "salas"}',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: PedidoCertoTheme.primaryBlue,
                                fontSize: 10,
                              ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Ver salas',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: PedidoCertoTheme.labelGray,
                              fontSize: 10,
                            ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right_rounded, size: 16, color: Theme.of(context).colorScheme.outline),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Diálogo para informar quantidade de leitos de cada cópia da sala.
class _DialogLeitosPorCopia extends StatefulWidget {
  const _DialogLeitosPorCopia({
    required this.baseName,
    required this.startNum,
    required this.nCopias,
    required this.defaultLeitos,
  });

  final String baseName;
  final int startNum;
  final int nCopias;
  final int defaultLeitos;

  @override
  State<_DialogLeitosPorCopia> createState() => _DialogLeitosPorCopiaState();
}

class _DialogLeitosPorCopiaState extends State<_DialogLeitosPorCopia> {
  late List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.nCopias,
      (_) => TextEditingController(text: widget.defaultLeitos.toString()),
    );
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Leitos por sala'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Informe a quantidade de leitos de cada sala (podem ser diferentes).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              ...List.generate(widget.nCopias, (i) {
                final nome = '${widget.baseName} ${(widget.startNum + i).toString().padLeft(2, '0')}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 160,
                        child: Text(nome, overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: _controllers[i],
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            QuantidadeInputFormatter(),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Leitos',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final leitos = <int>[];
            for (var i = 0; i < widget.nCopias; i++) {
              final n = int.tryParse(_controllers[i].text.trim());
              if (n == null || n < 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Leitos inválidos em ${widget.baseName} ${(widget.startNum + i).toString().padLeft(2, '0')}.')),
                );
                return;
              }
              leitos.add(n);
            }
            Navigator.of(context).pop(leitos);
          },
          child: const Text('Salvar'),
        ),
      ],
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

  /// IDs de blocos que são dependentes de algum bloco selecionado (parse de blocosDependentes).
  Set<String> _idsDependentesDeSelecionados(List<BlocoHospitalarModel> disponiveis) {
    final ids = <String>{};
    for (final id in _selecionados) {
      final bloco = widget.blocos.where((b) => b.id == id).firstOrNull;
      final raw = bloco?.blocosDependentes?.trim();
      if (raw == null || raw.isEmpty) continue;
      for (final cod in raw.split(RegExp(r'[,;]')).map((s) => s.trim()).where((s) => s.isNotEmpty)) {
        final encontrado = disponiveis.any((b) => b.id == cod || b.id.toUpperCase() == cod.toUpperCase());
        if (encontrado) ids.add(disponiveis.firstWhere((b) => b.id == cod || b.id.toUpperCase() == cod.toUpperCase()).id);
      }
    }
    return ids;
  }

  /// Dependentes que ainda NÃO estão selecionados (precisam ser adicionados).
  List<BlocoHospitalarModel> _dependentesFaltando(List<BlocoHospitalarModel> disponiveis) {
    final idsDep = _idsDependentesDeSelecionados(disponiveis);
    return disponiveis.where((b) => idsDep.contains(b.id) && !_selecionados.contains(b.id)).toList();
  }

  /// Lista ordenada: blocos dependentes (prioridade) no topo — primeiro os faltando, depois os já selecionados —, depois os demais.
  List<BlocoHospitalarModel> _disponiveisOrdenadosComPrioridade(List<BlocoHospitalarModel> disponiveis) {
    final idsDep = _idsDependentesDeSelecionados(disponiveis);
    final dependentesFaltando = disponiveis.where((b) => idsDep.contains(b.id) && !_selecionados.contains(b.id)).toList();
    final dependentesJaSelecionados = disponiveis.where((b) => idsDep.contains(b.id) && _selecionados.contains(b.id)).toList();
    final outros = disponiveis.where((b) => !idsDep.contains(b.id)).toList();
    return [...dependentesFaltando, ...dependentesJaSelecionados, ...outros];
  }

  /// Para um bloco [b], retorna o nome do bloco selecionado do qual ele é dependente (ou null).
  String? _ehDependenteDe(BlocoHospitalarModel b, List<BlocoHospitalarModel> disponiveis) {
    for (final id in _selecionados) {
      final bloco = widget.blocos.where((x) => x.id == id).firstOrNull;
      final raw = bloco?.blocosDependentes?.trim();
      if (raw == null || raw.isEmpty) continue;
      for (final cod in raw.split(RegExp(r'[,;]')).map((s) => s.trim()).where((s) => s.isNotEmpty)) {
        if (b.id == cod || b.id.toUpperCase() == cod.toUpperCase()) return bloco?.nomeBloco;
      }
    }
    return null;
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
    final dependentesFaltando = _dependentesFaltando(disponiveis);
    final idsDep = _idsDependentesDeSelecionados(disponiveis);
    final dependentesJaSelecionados = disponiveis.where((b) => idsDep.contains(b.id) && _selecionados.contains(b.id)).toList();
    final temDependentes = idsDep.isNotEmpty;
    return AlertDialog(
      title: const Text('Selecionar bloco(s)'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (temDependentes) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.priority_high, size: 20, color: Colors.orange.shade800),
                          const SizedBox(width: 8),
                          Text(
                            'Blocos dependentes (prioridade)',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.orange.shade900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (dependentesJaSelecionados.isNotEmpty) ...[
                        Text(
                          'Já selecionados:',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.orange.shade900),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: dependentesJaSelecionados.map((b) => Chip(
                            label: Text('✓ ${b.nomeBloco} (${b.id})', style: TextStyle(fontSize: 12, color: Colors.green.shade800)),
                            backgroundColor: Colors.green.shade50,
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          )).toList(),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (dependentesFaltando.isNotEmpty) ...[
                        Text(
                          'Ainda precisam ser adicionados:',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.orange.shade900),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: dependentesFaltando.map((b) => Chip(
                            label: Text('${b.nomeBloco} (${b.id})', style: const TextStyle(fontSize: 12)),
                            backgroundColor: Colors.orange.shade100,
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          )).toList(),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              for (final b in dependentesFaltando) {
                                _selecionados.add(b.id);
                              }
                            });
                          },
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: const Text('Incluir todos os blocos dependentes'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.orange.shade900,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              ..._disponiveisOrdenadosComPrioridade(disponiveis).map((b) {
                final dependenteDe = _ehDependenteDe(b, disponiveis);
                final isDependenteFaltando = dependentesFaltando.any((d) => d.id == b.id);
                final jaSelecionado = _selecionados.contains(b.id);
                return CheckboxListTile(
                  value: jaSelecionado,
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _selecionados.add(b.id);
                      } else {
                        _selecionados.remove(b.id);
                      }
                    });
                  },
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.nomeBloco,
                          style: TextStyle(
                            fontWeight: isDependenteFaltando ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                      if (jaSelecionado)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Chip(
                            label: const Text('Selecionado', style: TextStyle(fontSize: 11)),
                            backgroundColor: Colors.green.shade100,
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(b.id),
                      if (dependenteDe != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            children: [
                              Icon(Icons.link, size: 14, color: Colors.orange.shade700),
                              const SizedBox(width: 4),
                              Text(
                                'Dependente de $dependenteDe',
                                style: TextStyle(fontSize: 12, color: Colors.orange.shade800),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  tileColor: jaSelecionado
                      ? Colors.green.shade50
                      : (isDependenteFaltando ? Colors.orange.shade50 : null),
                );
              }),
            ],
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

  Future<List<List<SalaEquipamentoPadraoModel>>> _carregarPadroesPorSala() async {
    final repo = SalaEquipamentoPadraoRepository();
    return Future.wait(salas.map((s) => repo.getByIdSala(s.id)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tipo de sala'),
      content: SizedBox(
        width: 440,
        child: FutureBuilder<List<List<SalaEquipamentoPadraoModel>>>(
          future: _carregarPadroesPorSala(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final padroesPorSala = snap.data!;
            return ListView.builder(
              shrinkWrap: true,
              itemCount: salas.length,
              itemBuilder: (context, i) {
                final s = salas[i];
                final padroes = i < padroesPorSala.length ? padroesPorSala[i] : <SalaEquipamentoPadraoModel>[];
                final total = padroes.length;
                final porLeito = padroes.where((p) => p.isPorLeito).length;
                final fixos = total - porLeito;
                return ListTile(
                  title: Text(s.nomeSala),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s.id, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
                      const SizedBox(height: 2),
                      Text(
                        '$total itens pré-definidos · $fixos fixos · $porLeito multiplicam por leito',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  onTap: () => Navigator.of(context).pop(s),
                );
              },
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

/// Item exibido no mapa (padrão ou customizado apenas nesta sala).
class _ItemMapa {
  final String nome;
  final String tipo;
  final double quantidade;
  final double? valorUnit;
  final bool isCustom;
  final String? customId;

  _ItemMapa({
    required this.nome,
    required this.tipo,
    required this.quantidade,
    this.valorUnit,
    this.isCustom = false,
    this.customId,
  });
}

class _DialogMapaEquipamentosSala extends StatefulWidget {
  const _DialogMapaEquipamentosSala({
    required this.instancia,
    required this.repoPadrao,
    required this.repoRenem,
    required this.repoSalaEquip,
    required this.nf,
    required this.onMapaAlterado,
  });

  final UnidadeBlocoSalaModel instancia;
  final SalaEquipamentoPadraoRepository repoPadrao;
  final RenemRepository repoRenem;
  final UnidadeBlocoSalaEquipamentoRepository repoSalaEquip;
  final NumberFormat nf;
  final VoidCallback onMapaAlterado;

  @override
  State<_DialogMapaEquipamentosSala> createState() => _DialogMapaEquipamentosSalaState();
}

class _DialogMapaEquipamentosSalaState extends State<_DialogMapaEquipamentosSala> {
  List<_ItemMapa> _itens = [];
  bool _carregando = true;
  String? _erroCarregar;

  Future<void> _carregar() async {
    if (!mounted) return;
    setState(() {
      _carregando = true;
      _erroCarregar = null;
    });
    final instancia = widget.instancia;
    final leitos = instancia.quantidadeLeitos;
    final itens = <_ItemMapa>[];
    try {
      final padroes = await widget.repoPadrao.getByIdSala(instancia.salaId);
      final codsPadrao = padroes.map((p) => p.codItemRenem).toSet().toList();
      final renemPadrao = await Future.wait(
        codsPadrao.map((cod) => widget.repoRenem.getByCodItem(cod)),
      );
      final renemPorCod = <String, RenemModel?>{};
      for (var i = 0; i < codsPadrao.length; i++) {
        renemPorCod[codsPadrao[i]] = renemPadrao[i];
      }
      for (final p in padroes) {
        final qtd = p.isFixo ? p.quantidade : (p.quantidade * leitos);
        final renem = renemPorCod[p.codItemRenem];
        itens.add(_ItemMapa(
          nome: renem?.item ?? p.codItemRenem,
          tipo: p.isFixo ? 'Fixo' : 'Por leito',
          quantidade: qtd,
          valorUnit: renem?.valorSugerido,
          isCustom: false,
        ));
      }
      List<UnidadeBlocoSalaEquipamentoModel> custom = [];
      try {
        custom = await widget.repoSalaEquip.getByUnidadeBlocoSalaId(instancia.id);
      } catch (_) {
        // Tabela pode não existir ainda; segue sem itens custom
      }
      final codsCustom = custom.map((c) => c.codItemRenem).toSet().toList();
      final renemCustom = await Future.wait(
        codsCustom.map((cod) => widget.repoRenem.getByCodItem(cod)),
      );
      final renemCustomPorCod = <String, RenemModel?>{};
      for (var i = 0; i < codsCustom.length; i++) {
        renemCustomPorCod[codsCustom[i]] = renemCustom[i];
      }
      for (final c in custom) {
        final qtd = c.isFixo ? c.quantidade : (c.quantidade * leitos);
        final renem = renemCustomPorCod[c.codItemRenem];
        itens.add(_ItemMapa(
          nome: renem?.item ?? c.codItemRenem,
          tipo: c.isFixo ? 'Fixo' : 'Por leito',
          quantidade: qtd,
          valorUnit: renem?.valorSugerido,
          isCustom: true,
          customId: c.id,
        ));
      }
    } catch (e, st) {
      debugPrint('Erro ao carregar mapa de equipamentos: $e\n$st');
      if (mounted) {
        setState(() {
          _erroCarregar = e.toString();
          _carregando = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar equipamentos: $e')),
        );
      }
      return;
    }
    if (mounted) {
      setState(() {
        _itens = itens;
        _carregando = false;
      });
    }
  }

  Future<void> _adicionarItemNestaSala() async {
    final renem = await showDialog<RenemModel>(
      context: context,
      builder: (ctx) => _DialogBuscarRenemParaSala(
        repo: widget.repoRenem,
        nf: widget.nf,
        onSelected: (r) => Navigator.pop(ctx, r),
        onCancel: () => Navigator.pop(ctx),
      ),
    );
    if (renem == null || !mounted) return;
    final isFixo = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tipo de quantidade'),
        content: const Text('Este item é fixo (quantidade única na sala) ou por leito?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Fixo')),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Por leito')),
        ],
      ),
    );
    if (isFixo == null || !mounted) return;
    final qtd = await _solicitarQuantidade(isFixo);
    if (qtd == null || qtd < 1 || !mounted) return;
    try {
      await widget.repoSalaEquip.insert(UnidadeBlocoSalaEquipamentoModel(
        unidadeBlocoSalaId: widget.instancia.id,
        codItemRenem: renem.codItem,
        tipoQuantidade: isFixo ? 'fixo' : 'por_leito',
        quantidade: qtd.toDouble(),
      ));
      widget.onMapaAlterado();
      _carregar();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Item adicionado apenas a esta sala. Mapa atualizado.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  Future<int?> _solicitarQuantidade(bool isFixo) async {
    final c = TextEditingController(text: '1');
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isFixo ? 'Quantidade fixa' : 'Quantidade por leito'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, QuantidadeInputFormatter()],
          decoration: InputDecoration(
            labelText: isFixo ? 'Quantidade na sala' : 'Quantidade por leito',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(c.text.trim());
              Navigator.pop(ctx, n);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _excluirItemCustom(String customId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover item'),
        content: const Text('Remover este item do mapa desta sala? (Não altera o banco de padronização.)'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Não')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sim')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repoSalaEquip.delete(customId);
      widget.onMapaAlterado();
      _carregar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final leitos = widget.instancia.quantidadeLeitos;
    final temCustom = _itens.any((e) => e.isCustom);
    return AlertDialog(
      title: Text(widget.instancia.nomeInstancia),
      content: SizedBox(
        width: 520,
        child: _carregando
            ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            : _erroCarregar != null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline, size: 48, color: Theme.of(context).colorScheme.error),
                        const SizedBox(height: 16),
                        Text(
                          'Não foi possível carregar o mapa de equipamentos.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _erroCarregar!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.error,
                              ),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (temCustom) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: Colors.green.shade800, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Mapa de equipamentos desta sala foi atualizado. Itens adicionados apenas aqui (não alteram o banco de padronização).',
                                style: TextStyle(fontSize: 12, color: Colors.green.shade900),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      'Equipamentos (padrão RENEM + itens desta sala). $leitos leito(s).',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline),
                    ),
                    const SizedBox(height: 12),
                    ..._itens.map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              if (e.isCustom)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Chip(
                                    label: const Text('Novo', style: TextStyle(fontSize: 11)),
                                    backgroundColor: Colors.green.shade100,
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.nome, style: const TextStyle(fontWeight: FontWeight.w500)),
                                    Text(
                                      '${e.tipo} · Qtd: ${e.quantidade.toStringAsFixed(e.quantidade == e.quantidade.round() ? 0 : 1)}',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (e.valorUnit != null)
                                Text(
                                  widget.nf.format(e.valorUnit! * e.quantidade),
                                  style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary),
                                ),
                              if (e.isCustom && e.customId != null)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 20),
                                  onPressed: () => _excluirItemCustom(e.customId!),
                                  tooltip: 'Remover item (apenas desta sala)',
                                ),
                            ],
                          ),
                        )),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _adicionarItemNestaSala,
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text('Adicionar item (apenas nesta sala)'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.green.shade800),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fechar')),
      ],
    );
  }
}

/// Diálogo para buscar equipamento RENEM e selecionar (apenas para adicionar nesta sala).
class _DialogBuscarRenemParaSala extends StatefulWidget {
  const _DialogBuscarRenemParaSala({
    required this.repo,
    required this.nf,
    required this.onSelected,
    required this.onCancel,
  });

  final RenemRepository repo;
  final NumberFormat nf;
  final void Function(RenemModel) onSelected;
  final VoidCallback onCancel;

  @override
  State<_DialogBuscarRenemParaSala> createState() => _DialogBuscarRenemParaSalaState();
}

class _DialogBuscarRenemParaSalaState extends State<_DialogBuscarRenemParaSala> {
  final _busca = TextEditingController();
  List<RenemModel> _resultados = [];
  bool _carregando = false;
  bool _jaBuscou = false;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final texto = _busca.text.trim();
    if (texto.isEmpty) {
      setState(() {
        _resultados = [];
        _jaBuscou = false;
      });
      return;
    }
    setState(() => _carregando = true);
    try {
      final list = await widget.repo.getEquipamentos(termoBusca: texto, limite: 50);
      if (mounted) {
        setState(() {
          _resultados = list;
          _carregando = false;
          _jaBuscou = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _jaBuscou = true;
          _resultados = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar equipamento (apenas nesta sala)'),
      content: SizedBox(
        width: 460,
        height: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _busca,
              decoration: const InputDecoration(
                labelText: 'Buscar RENEM',
                hintText: 'Ex.: cama, monitor, ventilador',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _buscar(),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _resultados.isEmpty
                      ? Center(
                          child: Text(
                            _jaBuscou
                                ? 'Nenhum resultado para "${_busca.text.trim()}".'
                                : 'Digite e pressione Enter ou busque para listar.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.builder(
                          itemCount: _resultados.length,
                          itemBuilder: (context, i) {
                            final r = _resultados[i];
                            return ListTile(
                              title: Text(r.item ?? r.codItem),
                              subtitle: Text('${r.codItem} · ${widget.nf.format(r.valorSugerido ?? 0)}'),
                              onTap: () => widget.onSelected(r),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: widget.onCancel, child: const Text('Cancelar')),
        FilledButton.icon(
          onPressed: _buscar,
          icon: const Icon(Icons.search, size: 18),
          label: const Text('Buscar'),
        ),
      ],
    );
  }
}
