import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/renem/models/renem_model.dart';
import '../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../../modules/unidade_patrimonio/models/unidade_patrimonio_equipamento_model.dart';
import '../../modules/unidade_patrimonio/repositories/unidade_patrimonio_equipamento_repository.dart';
import '../../modules/unidade_patrimonio/services/patrimonio_lista_import_service.dart';
import '../../utils/renem_compatibilidade.dart';
import 'padronizar_renem_dialog.dart';

/// Lista consolidada em tabela + KPIs + filtros + padronização RENEM.
class PatrimonioConsolidadoScreen extends StatefulWidget {
  const PatrimonioConsolidadoScreen({
    super.key,
    this.onBack,
    this.onImportConcluido,
    this.inicialTransferenciaUnidade = false,
  });

  final VoidCallback? onBack;
  final VoidCallback? onImportConcluido;

  /// Ao abrir pelo KPI de transferências: ativa filtro e mapa SIGLA→CNES.
  final bool inicialTransferenciaUnidade;

  @override
  State<PatrimonioConsolidadoScreen> createState() =>
      _PatrimonioConsolidadoScreenState();
}

enum _FiltroDestino { todos, comDestino, semDestino }

enum _FiltroPadronizacao {
  todos,
  alta, // >= 90%
  media, // 70–89%
  baixa, // < 70%
  semCodigoRenem,
}

/// Ordenação ao clicar no cabeçalho % RENEM: nenhuma → maior→menor → menor→maior → nenhuma.
enum _OrdemRenemPct { nenhuma, maiorParaMenor, menorParaMaior }

/// Largura mínima da tabela (rolagem horizontal em telas estreitas).
const double _kPatrimonioTableMinWidth = 1760;

/// Opções de quantidade de linhas por página (lista filtrada).
const List<int> _kOpcoesItensPorPagina = [50, 100, 200, 300, 400, 500];

