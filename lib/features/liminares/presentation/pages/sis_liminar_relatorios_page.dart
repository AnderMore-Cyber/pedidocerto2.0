import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

class SisLiminarRelatoriosPage extends StatefulWidget {
  const SisLiminarRelatoriosPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarRelatoriosPage> createState() =>
      _SisLiminarRelatoriosPageState();
}

class _SisLiminarRelatoriosPageState extends State<SisLiminarRelatoriosPage> {
  int _aba = 0;

  @override
  Widget build(BuildContext context) {
    final m = widget.repo.getDashboardMetrics();
    final total = widget.repo.all.length;
    final cumpridas = m.porStatus[StatusLiminar.cumprida] ?? 0;
    final atraso = m.emAtraso;
    final taxa = total == 0 ? 0.0 : cumpridas / total * 100;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 140,
                child: TextFormField(
                  decoration: const InputDecoration(
                      labelText: 'De',
                      border: OutlineInputBorder(),
                      isDense: true),
                  readOnly: true,
                  controller: TextEditingController(text: '01/01/2025'),
                ),
              ),
              SizedBox(
                width: 140,
                child: TextFormField(
                  decoration: const InputDecoration(
                      labelText: 'Até',
                      border: OutlineInputBorder(),
                      isDense: true),
                  readOnly: true,
                  controller: TextEditingController(
                      text: DateFormat('dd/MM/yyyy').format(DateTime.now())),
                ),
              ),
              DropdownButton<String>(
                value: 'todos',
                items: const [
                  DropdownMenuItem(
                      value: 'todos', child: Text('Todos os assessores')),
                ],
                onChanged: (_) => setState(() {}),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: SisLiminarTheme.sidebarBg),
                onPressed: () {},
                icon: const Icon(Icons.download),
                label: const Text('Exportar Excel'),
              ),
              OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('PDF')),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final n = c.maxWidth > 900 ? 4 : 2;
              return GridView.count(
                crossAxisCount: n,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.6,
                children: [
                  _kpi('Total recebidas', '$total', 'Período selecionado',
                      Icons.show_chart, SisLiminarTheme.primaryBlue),
                  _kpi(
                      'Cumpridas',
                      '$cumpridas',
                      'Taxa: ${taxa.toStringAsFixed(1)}%',
                      Icons.trending_up,
                      SisLiminarTheme.success),
                  _kpi('Em atraso', '$atraso', 'Sem cumprimento',
                      Icons.trending_down, SisLiminarTheme.danger),
                  _kpi(
                    'Valor em risco',
                    NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ')
                        .format(m.valorEmRisco),
                    'Processos atrasados',
                    Icons.attach_money,
                    Colors.grey.shade700,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _tabBtn(0, 'Cumprimento'),
              _tabBtn(1, 'Prazos'),
              _tabBtn(2, 'Bloqueios'),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: _aba == 0
                ? _graficoCumprimento(m)
                : _aba == 1
                    ? const Center(
                        child: Text(
                            'Relatório de prazos — use os filtros e exporte.'))
                    : const Center(
                        child: Text('Relatório de bloqueios — em evolução.')),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(int i, String t) {
    final sel = _aba == i;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(t),
        selected: sel,
        onSelected: (_) => setState(() => _aba = i),
        selectedColor: SisLiminarTheme.primaryBlue.withValues(alpha: 0.2),
      ),
    );
  }

  Widget _kpi(String t, String v, String sub, IconData ic, Color col) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ic, color: col),
            const Spacer(),
            Text(v,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(sub,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }

  Widget _graficoCumprimento(DashboardMetrics m) {
    return Material(
      key: const ValueKey('cumpr'),
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Evolução mensal (recebidas vs cumpridas vs atrasadas)',
                style: TextStyle(fontWeight: FontWeight.w800)),
            SizedBox(
              height: 220,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: true),
                  titlesData: const FlTitlesData(
                    bottomTitles: AxisTitles(
                        sideTitles:
                            SideTitles(showTitles: true, reservedSize: 22)),
                    leftTitles: AxisTitles(
                        sideTitles:
                            SideTitles(showTitles: true, reservedSize: 28)),
                    topTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: true),
                  lineBarsData: [
                    LineChartBarData(
                      spots: List.generate(
                          6, (i) => FlSpot(i.toDouble(), 10 + i * 2.0)),
                      color: SisLiminarTheme.primaryBlue,
                    ),
                    LineChartBarData(
                      spots: List.generate(
                          6, (i) => FlSpot(i.toDouble(), 5 + i * 1.5)),
                      color: SisLiminarTheme.success,
                    ),
                    LineChartBarData(
                      spots: List.generate(
                          6, (i) => FlSpot(i.toDouble(), 2 + i * 0.8)),
                      color: SisLiminarTheme.danger,
                    ),
                  ],
                ),
              ),
            ),
            const Text(
                'Legenda: azul = recebidas · verde = cumpridas · vermelho = atrasadas',
                style: TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
