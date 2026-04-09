import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import 'ses_projetos_theme.dart';

/// Relatórios com abas (portfólio, financeiro, desempenho, riscos) e gráficos animados.
class SesRelatoriosPage extends StatefulWidget {
  const SesRelatoriosPage({super.key});

  @override
  State<SesRelatoriosPage> createState() => _SesRelatoriosPageState();
}

class _SesRelatoriosPageState extends State<SesRelatoriosPage> {
  final _repo = GestaoProjetosRepository();
  List<ProjectModel> _projetos = [];
  bool _loading = true;
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _repo.listarProjetos();
      if (mounted) setState(() => _projetos = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Relatórios',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Exportação e análise do portfólio SES-MT',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('Exportar Excel'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: SesProjetosTheme.sidebarBg),
                onPressed: () {},
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Exportar PDF'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final row = c.maxWidth > 700;
              final chips = [
                _abaCard(0, Icons.dashboard, 'Portfólio geral', 'Visão consolidada'),
                _abaCard(1, Icons.attach_money, 'Financeiro', 'Execução orçamentária'),
                _abaCard(2, Icons.show_chart, 'Desempenho', 'KPIs e indicadores'),
                _abaCard(3, Icons.warning_amber, 'Riscos', 'Mapa consolidado'),
              ];
              if (row) {
                return Row(
                  children: [
                    for (var i = 0; i < 4; i++) Expanded(child: chips[i]),
                  ],
                );
              }
              return Column(children: [for (final w in chips) Padding(padding: const EdgeInsets.only(bottom: 8), child: w)]);
            },
          ),
          const SizedBox(height: 16),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.filter_list),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: '2025',
                    items: const [
                      DropdownMenuItem(value: '2025', child: Text('2025')),
                      DropdownMenuItem(value: '2024', child: Text('2024')),
                    ],
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(child: Text('Projeto: todos')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.easeOutCubic,
            child: KeyedSubtree(
              key: ValueKey<int>(_aba),
              child: _conteudoAba(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _abaCard(int i, IconData icon, String t, String sub) {
    final sel = _aba == i;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: sel ? SesProjetosTheme.sidebarBg.withValues(alpha: 0.08) : Colors.white,
        elevation: sel ? 2 : 1,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _aba = i),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: sel ? SesProjetosTheme.sidebarBg : Colors.grey.shade300, width: sel ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(icon, color: SesProjetosTheme.sidebarBg),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(sub, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _conteudoAba() {
    switch (_aba) {
      case 0:
        return _graficoLinhaStatus();
      case 1:
        return _graficoFinanceiro();
      case 2:
        return _graficoDesempenho();
      case 3:
      default:
        return _listaRiscos();
    }
  }

  Widget _graficoLinhaStatus() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.white,
          elevation: 1,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Progresso mensal do portfólio (%)', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 220,
                  child: LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 100,
                      gridData: FlGridData(show: true),
                      titlesData: FlTitlesData(
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, m) => Text('M${v.toInt()}', style: const TextStyle(fontSize: 10)),
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (v, m) => Text('${v.toInt()}', style: const TextStyle(fontSize: 10)),
                          ),
                        ),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      borderData: FlBorderData(show: true),
                      lineBarsData: [
                        LineChartBarData(
                          spots: List.generate(6, (i) => FlSpot(i.toDouble(), 15.0 + i * 12)),
                          isCurved: true,
                          color: SesProjetosTheme.sidebarBg,
                          barWidth: 3,
                          belowBarData: BarAreaData(
                            show: true,
                            color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.15),
                          ),
                        ),
                      ],
                    ),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _tabelaProjetos(),
      ],
    );
  }

  Widget _graficoFinanceiro() {
    final names = _projetos.take(6).map((e) => e.nome).toList();
    if (names.isEmpty) {
      return const Center(child: Text('Sem projetos para exibir.'));
    }
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Execução orçamentária por projeto (R\$ mil)', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            SizedBox(
              height: 280,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: 8000,
                  gridData: FlGridData(show: true),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, m) {
                          final i = v.toInt();
                          if (i < 0 || i >= names.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              names[i].length > 12 ? '${names[i].substring(0, 10)}…' : names[i],
                              style: const TextStyle(fontSize: 9),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        getTitlesWidget: (v, m) => Text('${v.toInt()}', style: const TextStyle(fontSize: 10)),
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: true),
                  barGroups: List.generate(
                    names.length,
                    (i) => BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: 3000 + i * 400.0,
                          width: 12,
                          color: Colors.grey.shade400,
                        ),
                        BarChartRodData(
                          toY: 2000 + i * 350.0,
                          width: 12,
                          color: SesProjetosTheme.sidebarBg,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _legendaCor(Colors.grey.shade400, 'Orçamento total'),
                const SizedBox(width: 16),
                _legendaCor(SesProjetosTheme.sidebarBg, 'Gasto'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendaCor(Color c, String t) {
    return Row(
      children: [
        Container(width: 14, height: 14, color: c),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _graficoDesempenho() {
    final noPrazo = _projetos.where((p) => p.status == StatusProjetoPublico.emExecucao).length;
    final total = _projetos.length.clamp(1, 100);
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Indicadores de desempenho', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _kpiRow('Projetos no prazo', '$noPrazo/$total', noPrazo / total),
            _kpiRow('Taxa de conclusão (ex.)', '47%', 0.47),
            _kpiRow('Riscos mitigados (ex.)', '2/6', 0.33),
          ],
        ),
      ),
    );
  }

  Widget _kpiRow(String label, String valor, double pct) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(valor, style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct.clamp(0, 1)),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 10,
                  backgroundColor: Colors.grey.shade300,
                  color: SesProjetosTheme.sidebarBg,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _listaRiscos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in _projetos)
          if (p.riscosIniciais.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Material(
                color: Colors.white,
                elevation: 1,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.nome, style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      ...p.riscosIniciais.map(
                        (r) => ListTile(
                          dense: true,
                          title: Text(r.descricao),
                          subtitle: Text('Prob × impacto = ${r.score} · ${r.tipo ?? ''}'),
                          trailing: Text(
                            (r.status ?? 'aberto') == 'mitigado' ? 'Mitigado' : 'Aberto',
                            style: TextStyle(
                              color: (r.status ?? '') == 'mitigado' ? SesProjetosTheme.success : SesProjetosTheme.danger,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _tabelaProjetos() {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Projeto')),
            DataColumn(label: Text('Tipo')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Progresso')),
          ],
          rows: [
            for (final p in _projetos.take(8))
              DataRow(
                cells: [
                  DataCell(Text(p.nome, overflow: TextOverflow.ellipsis)),
                  DataCell(Text(p.tipoProjeto ?? '—')),
                  DataCell(Text(StatusProjetoPublico.labelPt(p.status))),
                  const DataCell(Text('—')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