class _PatrimonioConsolidadoScreenState
    extends State<PatrimonioConsolidadoScreen> {
  final _repo = UnidadePatrimonioEquipamentoRepository();
  final _importService = PatrimonioListaImportService();
  final _buscaController = TextEditingController();

  List<UnidadePatrimonioEquipamentoModel> _lista = [];
  bool _carregando = true;
  bool _importando = false;
  String _importStatus = '';
  String? _erro;

  _FiltroDestino _filtroDestino = _FiltroDestino.todos;
  _FiltroPadronizacao _filtroPadronizacao = _FiltroPadronizacao.todos;
  String? _filtroSigla; // null = todas
  String? _filtroCnesDestino; // null = todos

  /// SIGLA (minúscula) → CNES do cadastro de unidades (para cruzar com destino).
  Map<String, String>? _siglaParaCnes;
  bool _filtroSomenteTransferencia = false;

  _OrdemRenemPct _ordemRenemPct = _OrdemRenemPct.nenhuma;

  /// Paginação da tabela (após filtros e ordenação).
  int _itensPorPagina = 50;
  int _paginaAtual = 0;

  /// IDs selecionados para padronização em lote (apenas itens que [precisam]).
  final Set<String> _selecionadosIds = <String>{};

  bool _aplicandoPadronizacao = false;

  @override
  void initState() {
    super.initState();
    _buscaController.addListener(_onFiltroChanged);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _carregar();
    if (!mounted) return;
    if (widget.inicialTransferenciaUnidade) {
      setState(() => _filtroSomenteTransferencia = true);
    }
  }

  Future<void> _carregarMapaSiglaCnes() async {
    try {
      final unidades = await UnidadeHospitalarRepository().getAll();
      final map = <String, String>{};
      for (final u in unidades) {
        final s = u.sigla?.trim().toLowerCase();
        final c = u.cnes?.trim();
        if (s != null && s.isNotEmpty && c != null && c.isNotEmpty) {
          map[s] = c;
        }
      }
      if (mounted) setState(() => _siglaParaCnes = map);
    } catch (_) {
      if (mounted) setState(() => _siglaParaCnes = {});
    }
  }

  static String _normCnesLocal(String s) =>
      s.trim().replaceAll(RegExp(r'\s+'), '');

  /// Destino CNES preenchido e diferente do CNES da unidade da coluna Localização (SIGLA).
  bool _itemEmTransferenciaUnidade(UnidadePatrimonioEquipamentoModel m) {
    final map = _siglaParaCnes;
    if (map == null) return false;
    final dest = m.destinoCnes?.trim();
    if (dest == null || dest.isEmpty) return false;
    final sigla = m.localizacaoSigla?.trim().toLowerCase();
    final destN = _normCnesLocal(dest);
    if (sigla == null || sigla.isEmpty) return true;
    final cnesOrig = map[sigla];
    if (cnesOrig == null || cnesOrig.trim().isEmpty) return true;
    return _normCnesLocal(cnesOrig) != destN;
  }

  @override
  void dispose() {
    _buscaController.removeListener(_onFiltroChanged);
    _buscaController.dispose();
    super.dispose();
  }

  void _onFiltroChanged() {
    setState(() {
      _paginaAtual = 0;
    });
  }

  List<UnidadePatrimonioEquipamentoModel> get _filtrados {
    final q = _buscaController.text.trim().toLowerCase();
    return _lista.where((m) {
      if (_filtroSomenteTransferencia) {
        if (!_itemEmTransferenciaUnidade(m)) return false;
      }
      if (_filtroDestino == _FiltroDestino.comDestino) {
        if (m.destinoCnes == null || m.destinoCnes!.trim().isEmpty) {
          return false;
        }
      }
      if (_filtroDestino == _FiltroDestino.semDestino) {
        if (m.destinoCnes != null && m.destinoCnes!.trim().isNotEmpty) {
          return false;
        }
      }
      if (_filtroSigla != null) {
        final s = m.localizacaoSigla?.trim().toUpperCase();
        if (s != _filtroSigla) return false;
      }
      if (_filtroCnesDestino != null) {
        final d = m.destinoCnes?.trim();
        if (d != _filtroCnesDestino) return false;
      }
      switch (_filtroPadronizacao) {
        case _FiltroPadronizacao.todos:
          break;
        case _FiltroPadronizacao.alta:
          if (!_padronizacaoAlta(m)) return false;
          break;
        case _FiltroPadronizacao.media:
          if (!_padronizacaoMedia(m)) return false;
          break;
        case _FiltroPadronizacao.baixa:
          if (!_padronizacaoBaixa(m)) return false;
          break;
        case _FiltroPadronizacao.semCodigoRenem:
          if (m.codItemRenem != null && m.codItemRenem!.trim().isNotEmpty) {
            return false;
          }
          break;
      }
      if (q.isEmpty) return true;
      final equip =
          (m.equipamentoTextoOrigem ?? m.equipamentoNome ?? '').toLowerCase();
      final renem = (m.codItemRenem ?? '').toLowerCase();
      final nomeRenem = (m.equipamentoNome ?? '').toLowerCase();
      final loc = (m.localizacaoSigla ?? '').toLowerCase();
      final dest = (m.destinoCnes ?? '').toLowerCase();
      final celad = (m.labelCeladGalpao ?? '').toLowerCase();
      final nPat = (m.numeroPatrimonio ?? '').toLowerCase();
      final nSer = (m.numeroSerie ?? '').toLowerCase();
      return equip.contains(q) ||
          renem.contains(q) ||
          nomeRenem.contains(q) ||
          loc.contains(q) ||
          dest.contains(q) ||
          celad.contains(q) ||
          nPat.contains(q) ||
          nSer.contains(q);
    }).toList();
  }

  /// Lista filtrada + ordenação opcional por % RENEM (cabeçalho clicável).
  List<UnidadePatrimonioEquipamentoModel> get _filtradosOrdenados {
    final list = List<UnidadePatrimonioEquipamentoModel>.from(_filtrados);
    int cmpPct(UnidadePatrimonioEquipamentoModel a,
        UnidadePatrimonioEquipamentoModel b) {
      final pa = a.compatibilidadePercentual;
      final pb = b.compatibilidadePercentual;
      if (pa == null && pb == null) return 0;
      if (pa == null) return 1;
      if (pb == null) return -1;
      return pa.compareTo(pb);
    }

    switch (_ordemRenemPct) {
      case _OrdemRenemPct.nenhuma:
        break;
      case _OrdemRenemPct.maiorParaMenor:
        list.sort((a, b) => -cmpPct(a, b));
        break;
      case _OrdemRenemPct.menorParaMaior:
        list.sort(cmpPct);
        break;
    }
    return list;
  }

  int get _totalPaginasFiltrados {
    final n = _filtradosOrdenados.length;
    if (n == 0) return 1;
    return (n + _itensPorPagina - 1) ~/ _itensPorPagina;
  }

  /// Página atual limitada ao intervalo válido (após mudança de filtros).
  int get _paginaSegura {
    final maxP = _totalPaginasFiltrados;
    if (maxP <= 0) return 0;
    if (_paginaAtual < 0) return 0;
    if (_paginaAtual >= maxP) return maxP - 1;
    return _paginaAtual;
  }

  List<UnidadePatrimonioEquipamentoModel> get _filtradosPagina {
    final all = _filtradosOrdenados;
    final p = _paginaSegura;
    final start = p * _itensPorPagina;
    if (start >= all.length) return [];
    return all.skip(start).take(_itensPorPagina).toList();
  }

  void _alternarOrdemRenemPct() {
    setState(() {
      _paginaAtual = 0;
      _ordemRenemPct = switch (_ordemRenemPct) {
        _OrdemRenemPct.nenhuma => _OrdemRenemPct.maiorParaMenor,
        _OrdemRenemPct.maiorParaMenor => _OrdemRenemPct.menorParaMaior,
        _OrdemRenemPct.menorParaMaior => _OrdemRenemPct.nenhuma,
      };
    });
  }

  /// Itens sem código RENEM, % &lt; 90 ou % nulo — elegíveis para padronizar.
  bool _precisaPadronizar(UnidadePatrimonioEquipamentoModel m) {
    final cod = m.codItemRenem?.trim();
    if (cod == null || cod.isEmpty) return true;
    final p = m.compatibilidadePercentual;
    if (p == null) return true;
    return p < 90;
  }

  void _toggleSelecionado(String? id) {
    if (id == null) return;
    setState(() {
      if (_selecionadosIds.contains(id)) {
        _selecionadosIds.remove(id);
      } else {
        _selecionadosIds.add(id);
      }
    });
  }

  bool? get _checkboxSelecionarTodos {
    final desp = _filtradosOrdenados
        .where((m) => _precisaPadronizar(m) && m.id != null)
        .toList();
    if (desp.isEmpty) return false;
    final ids = desp.map((e) => e.id!).toSet();
    final sel = ids.intersection(_selecionadosIds);
    if (sel.length == ids.length) return true;
    if (sel.isEmpty) return false;
    return null;
  }

  void _alternarSelecionarTodosFiltrados() {
    final desp = _filtradosOrdenados
        .where((m) => _precisaPadronizar(m) && m.id != null)
        .map((m) => m.id!)
        .toSet();
    setState(() {
      if (desp.isEmpty) return;
      if (_checkboxSelecionarTodos == true) {
        for (final id in desp) {
          _selecionadosIds.remove(id);
        }
      } else {
        _selecionadosIds.addAll(desp);
      }
    });
  }

  UnidadePatrimonioEquipamentoModel _modelComRenem(
    UnidadePatrimonioEquipamentoModel m,
    RenemModel r,
    double pct,
  ) {
    return UnidadePatrimonioEquipamentoModel(
      id: m.id,
      unidadeId: m.unidadeId,
      codItemRenem: r.codItem,
      equipamentoNome: r.item,
      equipamentoTextoOrigem: m.equipamentoTextoOrigem,
      compatibilidadePercentual: pct,
      localizacaoSigla: m.localizacaoSigla,
      destinoCnes: m.destinoCnes,
      importBatchId: m.importBatchId,
      origem: m.origem,
      marca: m.marca,
      numeroPatrimonio: m.numeroPatrimonio,
      numeroSerie: m.numeroSerie,
      createdAt: m.createdAt,
      galpaoId: m.galpaoId,
      galpaoNumero: m.galpaoNumero,
      galpaoTipoArmazenamento: m.galpaoTipoArmazenamento,
    );
  }

  Future<void> _aplicarRenemAItens(
    List<UnidadePatrimonioEquipamentoModel> itens,
    RenemModel r,
  ) async {
    if (itens.isEmpty) return;
    setState(() => _aplicandoPadronizacao = true);
    try {
      for (final m in itens) {
        if (m.id == null) continue;
        final texto = m.equipamentoTextoOrigem ?? m.equipamentoNome ?? '';
        final refRenem = '${r.item ?? ''} ${r.definicao ?? ''}'.trim();
        final pct = compatibilidadeRenemImportacao(texto, refRenem);
        await _repo.update(_modelComRenem(m, r, pct));
      }
      if (!mounted) return;
      setState(() {
        _selecionadosIds.clear();
      });
      await _carregar();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            itens.length == 1
                ? 'Item padronizado com RENEM ${r.codItem}.'
                : '${itens.length} itens padronizados com RENEM ${r.codItem}.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _aplicandoPadronizacao = false);
    }
  }

  Future<void> _padronizarUm(UnidadePatrimonioEquipamentoModel m) async {
    final r = await showPadronizarRenemDialog(
      context,
      titulo: 'Padronizar equipamento',
    );
    if (r == null || !mounted) return;
    await _aplicarRenemAItens([m], r);
  }

  void _irPaginaAnterior() {
    if (_paginaSegura <= 0) return;
    setState(() => _paginaAtual = _paginaSegura - 1);
  }

  void _irPaginaProxima() {
    final maxI = _totalPaginasFiltrados - 1;
    if (_paginaSegura >= maxI) return;
    setState(() => _paginaAtual = _paginaSegura + 1);
  }

  Future<void> _padronizarSelecionados() async {
    if (_selecionadosIds.isEmpty) return;
    final itens = _lista
        .where((e) =>
            e.id != null &&
            _selecionadosIds.contains(e.id!) &&
            _precisaPadronizar(e))
        .toList();
    if (itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum item despadronizado selecionado.'),
        ),
      );
      return;
    }
    final r = await showPadronizarRenemDialog(
      context,
      titulo: 'Padronizar em lote (${itens.length} itens)',
    );
    if (r == null || !mounted) return;
    await _aplicarRenemAItens(itens, r);
  }

  bool _padronizacaoAlta(UnidadePatrimonioEquipamentoModel m) {
    final p = m.compatibilidadePercentual;
    return m.codItemRenem != null &&
        m.codItemRenem!.trim().isNotEmpty &&
        p != null &&
        p >= 90;
  }

  bool _padronizacaoMedia(UnidadePatrimonioEquipamentoModel m) {
    final p = m.compatibilidadePercentual;
    return m.codItemRenem != null &&
        m.codItemRenem!.trim().isNotEmpty &&
        p != null &&
        p >= 70 &&
        p < 90;
  }

  bool _padronizacaoBaixa(UnidadePatrimonioEquipamentoModel m) {
    final p = m.compatibilidadePercentual;
    final temCod = m.codItemRenem != null && m.codItemRenem!.trim().isNotEmpty;
    if (!temCod) return false;
    return p == null || p < 70;
  }

  /// KPIs sobre a base completa (não filtrada).
  _KpiPatrimonio _kpiGeral() {
    var comDestino = 0;
    var alta = 0;
    var media = 0;
    var baixa = 0;
    var semCod = 0;
    var celad = 0;
    for (final m in _lista) {
      if (m.destinoCnes != null && m.destinoCnes!.trim().isNotEmpty) {
        comDestino++;
      }
      if (m.galpaoId != null) celad++;
      final temCod =
          m.codItemRenem != null && m.codItemRenem!.trim().isNotEmpty;
      if (!temCod) {
        semCod++;
        continue;
      }
      final p = m.compatibilidadePercentual;
      if (p == null || p < 70) {
        baixa++;
      } else if (p < 90) {
        media++;
      } else {
        alta++;
      }
    }
    return _KpiPatrimonio(
      total: _lista.length,
      comDestino: comDestino,
      semDestino: _lista.length - comDestino,
      padronAlta: alta,
      padronMedia: media,
      padronBaixa: baixa,
      semCodigoRenem: semCod,
      celadGalpao: celad,
    );
  }

  List<String> _siglasDistintas() {
    final s = <String>{};
    for (final m in _lista) {
      final v = m.localizacaoSigla?.trim();
      if (v != null && v.isNotEmpty) s.add(v.toUpperCase());
    }
    final l = s.toList()..sort();
    return l;
  }

  List<String> _cnesDestinoDistintos() {
    final s = <String>{};
    for (final m in _lista) {
      final v = m.destinoCnes?.trim();
      if (v != null && v.isNotEmpty) s.add(v);
    }
    final l = s.toList()..sort();
    return l;
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repo.getConsolidado();
      if (mounted) {
        setState(() {
          _lista = list;
          _carregando = false;
          _paginaAtual = 0;
        });
      }
      await _carregarMapaSiglaCnes();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  Future<void> _importarPlanilha() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx', 'xls'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    if (!mounted) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível ler o arquivo.')));
      return;
    }
    final ext = file.extension ?? 'csv';
    setState(() {
      _importando = true;
      _importStatus = 'Iniciando...';
    });
    try {
      final r = await _importService.importar(
        bytes: bytes,
        extensao: ext,
        onLog: (_) {},
        onProgressStatus: (s) {
          if (mounted) setState(() => _importStatus = s);
        },
      );
      if (!mounted) return;
      setState(() {
        _importando = false;
        _importStatus = '';
      });
      widget.onImportConcluido?.call();
      await _carregar();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Importação concluída'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    'Inseridos: ${r.inseridos} · Ignorados (vazios): ${r.ignorados}'),
                if (r.erros.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Avisos:',
                      style: Theme.of(context).textTheme.titleSmall),
                  ...r.erros.take(12).map((e) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(e, style: const TextStyle(fontSize: 12)),
                      )),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importando = false;
        _importStatus = '';
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat.decimalPattern('pt_BR');
    final kpi = _kpiGeral();
    final filtrados = _filtrados;
    final pag = _filtradosPagina;
    final pSeg = _paginaSegura;
    final nFil = filtrados.length;
    final iniExib = nFil == 0 ? 0 : pSeg * _itensPorPagina + 1;
    final fimExib =
        nFil == 0 ? 0 : math.min((pSeg + 1) * _itensPorPagina, nFil);

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Patrimônio consolidado'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: 'Subir planilha (CSV/XLSX)',
            onPressed: _importando ? null : _importarPlanilha,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando || _importando ? null : _carregar,
          ),
        ],
      ),
      body: Stack(
        children: [
          _carregando
              ? const Center(child: CircularProgressIndicator())
              : _erro != null
                  ? Center(child: Text(_erro!))
                  : _lista.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 64,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outline
                                      .withValues(alpha: 0.7),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Nenhum equipamento importado ainda.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  onPressed:
                                      _importando ? null : _importarPlanilha,
                                  icon: const Icon(Icons.upload_file),
                                  label:
                                      const Text('Subir planilha consolidada'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                              child: Text(
                                'LISTA ACOMPANHAMENTO: EQUIPAMENTO · LOCALIZAÇÃO (SIGLA) · DESTINO (CNES). '
                                'Padronização = aderência ao item oficial da tabela RENEM.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color:
                                          Theme.of(context).colorScheme.outline,
                                    ),
                              ),
                            ),
                            _KpiBar(kpi: kpi, nf: nf),
                            if (_siglaParaCnes != null)
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 0, 12, 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FilterChip(
                                    avatar: Icon(
                                      Icons.swap_horiz,
                                      size: 18,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                                    label: const Text(
                                      'Em transferência entre unidades (destino CNES ≠ unidade atual)',
                                    ),
                                    selected: _filtroSomenteTransferencia,
                                    onSelected: (v) => setState(() {
                                      _filtroSomenteTransferencia = v;
                                      _paginaAtual = 0;
                                    }),
                                  ),
                                ),
                              ),
                            _FiltrosBar(
                              buscaController: _buscaController,
                              filtroDestino: _filtroDestino,
                              filtroPadronizacao: _filtroPadronizacao,
                              filtroSigla: _filtroSigla,
                              filtroCnes: _filtroCnesDestino,
                              siglas: _siglasDistintas(),
                              cnesList: _cnesDestinoDistintos(),
                              totalLista: _lista.length,
                              totalFiltrado: nFil,
                              inicioExibicao: iniExib,
                              fimExibicao: fimExib,
                              itensPorPagina: _itensPorPagina,
                              paginaAtual: pSeg,
                              totalPaginas: _totalPaginasFiltrados,
                              onDestinoChanged: (v) => setState(() {
                                _filtroDestino = v;
                                _paginaAtual = 0;
                              }),
                              onPadronChanged: (v) => setState(() {
                                _filtroPadronizacao = v;
                                _paginaAtual = 0;
                              }),
                              onSiglaChanged: (v) => setState(() {
                                _filtroSigla = v;
                                _paginaAtual = 0;
                              }),
                              onCnesChanged: (v) => setState(() {
                                _filtroCnesDestino = v;
                                _paginaAtual = 0;
                              }),
                              onItensPorPaginaChanged: (v) => setState(() {
                                _itensPorPagina = v;
                                _paginaAtual = 0;
                              }),
                              onPaginaAnterior: _irPaginaAnterior,
                              onPaginaProxima: _irPaginaProxima,
                              onLimparFiltros: () => setState(() {
                                _filtroDestino = _FiltroDestino.todos;
                                _filtroPadronizacao = _FiltroPadronizacao.todos;
                                _filtroSigla = null;
                                _filtroCnesDestino = null;
                                _filtroSomenteTransferencia = false;
                                _buscaController.clear();
                                _selecionadosIds.clear();
                                _paginaAtual = 0;
                              }),
                            ),
                            _ToolbarPadronizacao(
                              selecionados: _selecionadosIds.length,
                              onPadronizarLote: _aplicandoPadronizacao
                                  ? null
                                  : _padronizarSelecionados,
                              onLimparSelecao: () =>
                                  setState(_selecionadosIds.clear),
                            ),
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final wTabela = math.max(
                                      constraints.maxWidth,
                                      _kPatrimonioTableMinWidth,
                                    );
                                    return Scrollbar(
                                      thumbVisibility: true,
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: SizedBox(
                                          width: wTabela,
                                          height: constraints.maxHeight,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .outlineVariant,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(7),
                                              child: Scrollbar(
                                                thumbVisibility: true,
                                                child: ListView.builder(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 8),
                                                  itemCount: pag.length + 1,
                                                  itemBuilder:
                                                      (context, index) {
                                                    if (index == 0) {
                                                      return _PatrimonioTableHeader(
                                                        ordemRenemPct:
                                                            _ordemRenemPct,
                                                        onRenemPctTap:
                                                            _alternarOrdemRenemPct,
                                                        selecionarTodosValue:
                                                            _checkboxSelecionarTodos,
                                                        onSelecionarTodos:
                                                            _alternarSelecionarTodosFiltrados,
                                                      );
                                                    }
                                                    final m = pag[index - 1];
                                                    final sel = m.id != null &&
                                                        _selecionadosIds
                                                            .contains(m.id!);
                                                    final linhaGlobal =
                                                        pSeg * _itensPorPagina +
                                                            (index - 1);
                                                    return Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Divider(
                                                          height: 1,
                                                          color: Theme.of(
                                                                  context)
                                                              .colorScheme
                                                              .outlineVariant,
                                                        ),
                                                        _PatrimonioTableRow(
                                                          m: m,
                                                          nf: nf,
                                                          indexLinha:
                                                              linhaGlobal,
                                                          selecionado: sel,
                                                          podeSelecionar:
                                                              _precisaPadronizar(
                                                                  m),
                                                          onToggleSelecao: () =>
                                                              _toggleSelecionado(
                                                                  m.id),
                                                          onPadronizar:
                                                              _aplicandoPadronizacao ||
                                                                      !_precisaPadronizar(
                                                                          m)
                                                                  ? null
                                                                  : () =>
                                                                      _padronizarUm(
                                                                          m),
                                                        ),
                                                      ],
                                                    );
                                                  },
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
          if (_importando)
            Container(
              color: Colors.black26,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 320,
                          child: Text(
                            _importStatus.isEmpty
                                ? 'Importando planilha e calculando compatibilidade RENEM...'
                                : _importStatus,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_aplicandoPadronizacao)
            Container(
              color: Colors.black26,
              child: const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(width: 16),
                        Text('Salvando padronização RENEM…'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolbarPadronizacao extends StatelessWidget {
  const _ToolbarPadronizacao({
    required this.selecionados,
    required this.onPadronizarLote,
    required this.onLimparSelecao,
  });

  final int selecionados;
  final VoidCallback? onPadronizarLote;
  final VoidCallback onLimparSelecao;

  @override
  Widget build(BuildContext context) {
    if (selecionados == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        elevation: 1,
        borderRadius: BorderRadius.circular(8),
        color: Theme.of(context)
            .colorScheme
            .primaryContainer
            .withValues(alpha: 0.35),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.checklist_rtl,
                  color: Theme.of(context).colorScheme.primary),
              Text(
                '$selecionados selecionado(s) (despadronizados)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              FilledButton.icon(
                onPressed: onPadronizarLote,
                icon: const Icon(Icons.auto_fix_high, size: 20),
                label: const Text('Padronizar RENEM em lote'),
              ),
              TextButton(
                onPressed: onLimparSelecao,
                child: const Text('Limpar seleção'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiPatrimonio {
  const _KpiPatrimonio({
    required this.total,
    required this.comDestino,
    required this.semDestino,
    required this.padronAlta,
    required this.padronMedia,
    required this.padronBaixa,
    required this.semCodigoRenem,
    required this.celadGalpao,
  });

  final int total;
  final int comDestino;
  final int semDestino;
  final int padronAlta;
  final int padronMedia;
  final int padronBaixa;
  final int semCodigoRenem;
  final int celadGalpao;
}

class _KpiBar extends StatelessWidget {
  const _KpiBar({required this.kpi, required this.nf});

  final _KpiPatrimonio kpi;
  final NumberFormat nf;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          _MiniKpi(
            icon: Icons.inventory_2_outlined,
            label: 'Total de itens',
            value: nf.format(kpi.total),
            color: cs.primary,
          ),
          _MiniKpi(
            icon: Icons.flag_outlined,
            label: 'Com destino (CNES)',
            value: nf.format(kpi.comDestino),
            subtitle: '${kpi.semDestino} sem destino',
            color: Colors.teal.shade700,
          ),
          _MiniKpi(
            icon: Icons.warehouse_outlined,
            label: 'CELAD / galpão',
            value: nf.format(kpi.celadGalpao),
            color: Colors.indigo.shade700,
          ),
          _MiniKpi(
            icon: Icons.check_circle_outline,
            label: 'RENEM ≥ 90% (alta)',
            value: nf.format(kpi.padronAlta),
            color: Colors.green.shade800,
          ),
          _MiniKpi(
            icon: Icons.warning_amber_outlined,
            label: 'RENEM 70–89%',
            value: nf.format(kpi.padronMedia),
            color: Colors.orange.shade800,
          ),
          _MiniKpi(
            icon: Icons.error_outline,
            label: 'RENEM < 70% ou incerto',
            value: nf.format(kpi.padronBaixa),
            color: Colors.red.shade800,
          ),
          _MiniKpi(
            icon: Icons.help_outline,
            label: 'Sem código RENEM',
            value: nf.format(kpi.semCodigoRenem),
            color: cs.outline,
          ),
        ],
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 140, maxWidth: 200),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: color.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                      maxLines: 2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FiltrosBar extends StatelessWidget {
  const _FiltrosBar({
    required this.buscaController,
    required this.filtroDestino,
    required this.filtroPadronizacao,
    required this.filtroSigla,
    required this.filtroCnes,
    required this.siglas,
    required this.cnesList,
    required this.totalLista,
    required this.totalFiltrado,
    required this.inicioExibicao,
    required this.fimExibicao,
    required this.itensPorPagina,
    required this.paginaAtual,
    required this.totalPaginas,
    required this.onDestinoChanged,
    required this.onPadronChanged,
    required this.onSiglaChanged,
    required this.onCnesChanged,
    required this.onItensPorPaginaChanged,
    required this.onPaginaAnterior,
    required this.onPaginaProxima,
    required this.onLimparFiltros,
  });

  final TextEditingController buscaController;
  final _FiltroDestino filtroDestino;
  final _FiltroPadronizacao filtroPadronizacao;
  final String? filtroSigla;
  final String? filtroCnes;
  final List<String> siglas;
  final List<String> cnesList;
  final int totalLista;
  final int totalFiltrado;
  final int inicioExibicao;
  final int fimExibicao;
  final int itensPorPagina;
  final int paginaAtual;
  final int totalPaginas;
  final void Function(_FiltroDestino) onDestinoChanged;
  final void Function(_FiltroPadronizacao) onPadronChanged;
  final void Function(String?) onSiglaChanged;
  final void Function(String?) onCnesChanged;
  final void Function(int) onItensPorPaginaChanged;
  final VoidCallback onPaginaAnterior;
  final VoidCallback onPaginaProxima;
  final VoidCallback onLimparFiltros;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: buscaController,
                  decoration: const InputDecoration(
                    hintText: 'Buscar equipamento, RENEM, SIGLA, CNES, CELAD…',
                    prefixIcon: Icon(Icons.search, size: 22),
                    isDense: true,
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onLimparFiltros,
                icon: const Icon(Icons.filter_alt_off, size: 20),
                label: const Text('Limpar'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<_FiltroDestino>(
                  initialValue: filtroDestino,
                  decoration: const InputDecoration(
                    labelText: 'Destino',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: _FiltroDestino.todos,
                      child: Text('Todos'),
                    ),
                    DropdownMenuItem(
                      value: _FiltroDestino.comDestino,
                      child: Text('Com CNES destino'),
                    ),
                    DropdownMenuItem(
                      value: _FiltroDestino.semDestino,
                      child: Text('Sem destino'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) onDestinoChanged(v);
                  },
                ),
              ),
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String?>(
                  initialValue: filtroCnes,
                  decoration: const InputDecoration(
                    labelText: 'Para onde vão (CNES)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todos os destinos'),
                    ),
                    ...cnesList.map(
                      (c) => DropdownMenuItem<String?>(
                        value: c,
                        child: Text(c, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: onCnesChanged,
                ),
              ),
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<String?>(
                  initialValue: filtroSigla,
                  decoration: const InputDecoration(
                    labelText: 'Localização (SIGLA)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todas'),
                    ),
                    ...siglas.map(
                      (s) => DropdownMenuItem<String?>(
                        value: s,
                        child: Text(s),
                      ),
                    ),
                  ],
                  onChanged: onSiglaChanged,
                ),
              ),
              SizedBox(
                width: 260,
                child: DropdownButtonFormField<_FiltroPadronizacao>(
                  initialValue: filtroPadronizacao,
                  decoration: const InputDecoration(
                    labelText: 'Padronização RENEM',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: _FiltroPadronizacao.todos,
                      child: Text('Todos os níveis'),
                    ),
                    DropdownMenuItem(
                      value: _FiltroPadronizacao.alta,
                      child: Text('Alta (≥ 90%)'),
                    ),
                    DropdownMenuItem(
                      value: _FiltroPadronizacao.media,
                      child: Text('Média (70–89%)'),
                    ),
                    DropdownMenuItem(
                      value: _FiltroPadronizacao.baixa,
                      child: Text('Baixa (< 70%)'),
                    ),
                    DropdownMenuItem(
                      value: _FiltroPadronizacao.semCodigoRenem,
                      child: Text('Sem código RENEM'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) onPadronChanged(v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                label: Text(
                  totalFiltrado == 0
                      ? 'Nenhum resultado nos filtros (total cadastrado: $totalLista)'
                      : 'Linhas $inicioExibicao–$fimExibicao de $totalFiltrado filtrados · total cadastrado: $totalLista',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ),
              const Text('Por página:', style: TextStyle(fontSize: 12)),
              DropdownButton<int>(
                value: itensPorPagina,
                items: [
                  for (final n in _kOpcoesItensPorPagina)
                    DropdownMenuItem(value: n, child: Text('$n')),
                ],
                onChanged: (v) {
                  if (v != null) onItensPorPaginaChanged(v);
                },
              ),
              IconButton(
                tooltip: 'Página anterior',
                onPressed: paginaAtual <= 0 ? null : onPaginaAnterior,
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                totalPaginas <= 0
                    ? '—'
                    : 'Página ${paginaAtual + 1} / $totalPaginas',
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              IconButton(
                tooltip: 'Próxima página',
                onPressed:
                    paginaAtual >= totalPaginas - 1 ? null : onPaginaProxima,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Cabeçalho da tabela (rolagem horizontal na tela pai).
class _PatrimonioTableHeader extends StatelessWidget {
  const _PatrimonioTableHeader({
    required this.ordemRenemPct,
    required this.onRenemPctTap,
    required this.selecionarTodosValue,
    required this.onSelecionarTodos,
  });

  final _OrdemRenemPct ordemRenemPct;
  final VoidCallback onRenemPctTap;
  final bool? selecionarTodosValue;
  final VoidCallback onSelecionarTodos;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final headerStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: cs.onSurface,
          fontSize: 11,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Tooltip(
              message: 'Selecionar despadronizados visíveis (para lote)',
              child: Checkbox(
                tristate: true,
                value: selecionarTodosValue,
                onChanged: (_) => onSelecionarTodos(),
              ),
            ),
          ),
          _h('Equipamento (texto da planilha)', 3, headerStyle),
          _h('Local (SIGLA)', 1, headerStyle),
          _h('Nº patrim.', 1, headerStyle),
          _h('Nº série', 1, headerStyle),
          _h('CELAD', 1, headerStyle),
          _h('Cód. RENEM', 1, headerStyle),
          _h('Item RENEM (padrão)', 2, headerStyle),
          _h('Padronização', 1, headerStyle),
          _hRenemPct(context, headerStyle, cs),
          _h('Destino (CNES)', 1, headerStyle),
          SizedBox(
            width: 100,
            child: Text('Ações', style: headerStyle),
          ),
        ],
      ),
    );
  }

  Widget _h(String t, int flex, TextStyle? style) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Text(t, style: style, maxLines: 2),
      ),
    );
  }

  Widget _hRenemPct(
    BuildContext context,
    TextStyle? headerStyle,
    ColorScheme cs,
  ) {
    IconData icon;
    String tooltip;
    switch (ordemRenemPct) {
      case _OrdemRenemPct.nenhuma:
        icon = Icons.swap_vert;
        tooltip = 'Ordenar por % RENEM (maior → menor)';
        break;
      case _OrdemRenemPct.maiorParaMenor:
        icon = Icons.arrow_downward;
        tooltip = 'Ordenado: maior % primeiro. Toque: menor → maior';
        break;
      case _OrdemRenemPct.menorParaMaior:
        icon = Icons.arrow_upward;
        tooltip = 'Ordenado: menor % primeiro. Toque: remover ordenação';
        break;
    }

    return Expanded(
      flex: 1,
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Tooltip(
          message: tooltip,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onRenemPctTap,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        '% RENEM',
                        style: headerStyle?.copyWith(
                          color: ordemRenemPct != _OrdemRenemPct.nenhuma
                              ? cs.primary
                              : headerStyle.color,
                        ),
                      ),
                    ),
                    Icon(
                      icon,
                      size: 16,
                      color: ordemRenemPct != _OrdemRenemPct.nenhuma
                          ? cs.primary
                          : cs.outline,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PatrimonioTableRow extends StatelessWidget {
  const _PatrimonioTableRow({
    required this.m,
    required this.nf,
    required this.indexLinha,
    required this.selecionado,
    required this.podeSelecionar,
    required this.onToggleSelecao,
    required this.onPadronizar,
  });

  final UnidadePatrimonioEquipamentoModel m;
  final NumberFormat nf;
  final int indexLinha;
  final bool selecionado;
  final bool podeSelecionar;
  final VoidCallback onToggleSelecao;
  final VoidCallback? onPadronizar;

  static const _fontPeq = TextStyle(fontSize: 11, height: 1.2);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final zebra = indexLinha.isEven
        ? cs.surfaceContainerLow.withValues(alpha: 0.35)
        : null;
    final equip =
        m.equipamentoTextoOrigem ?? m.equipamentoNome ?? m.codItemRenem ?? '—';
    final celad = m.labelCeladGalpao;
    final pct = m.compatibilidadePercentual;
    final temDestino =
        m.destinoCnes != null && m.destinoCnes!.trim().isNotEmpty;

    final pad = _padronizacaoChip(context, m);

    return Material(
      color: zebra,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 40,
              child: podeSelecionar
                  ? Checkbox(
                      value: selecionado,
                      onChanged: (_) => onToggleSelecao(),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              flex: 3,
              child: Text(
                equip,
                style:
                    const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              flex: 1,
              child: Text(m.localizacaoSigla ?? '—', style: _fontPeq),
            ),
            Expanded(
              flex: 1,
              child: SelectableText(
                m.numeroPatrimonio ?? '—',
                style: _fontPeq,
              ),
            ),
            Expanded(
              flex: 1,
              child: SelectableText(
                m.numeroSerie ?? '—',
                style: _fontPeq,
              ),
            ),
            Expanded(
              flex: 1,
              child: celad != null
                  ? Text(
                      celad,
                      style: TextStyle(
                        color: cs.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                    )
                  : const Text('—', style: _fontPeq),
            ),
            Expanded(
              flex: 1,
              child: SelectableText(
                m.codItemRenem ?? '—',
                style: _fontPeq,
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                m.equipamentoNome ?? '—',
                style: _fontPeq,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(flex: 1, child: pad),
            Expanded(
              flex: 1,
              child: pct != null
                  ? Text(
                      '${nf.format(pct)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        color: pct >= 90
                            ? Colors.green.shade800
                            : pct >= 70
                                ? Colors.orange.shade800
                                : Colors.red.shade800,
                      ),
                    )
                  : const Text('—', style: _fontPeq),
            ),
            Expanded(
              flex: 1,
              child: temDestino
                  ? Chip(
                      label: Text(
                        m.destinoCnes!,
                        style: const TextStyle(fontSize: 10),
                      ),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: cs.primaryContainer,
                    )
                  : Chip(
                      label: const Text('Não informado',
                          style: TextStyle(fontSize: 10)),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: cs.surfaceContainerHighest,
                    ),
            ),
            SizedBox(
              width: 100,
              child: onPadronizar != null
                  ? TextButton(
                      onPressed: onPadronizar,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Padronizar',
                          style: TextStyle(fontSize: 11)),
                    )
                  : const Text('—', style: _fontPeq),
            ),
          ],
        ),
      ),
    );
  }

  Widget _padronizacaoChip(
      BuildContext context, UnidadePatrimonioEquipamentoModel m) {
    final cs = Theme.of(context).colorScheme;
    final temCod = m.codItemRenem != null && m.codItemRenem!.trim().isNotEmpty;
    if (!temCod) {
      return Chip(
        label: const Text('Sem RENEM', style: TextStyle(fontSize: 11)),
        backgroundColor: cs.outline.withValues(alpha: 0.15),
        visualDensity: VisualDensity.compact,
      );
    }
    final p = m.compatibilidadePercentual;
    if (p == null) {
      return Chip(
        label: const Text('Indefinido', style: TextStyle(fontSize: 11)),
        backgroundColor: Colors.grey.shade300,
        visualDensity: VisualDensity.compact,
      );
    }
    if (p >= 90) {
      return Chip(
        label: const Text('Alta', style: TextStyle(fontSize: 11)),
        backgroundColor: Colors.green.shade100,
        visualDensity: VisualDensity.compact,
      );
    }
    if (p >= 70) {
      return Chip(
        label: const Text('Média', style: TextStyle(fontSize: 11)),
        backgroundColor: Colors.orange.shade100,
        visualDensity: VisualDensity.compact,
      );
    }
    return Chip(
      label: const Text('Revisar', style: TextStyle(fontSize: 11)),
      backgroundColor: Colors.red.shade100,
      visualDensity: VisualDensity.compact,
    );
  }
}
