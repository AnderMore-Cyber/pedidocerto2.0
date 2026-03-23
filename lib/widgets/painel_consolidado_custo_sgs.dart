import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../modules/custo_unidade/models/custo_unidade_importacao_model.dart';
import '../modules/custo_unidade/repositories/custo_unidade_importacao_repository.dart';
import '../modules/indicasus/models/indicasus_importacao_model.dart';
import '../modules/indicasus/repositories/indicasus_importacao_repository.dart';
import '../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../modules/unidades_lotacao/repositories/gabinete_gestao_hospitalar_repository.dart';
import '../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../screens/unidades/custo_unidade/importar_custo_screen.dart';
import '../screens/unidades/custo_unidade/importar_indicasus_screen.dart';

/// Painel consolidado de custos (Apurasus) e indicadores (SGS) para unidades sob gestão hospitalar.
class PainelConsolidadoCustoSgs extends StatefulWidget {
  const PainelConsolidadoCustoSgs({super.key, this.onDadosAtualizados});

  final VoidCallback? onDadosAtualizados;

  @override
  State<PainelConsolidadoCustoSgs> createState() =>
      _PainelConsolidadoCustoSgsState();
}

class _PainelConsolidadoCustoSgsState extends State<PainelConsolidadoCustoSgs> {
  final _repoCusto = CustoUnidadeImportacaoRepository();
  final _repoSgs = IndicasusImportacaoRepository();
  final _repoUnidades = UnidadeHospitalarRepository();
  final _repoGestaoHospitalar = GabineteGestaoHospitalarRepository();
  final _fmtMoeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);
  final _fmtNumero = NumberFormat.decimalPattern('pt_BR');

  bool _carregando = true;
  String? _erro;
  List<UnidadeHospitalarModel> _unidades = [];
  List<CustoUnidadeImportacaoModel> _custo = [];
  List<IndicasusImportacaoModel> _sgs = [];
  int? _anoSelecionado;
  bool _compararAnoAnterior = true;
  String? _unidadeSelecionadaParaLancamento;

  /// Vazio = visualizar todas as unidades (gestão). Com IDs = filtrar gráficos/KPI.
  final Set<String> _filtroUnidadesIds = <String>{};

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
      final results = await Future.wait([
        _repoUnidades.getAll(),
        _repoGestaoHospitalar.getUnidadeIds(),
        _repoCusto.getAll(),
        _repoSgs.getAll(),
      ]);
      final todasUnidades = results[0] as List<UnidadeHospitalarModel>;
      final idsGestao = (results[1] as List<String>).toSet();
      final custo = results[2] as List<CustoUnidadeImportacaoModel>;
      final sgs = results[3] as List<IndicasusImportacaoModel>;
      final unidades = todasUnidades
          .where((u) => u.id != null && idsGestao.contains(u.id!))
          .toList()
        ..sort((a, b) => a.nome.compareTo(b.nome));
      final custoGestao =
          custo.where((e) => idsGestao.contains(e.unidadeId)).toList();
      final sgsGestao =
          sgs.where((e) => idsGestao.contains(e.unidadeId)).toList();
      final anos = custoGestao.map((e) => e.anoCompetencia).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
      if (!mounted) return;
      setState(() {
        _unidades = unidades;
        _custo = custoGestao;
        _sgs = sgsGestao;
        _anoSelecionado = anos.isNotEmpty ? anos.first : null;
        _unidadeSelecionadaParaLancamento =
            unidades.isNotEmpty ? unidades.first.id : null;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  Map<String, String> get _nomeUnidadePorId => {
        for (final u in _unidades) (u.id ?? ''): u.nome,
      };

  String? _primeiraLetraAlfanum(String p) {
    for (final r in p.runes) {
      final ch = String.fromCharCode(r);
      if (RegExp(r'[A-Za-zÀ-ÿ0-9]').hasMatch(ch)) {
        return ch.toUpperCase();
      }
    }
    return null;
  }

  /// Sigla cadastrada ou abreviação estável (não estoura o layout).
  String _siglaExibicao(UnidadeHospitalarModel u) {
    final raw = u.sigla?.trim();
    if (raw != null && raw.isNotEmpty) return raw.toUpperCase();
    final nome = u.nome.trim();
    if (nome.isEmpty) return '—';
    final parts =
        nome.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final buf = StringBuffer();
      for (final p in parts) {
        final c = _primeiraLetraAlfanum(p);
        if (c != null) buf.write(c);
        if (buf.length >= 6) break;
      }
      if (buf.isNotEmpty) return buf.toString();
    }
    if (nome.length <= 8) return nome.toUpperCase();
    return '${nome.substring(0, 8).trim()}…';
  }

  String _siglaPorUnidadeId(String unidadeId) {
    for (final u in _unidades) {
      if (u.id == unidadeId) return _siglaExibicao(u);
    }
    final n = _nomeUnidadePorId[unidadeId];
    if (n == null || n.isEmpty) return '—';
    return n.length <= 8 ? n.toUpperCase() : '${n.substring(0, 8)}…';
  }

  /// IDs usados nos cálculos: sem filtro = todas as unidades da gestão.
  Set<String> get _idsFiltroEfetivo {
    if (_filtroUnidadesIds.isEmpty) {
      return _unidades.map((u) => u.id!).toSet();
    }
    return Set<String>.from(_filtroUnidadesIds);
  }

  List<CustoUnidadeImportacaoModel> _importacoesCustoAno(int ano) {
    final ids = _idsFiltroEfetivo;
    return _custo
        .where((e) => e.anoCompetencia == ano && ids.contains(e.unidadeId))
        .toList();
  }

  String _normLinha(String s) {
    return s
        .trim()
        .replaceAll('η', 'ç')
        .replaceAll('α', 'á')
        .replaceAll('ι', 'í')
        .replaceAll('ν', 'ú')
        .replaceAll('σ', 'ó')
        .replaceAll('β', 'â')
        .replaceAll('ϊ', 'ã')
        .replaceAll('Σ', 'Ó');
  }

  bool _ehLinhaResumo(String itemCusto) {
    final n = _normLinha(itemCusto);
    return CustoUnidadeImportacaoModel.itensResumido
        .map(_normLinha)
        .contains(n);
  }

  Map<String, double> _totaisCategoriasResumo(int ano) {
    final out = <String, double>{};
    for (final imp in _importacoesCustoAno(ano)) {
      for (final l in imp.linhasResumido) {
        if (l.itemCusto.toUpperCase().contains('TOTAL GERAL')) continue;
        final k = l.itemCusto.trim();
        out[k] = (out[k] ?? 0) + l.total;
      }
    }
    return out;
  }

  /// Soma subitens sob cada categoria de resumo (uma camada).
  Map<String, Map<String, double>> _subcategoriasPorCategoria(int ano) {
    final global = <String, Map<String, double>>{};
    for (final imp in _importacoesCustoAno(ano)) {
      String? parent;
      for (final l in imp.linhas) {
        final nome = l.itemCusto.trim();
        if (nome.toUpperCase().contains('TOTAL GERAL')) continue;
        if (_ehLinhaResumo(nome)) {
          parent = nome;
          continue;
        }
        if (parent == null) continue;
        final m = global.putIfAbsent(parent, () => <String, double>{});
        m[nome] = (m[nome] ?? 0) + l.total;
      }
    }
    return global;
  }

  String _fmtMoedaCompacta(double v) {
    final abs = v.abs();
    if (abs >= 1e9) return 'R\$ ${(v / 1e9).toStringAsFixed(1)} bi';
    if (abs >= 1e6) return 'R\$ ${(v / 1e6).toStringAsFixed(1)} mi';
    if (abs >= 1e3) return 'R\$ ${(v / 1e3).toStringAsFixed(0)} mil';
    return _fmtMoeda.format(v);
  }

  double _totalAnoImportacao(CustoUnidadeImportacaoModel imp) {
    for (final l in imp.linhasResumido) {
      if (l.itemCusto.toUpperCase().contains('TOTAL GERAL')) return l.total;
    }
    return 0;
  }

  List<int> get _anosDisponiveis {
    final anos = _custo.map((e) => e.anoCompetencia).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return anos;
  }

  double _totalConsolidadoAno(int ano) {
    return _importacoesCustoAno(ano)
        .fold(0.0, (s, e) => s + _totalAnoImportacao(e));
  }

  double? _variacaoPercentual(double atual, double anterior) {
    if (anterior == 0) return null;
    return ((atual - anterior) / anterior) * 100;
  }

  List<({String unidadeId, String nome, double total, double? variacao})>
      _rankingAno(int ano) {
    final idsRanking = _idsFiltroEfetivo;
    final porUnidade = <String, double>{};
    final porUnidadeAnterior = <String, double>{};
    for (final id in idsRanking) {
      porUnidade[id] = 0;
      porUnidadeAnterior[id] = 0;
    }
    for (final r in _custo.where((e) => e.anoCompetencia == ano)) {
      if (!idsRanking.contains(r.unidadeId)) continue;
      porUnidade[r.unidadeId] =
          (porUnidade[r.unidadeId] ?? 0) + _totalAnoImportacao(r);
    }
    for (final r in _custo.where((e) => e.anoCompetencia == ano - 1)) {
      if (!idsRanking.contains(r.unidadeId)) continue;
      porUnidadeAnterior[r.unidadeId] =
          (porUnidadeAnterior[r.unidadeId] ?? 0) + _totalAnoImportacao(r);
    }
    final out = porUnidade.entries.map((e) {
      final anterior = porUnidadeAnterior[e.key] ?? 0;
      return (
        unidadeId: e.key,
        nome: _nomeUnidadePorId[e.key] ?? 'Unidade',
        total: e.value,
        variacao: _compararAnoAnterior
            ? _variacaoPercentual(e.value, anterior)
            : null,
      );
    }).toList();
    out.sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  List<({int ano, double total})> get _serieTemporal {
    final anos = List<int>.from(_anosDisponiveis)..sort();
    return anos.map((a) => (ano: a, total: _totalConsolidadoAno(a))).toList();
  }

  void _limparFiltroUnidades() {
    setState(() => _filtroUnidadesIds.clear());
  }

  void _alternarUnidadeNoFiltro(String id) {
    setState(() {
      if (_filtroUnidadesIds.contains(id)) {
        _filtroUnidadesIds.remove(id);
      } else {
        _filtroUnidadesIds.add(id);
      }
    });
  }

  int _unidadesComLancamentoNoAno(int ano) {
    final ids = _idsFiltroEfetivo;
    final comValor = <String>{};
    for (final r in _custo.where((e) => e.anoCompetencia == ano)) {
      if (!ids.contains(r.unidadeId)) continue;
      if (_totalAnoImportacao(r) > 0) comValor.add(r.unidadeId);
    }
    return comValor.length;
  }

  Future<void> _abrirLancamentoApurasus() async {
    final id = _unidadeSelecionadaParaLancamento;
    if (id == null) return;
    final unidade = _unidades.firstWhere((u) => u.id == id);
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ImportarCustoScreen(
          unidade: unidade,
          onImportado: () {},
        ),
      ),
    );
    if (ok == true) {
      widget.onDadosAtualizados?.call();
      await _carregar();
    }
  }

  Future<void> _abrirLancamentoSgs() async {
    final id = _unidadeSelecionadaParaLancamento;
    if (id == null) return;
    final unidade = _unidades.firstWhere((u) => u.id == id);
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ImportarIndicasusScreen(
          unidade: unidade,
          onImportado: () {},
        ),
      ),
    );
    if (ok == true) {
      widget.onDadosAtualizados?.call();
      await _carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ano = _anoSelecionado;
    final corPrimaria = Theme.of(context).colorScheme.primary;
    if (_carregando) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_erro != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Erro no painel consolidado: $_erro'),
        ),
      );
    }
    if (_unidades.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Gestão hospitalar',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Nenhuma unidade hospitalar está vinculada à gestão hospitalar '
                '(Gabinete). Configure em "Área de Administradores" → '
                '"Unidades do Gabinete" ou equivalente.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    final totalApurasus = _custo.length;
    final totalSgs = _sgs.length;
    final unidadesComApurasus = _custo.map((e) => e.unidadeId).toSet().length;
    final unidadesComSgs = _sgs.map((e) => e.unidadeId).toSet().length;
    final anoRef = ano ?? (_anosDisponiveis.isNotEmpty ? _anosDisponiveis.first : 0);
    final totalConsolidado = anoRef > 0 ? _totalConsolidadoAno(anoRef) : 0.0;
    final totalAnoAnterior = anoRef > 0 ? _totalConsolidadoAno(anoRef - 1) : 0.0;
    final variacao = _variacaoPercentual(totalConsolidado, totalAnoAnterior);
    final ranking = anoRef > 0
        ? _rankingAno(anoRef)
        : <({String unidadeId, String nome, double total, double? variacao})>[];
    final serie = _serieTemporal;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, outerConstraints) {
            final maxW = outerConstraints.maxWidth;
            final cardResumoW = math.max(
              200.0,
              math.min(320.0, maxW < 360 ? maxW : (maxW - 12) / 2),
            );
            final campoDropW = math.max(200.0, math.min(420.0, maxW));
            final anoDropW = math.max(160.0, math.min(220.0, maxW));

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Painel consolidado Apurasus + SGS',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                    IconButton(
                      onPressed: _carregar,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Atualizar dados consolidados',
                    ),
                  ],
                ),
                Text(
                  'Apenas unidades sob gestão hospitalar (Gabinete).',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _cardResumo(
                      context,
                      width: cardResumoW,
                      titulo: 'Bloco Apurasus',
                      valor: '${_fmtNumero.format(totalApurasus)} importações',
                      detalhe: '$unidadesComApurasus unidades com dados',
                      icone: Icons.table_chart,
                      cor: Colors.indigo,
                    ),
                    _cardResumo(
                      context,
                      width: cardResumoW,
                      titulo: 'Bloco SGS',
                      valor: '${_fmtNumero.format(totalSgs)} importações',
                      detalhe: '$unidadesComSgs unidades com dados',
                      icone: Icons.analytics,
                      cor: Colors.teal,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: campoDropW,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          menuMaxHeight: 280,
                          initialValue: _unidadeSelecionadaParaLancamento,
                          decoration: const InputDecoration(
                            labelText: 'Lançar dados para unidade (gestão hospitalar)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: _unidades
                              .where((u) => u.id != null)
                              .map((u) => DropdownMenuItem(
                                    value: u.id,
                                    child: Text(
                                      u.nome,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(
                              () => _unidadeSelecionadaParaLancamento = v),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: _abrirLancamentoApurasus,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('Lançar Apurasus'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _abrirLancamentoSgs,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('Lançar SGS'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: anoDropW,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        menuMaxHeight: 280,
                        initialValue: _anoSelecionado,
                        decoration: const InputDecoration(
                          labelText: 'Ano consolidado',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: _anosDisponiveis
                            .map((a) =>
                                DropdownMenuItem(value: a, child: Text('$a')))
                            .toList(),
                        onChanged: (v) => setState(() => _anoSelecionado = v),
                      ),
                    ),
                    FilterChip(
                      selected: _compararAnoAnterior,
                      label: const Text('Comparar com ano anterior (%)'),
                      onSelected: (v) =>
                          setState(() => _compararAnoAnterior = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _barraFiltroUnidades(context),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth > 900;
                    final                     kpi = _kpiConsolidado(
                      context,
                      totalConsolidado: totalConsolidado,
                      variacao: variacao,
                      unidadesComDados: _unidadesComLancamentoNoAno(anoRef),
                      ano: anoRef,
                    );
                    final timeline =
                        _graficoLinhaTempo(context, serie, corPrimaria);
                    return wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: kpi),
                              const SizedBox(width: 12),
                              Expanded(child: timeline),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              kpi,
                              const SizedBox(height: 12),
                              timeline,
                            ],
                          );
                  },
                ),
                const SizedBox(height: 12),
                _graficoRanking(context, ranking, corPrimaria),
                if (anoRef > 0) ...[
                  const SizedBox(height: 12),
                  _secaoCategoriasSubcategorias(context, anoRef),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cardResumo(
    BuildContext context, {
    required double width,
    required String titulo,
    required String valor,
    required String detalhe,
    required IconData icone,
    required Color cor,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icone, color: cor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: Theme.of(context).textTheme.labelLarge),
                Text(valor,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text(detalhe, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiConsolidado(
    BuildContext context, {
    required double totalConsolidado,
    required double? variacao,
    required int unidadesComDados,
    required int ano,
  }) {
    final variacaoStr = variacao == null
        ? 'Sem base para comparar'
        : '${variacao >= 0 ? '+' : ''}${variacao.toStringAsFixed(1).replaceAll('.', ',')}% vs ${ano - 1}';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('KPI consolidado Apurasus ($ano)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _fmtMoeda.format(totalConsolidado),
              maxLines: 1,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold, height: 1.1),
            ),
          ),
          const SizedBox(height: 8),
          Text('$unidadesComDados unidades com lançamento no ano'),
          if (_compararAnoAnterior)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(variacaoStr),
            ),
        ],
      ),
    );
  }

  Widget _barraFiltroUnidades(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Visualização por unidade',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: _limparFiltroUnidades,
                icon: const Icon(Icons.select_all, size: 18),
                label: const Text('Selecionar todas'),
              ),
            ],
          ),
          Text(
            _filtroUnidadesIds.isEmpty
                ? 'Mostrando todas as unidades. Toque em uma ou mais para filtrar.'
                : '${_filtroUnidadesIds.length} unidade(s) selecionada(s).',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.outline,
                ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 154,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _unidades.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final u = _unidades[i];
                final id = u.id!;
                final selected = _filtroUnidadesIds.isEmpty ||
                    _filtroUnidadesIds.contains(id);
                final url = _repoUnidades.logoPublicUrl(u.logoUrl);
                return InkWell(
                  onTap: () => _alternarUnidadeNoFiltro(id),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 108,
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? Colors.blue : scheme.outlineVariant,
                        width: selected ? 2 : 1,
                      ),
                      color: selected
                          ? Colors.blue.withValues(alpha: 0.18)
                          : Colors.transparent,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Center(
                            child: Container(
                              width: double.infinity,
                              constraints: const BoxConstraints(maxHeight: 92),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.all(4),
                              child: url.isNotEmpty
                                  ? Image.network(
                                      url,
                                      fit: BoxFit.contain,
                                      alignment: Alignment.center,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.local_hospital,
                                        size: 48,
                                        color: scheme.primary,
                                      ),
                                    )
                                  : Icon(
                                      Icons.local_hospital,
                                      size: 48,
                                      color: scheme.primary,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Tooltip(
                          message: u.nome,
                          waitDuration: const Duration(milliseconds: 400),
                          child: Text(
                            _siglaExibicao(u),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.1,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _secaoCategoriasSubcategorias(BuildContext context, int ano) {
    final totais = _totaisCategoriasResumo(ano);
    final subs = _subcategoriasPorCategoria(ano);
    if (totais.isEmpty) {
      return const SizedBox.shrink();
    }
    final entries = totais.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Categorias de gasto (Apurasus) — expanda para subcategorias',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...entries.map((e) {
            final subMap = subs[e.key] ?? {};
            final subList = subMap.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                title: Text(
                  e.key,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(_fmtMoeda.format(e.value)),
                children: subList.isEmpty
                    ? [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Sem detalhamento de subitens nesta importação.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ),
                      ]
                    : subList
                        .map(
                          (s) => ListTile(
                            dense: true,
                            title: Text(s.key, style: const TextStyle(fontSize: 13)),
                            trailing: Text(
                              _fmtMoeda.format(s.value),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        )
                        .toList(),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _graficoRanking(
    BuildContext context,
    List<({String unidadeId, String nome, double total, double? variacao})> dados,
    Color cor,
  ) {
    if (dados.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Sem dados de ranking para o ano selecionado.'),
        ),
      );
    }
    final maxV = dados.map((e) => e.total).fold(0.0, math.max);
    final altura = math.min(520.0, 36.0 * dados.length + 24);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ranking de unidades por gasto (maior → menor)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          SizedBox(
            height: altura,
            child: ListView.builder(
              itemCount: dados.length,
              itemBuilder: (context, i) {
                final d = dados[i];
                final frac = maxV > 0 ? (d.total / maxV).clamp(0.0, 1.0) : 0.0;
                final varTxt = (d.variacao == null || !_compararAnoAnterior)
                    ? null
                    : '${d.variacao! >= 0 ? '+' : ''}${d.variacao!.toStringAsFixed(1).replaceAll('.', ',')}% vs ano anterior';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 72,
                        child: Tooltip(
                          message: d.nome,
                          waitDuration: const Duration(milliseconds: 400),
                          child: Text(
                            _siglaPorUnidadeId(d.unidadeId),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, c) {
                            return Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.centerLeft,
                              children: [
                                Container(
                                  height: 26,
                                  width: c.maxWidth,
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                                if (d.total > 0)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: frac,
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: cor.withValues(alpha: 0.88),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 132,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                _fmtMoeda.format(d.total),
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (varTxt != null)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  varTxt,
                                  textAlign: TextAlign.right,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outline,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _graficoLinhaTempo(
    BuildContext context,
    List<({int ano, double total})> serie,
    Color cor,
  ) {
    if (serie.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Sem linha do tempo disponível.'),
        ),
      );
    }
    final maxY = serie.map((e) => e.total).reduce((a, b) => a > b ? a : b) * 1.15;
    final n = serie.length;
    final maxX = n > 1 ? (n - 1).toDouble() : 1.0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _filtroUnidadesIds.isEmpty
                ? 'Linha do tempo (todas as unidades)'
                : 'Linha do tempo (unidades filtradas)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 248,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: maxX,
                minY: 0,
                maxY: maxY <= 0 ? 1 : maxY,
                lineBarsData: [
                  LineChartBarData(
                    spots: List.generate(
                      serie.length,
                      (i) => FlSpot(i.toDouble(), serie[i].total),
                    ),
                    isCurved: true,
                    color: cor,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                  ),
                ],
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 56,
                      getTitlesWidget: (v, _) => Text(
                        _fmtMoedaCompacta(v),
                        style: const TextStyle(fontSize: 9),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 1,
                      getTitlesWidget: (v, _) {
                        final i = v.round();
                        if (i < 0 || i >= serie.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${serie[i].ano}',
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: 1,
                      getTitlesWidget: (v, _) {
                        final i = v.round();
                        if (i < 0 || i >= serie.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            _fmtMoedaCompacta(serie[i].total),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: cor,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: true),
                borderData: FlBorderData(show: false),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
