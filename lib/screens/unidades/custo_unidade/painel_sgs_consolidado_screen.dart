import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../../modules/indicasus/indicasus_relatorio_calculos.dart';
import '../../../modules/indicasus/models/indicasus_importacao_model.dart';
import '../../../modules/indicasus/repositories/indicasus_importacao_repository.dart';
import '../../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../../modules/unidades_lotacao/repositories/gabinete_gestao_hospitalar_repository.dart';
import '../../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../../../services/relatorio_consolidado_pdf_service.dart';
import '../../../widgets/constrained_content.dart';
import 'painel_sgs_screen.dart';

/// Painel Tático - SGS: indicadores consolidados (gestão hospitalar), filtro todas/uma unidade e PDF.
class PainelSgsConsolidadoScreen extends StatefulWidget {
  const PainelSgsConsolidadoScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<PainelSgsConsolidadoScreen> createState() =>
      _PainelSgsConsolidadoScreenState();
}

class _PainelSgsConsolidadoScreenState
    extends State<PainelSgsConsolidadoScreen> {
  final _repoSgs = IndicasusImportacaoRepository();
  final _repoUnidades = UnidadeHospitalarRepository();
  final _repoGestao = GabineteGestaoHospitalarRepository();

  bool _carregando = true;
  String? _erro;
  List<UnidadeHospitalarModel> _unidades = [];
  List<IndicasusImportacaoModel> _sgs = [];

  String? _filtroUnidadeId;
  int? _anoRef;

  static final _fmtMoeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);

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
        _repoGestao.getUnidadeIds(),
        _repoSgs.getAll(),
      ]);
      final todas = results[0] as List<UnidadeHospitalarModel>;
      final idsGestao = (results[1] as List<String>).toSet();
      final sgs = results[2] as List<IndicasusImportacaoModel>;
      final unidades = todas
          .where((u) => u.id != null && idsGestao.contains(u.id!))
          .toList()
        ..sort((a, b) => a.nome.compareTo(b.nome));
      final sgsF = sgs.where((e) => idsGestao.contains(e.unidadeId)).toList();
      final anos = sgsF.map((e) => e.anoReferencia).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
      if (!mounted) return;
      setState(() {
        _unidades = unidades;
        _sgs = sgsF;
        _anoRef = anos.isNotEmpty ? anos.first : null;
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

  Set<String> get _idsEscopo {
    if (_filtroUnidadeId != null) return {_filtroUnidadeId!};
    return _unidades.map((u) => u.id!).toSet();
  }

  List<UnidadeHospitalarModel> get _unidadesRelatorio {
    final ids = _idsEscopo;
    return _unidades.where((u) => u.id != null && ids.contains(u.id!)).toList();
  }

  List<int> get _anosDisponiveis {
    final a = _sgs.map((e) => e.anoReferencia).toSet().toList()
      ..sort((x, y) => y.compareTo(x));
    return a;
  }

  String _sigla(UnidadeHospitalarModel u) {
    final s = u.sigla?.trim();
    if (s != null && s.isNotEmpty) return s.toUpperCase();
    if (u.nome.length <= 10) return u.nome.toUpperCase();
    return '${u.nome.substring(0, 8).trim()}…';
  }

  UnidadeHospitalarModel? _unidadePorId(String id) {
    for (final u in _unidades) {
      if (u.id == id) return u;
    }
    return null;
  }

  /// Uma importação representativa por unidade no ano (mais recente).
  List<({UnidadeHospitalarModel u, IndicasusImportacaoModel imp})>
      _linhasPorUnidadeNoAno() {
    final ano = _anoRef;
    if (ano == null) return [];
    final ids = _idsEscopo;
    final out = <({UnidadeHospitalarModel u, IndicasusImportacaoModel imp})>[];
    for (final id in ids) {
      final u = _unidadePorId(id);
      if (u == null) continue;
      final imps = _sgs
          .where((e) => e.unidadeId == id && e.anoReferencia == ano)
          .toList();
      final imp = IndicasusRelatorioCalculos.maisRecente(imps);
      if (imp != null) out.add((u: u, imp: imp));
    }
    out.sort((a, b) => a.u.nome.compareTo(b.u.nome));
    return out;
  }

  List<double>? _mensaisAgregados(
    List<({UnidadeHospitalarModel u, IndicasusImportacaoModel imp})> linhas,
  ) {
    if (linhas.isEmpty) return null;
    final first =
        IndicasusRelatorioCalculos.colunasMesesComFallback(linhas.first.imp);
    final n = first.colunas.length;
    if (n == 0) return null;
    for (final l in linhas.skip(1)) {
      final r = IndicasusRelatorioCalculos.colunasMesesComFallback(l.imp);
      if (r.colunas.length != n) return null;
    }
    final acc = List<double>.filled(n, 0);
    for (final l in linhas) {
      final r = IndicasusRelatorioCalculos.colunasMesesComFallback(l.imp);
      final t = IndicasusRelatorioCalculos.totaisPorColunas(l.imp, r.colunas);
      for (var i = 0; i < n; i++) {
        acc[i] += t[i];
      }
    }
    return acc;
  }

  Future<void> _exportarPdf() async {
    final ano = _anoRef;
    if (ano == null) return;
    final linhas = _linhasPorUnidadeNoAno();
    final unidadesPdf = _unidadesRelatorio
        .map((u) => UnidadeEscopoPdf(nome: u.nome, sigla: _sigla(u)))
        .toList();
    final linhasPdf = <LinhaSgsUnidadePdf>[];
    for (final l in linhas) {
      linhasPdf.add(
        LinhaSgsUnidadePdf(
          nomeUnidade: l.u.nome,
          sigla: _sigla(l.u),
          anoReferencia: l.imp.anoReferencia,
          registros: l.imp.linhas.length,
          somaTotal: IndicasusRelatorioCalculos.somaGeralImportacao(l.imp),
        ),
      );
    }
    final agg = _mensaisAgregados(linhas);
    final labels = linhas.isNotEmpty
        ? IndicasusRelatorioCalculos.colunasMesesComFallback(linhas.first.imp)
            .labels
        : <String>[];

    final dados = DadosSgsConsolidadoPdf(
      unidades: unidadesPdf,
      linhas: linhasPdf,
      mensaisAgregados: agg,
      labelsMeses: agg != null && agg.length == labels.length ? labels : null,
      observacao: linhas.length < _idsEscopo.length
          ? 'Algumas unidades do escopo não possuem importação de indicadores para o ano $ano.'
          : null,
    );

    try {
      final bytes =
          await RelatorioConsolidadoPdfService.gerarSgsConsolidado(dados);
      if (!mounted) return;
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'painel-sgs-consolidado-$ano.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao gerar PDF: $e')),
      );
    }
  }

  void _abrirPainelUnidade(UnidadeHospitalarModel u) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PainelSgsScreen(unidade: u),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Painel Tático - SGS (indicadores)'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        actions: [
          IconButton(
            tooltip: 'Exportar PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _exportarPdf,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregar,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(child: SelectableText(_erro!))
              : _unidades.isEmpty
                  ? const Center(
                      child: Text('Nenhuma unidade na gestão hospitalar.'))
                  : _buildConteudo(context),
    );
  }

  Widget _buildConteudo(BuildContext context) {
    final linhas = _linhasPorUnidadeNoAno();
    final ano = _anoRef ?? 0;
    final totalReg = linhas.fold<int>(0, (s, e) => s + e.imp.linhas.length);
    final somaTodas = linhas.fold<double>(
      0,
      (s, e) => s + IndicasusRelatorioCalculos.somaGeralImportacao(e.imp),
    );
    final agg = _mensaisAgregados(linhas);
    final labels = linhas.isNotEmpty
        ? IndicasusRelatorioCalculos.colunasMesesComFallback(linhas.first.imp)
            .labels
        : <String>[];
    final linhaTtcOk = linhas.isNotEmpty &&
        IndicasusRelatorioCalculos.linhaResumoCusteioPreferida(linhas.first.imp) !=
            null;

    return ConstrainedContent(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Consolidado de todas as unidades em gestão hospitalar (soma dos indicadores importados). '
              'O PDF lista o escopo e os totais; em cada unidade, use «Painel completo» para o detalhe.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 300,
                  child: DropdownButtonFormField<String?>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Unidades no relatório',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    initialValue: _filtroUnidadeId,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Todas as unidades (gestão)'),
                      ),
                      ..._unidades.map(
                        (u) => DropdownMenuItem<String?>(
                          value: u.id,
                          child: Text(
                            '${_sigla(u)} — ${u.nome}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _filtroUnidadeId = v),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Ano competência',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    initialValue: _anoRef,
                    items: _anosDisponiveis
                        .map((a) =>
                            DropdownMenuItem(value: a, child: Text('$a')))
                        .toList(),
                    onChanged: (v) => setState(() => _anoRef = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (linhas.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Não há importações de indicadores para o ano $ano nas unidades selecionadas.',
                  ),
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _kpi(context, 'Unidades com dados',
                        '${linhas.length}', Icons.business),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _kpi(context, 'Registros (soma)', '$totalReg',
                        Icons.table_rows),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _kpi(context, 'Soma total consolidada',
                        _fmtMoeda.format(somaTodas), Icons.summarize),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (agg != null &&
                  agg.isNotEmpty &&
                  labels.length == agg.length) ...[
                Text(
                  linhaTtcOk
                      ? 'Totais por período — linha «TOTAL MENSAL DE CUSTEIO (TTC)» — Ano competência $ano (soma no escopo)'
                      : 'Totais por período (soma no escopo) — Ano competência $ano',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 260,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY: (agg.reduce((a, b) => a > b ? a : b) * 1.1)
                              .clamp(1.0, double.infinity),
                          titlesData: FlTitlesData(
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 28,
                                getTitlesWidget: (v, _) {
                                  final i = v.toInt();
                                  if (i >= 0 && i < labels.length) {
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        labels[i],
                                        style: const TextStyle(fontSize: 9),
                                      ),
                                    );
                                  }
                                  return const SizedBox.shrink();
                                },
                              ),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 68,
                                getTitlesWidget: (v, _) => Text(
                                  _fmtMoeda.format(v),
                                  style: const TextStyle(fontSize: 8),
                                ),
                              ),
                            ),
                            topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                          ),
                          gridData: const FlGridData(
                              show: true, drawVerticalLine: false),
                          borderData: FlBorderData(show: false),
                          barGroups: List.generate(agg.length, (i) {
                            return BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: agg[i],
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 14,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4)),
                                ),
                              ],
                            );
                          }),
                          barTouchData: BarTouchData(
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipItem: (g, gi, rod, ri) =>
                                  BarTooltipItem(
                                _fmtMoeda.format(rod.toY),
                                TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onPrimary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _linhaDoTempoConsolidado(
                  context,
                  agg,
                  labels,
                  ano,
                  linhaTtcIdentificada: linhaTtcOk,
                ),
                const SizedBox(height: 16),
                _chipsMesesConsolidado(context, agg, labels),
                const SizedBox(height: 16),
                _pizzaCategoriasConsolidado(
                  context,
                  linhas.map((e) => e.imp).toList(),
                ),
                const SizedBox(height: 8),
                Text(
                  'Se o número de colunas de mês difere entre unidades, os gráficos agregados ficam ocultos; o PDF traz a tabela por unidade.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
              ],
              Text(
                'Detalhe por unidade',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Sigla')),
                      DataColumn(label: Text('Unidade')),
                      DataColumn(label: Text('Registros')),
                      DataColumn(label: Text('Soma total')),
                      DataColumn(label: Text('Ações')),
                    ],
                    rows: [
                      for (final l in linhas)
                        DataRow(
                          cells: [
                            DataCell(Text(_sigla(l.u))),
                            DataCell(
                              SizedBox(
                                width: 220,
                                child: Text(
                                  l.u.nome,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(Text('${l.imp.linhas.length}')),
                            DataCell(Text(_fmtMoeda.format(
                                IndicasusRelatorioCalculos.somaGeralImportacao(
                                    l.imp)))),
                            DataCell(
                              TextButton(
                                onPressed: () => _abrirPainelUnidade(l.u),
                                child: const Text('Painel completo'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static const _coresGraficoPizza = [
    Color(0xFF1B4965),
    Color(0xFF2E6B8A),
    Color(0xFF5FA8D3),
    Color(0xFF78B6D4),
    Color(0xFF4A90A4),
    Color(0xFF6B9B9B),
  ];

  Widget _linhaDoTempoConsolidado(
    BuildContext context,
    List<double> totais,
    List<String> labels,
    int ano, {
    required bool linhaTtcIdentificada,
  }) {
    if (totais.isEmpty) return const SizedBox.shrink();
    final maxY = totais.reduce((a, b) => a > b ? a : b) * 1.15;
    final spots = totais
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value))
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              linhaTtcIdentificada
                  ? 'Linha do tempo — mesmos totais da linha TTC ($ano) — consolidado'
                  : 'Linha do tempo — totais por período ($ano) — consolidado',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 240,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (totais.length - 1).toDouble(),
                  minY: 0,
                  maxY: maxY.clamp(1.0, double.infinity),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: Theme.of(context).colorScheme.primary,
                      barWidth: 2.5,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(show: false),
                    ),
                  ],
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i >= 0 && i < labels.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                labels[i],
                                style: const TextStyle(fontSize: 9),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 68,
                        getTitlesWidget: (v, _) => Text(
                          _fmtMoeda.format(v),
                          style: const TextStyle(fontSize: 8),
                        ),
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData:
                      const FlGridData(show: true, drawVerticalLine: false),
                  borderData: FlBorderData(show: true),
                  lineTouchData: LineTouchData(
                    enabled: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (List<LineBarSpot> touchedSpots) {
                        return touchedSpots.map((spot) {
                          final i = spot.x.toInt();
                          final label = i >= 0 && i < labels.length
                              ? labels[i]
                              : '';
                          return LineTooltipItem(
                            '$label\n${_fmtMoeda.format(spot.y)}',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          );
                        }).toList();
                      },
                      tooltipRoundedRadius: 8,
                      tooltipPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                  ),
                ),
                duration: const Duration(milliseconds: 250),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipsMesesConsolidado(
    BuildContext context,
    List<double> totais,
    List<String> labels,
  ) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: totais.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final label = i < labels.length ? labels[i] : '${i + 1}';
          return Chip(
            avatar: CircleAvatar(
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .primary
                  .withValues(alpha: 0.3),
              child: Text(
                label.length >= 2
                    ? label.substring(0, 2).toUpperCase()
                    : label.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            label: Text(
              '$label: ${_fmtMoeda.format(totais[i])}',
              style: const TextStyle(fontSize: 11),
            ),
            padding: EdgeInsets.zero,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          );
        },
      ),
    );
  }

  Widget _pizzaCategoriasConsolidado(
    BuildContext context,
    List<IndicasusImportacaoModel> importacoes,
  ) {
    final lista = IndicasusRelatorioCalculos
        .distribuicaoPorCategoriasConsolidadoListaCompleta(importacoes);
    if (lista.isEmpty) return const SizedBox.shrink();
    final total = lista.fold<double>(0, (a, e) => a + e.valor);
    if (total <= 0) return const SizedBox.shrink();
    final top = lista.take(8).toList();
    final secao = top.asMap().entries.map((e) {
      return PieChartSectionData(
        value: e.value.valor,
        title: '${(e.value.valor / total * 100).toStringAsFixed(0)}%',
        color: _coresGraficoPizza[e.key % _coresGraficoPizza.length],
        radius: 52,
        titleStyle: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      );
    }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Distribuição por categoria (top 8) — consolidado',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 200,
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: secao,
                      sectionsSpace: 2,
                      centerSpaceRadius: 28,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SizedBox(
                    height: 200,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: top.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: _coresGraficoPizza[
                                    i % _coresGraficoPizza.length],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    top[i].nome,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 2,
                                  ),
                                  Text(
                                    _fmtMoeda.format(top[i].valor),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .outline,
                                          fontSize: 11,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpi(BuildContext context, String label, String valor, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    valor,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
