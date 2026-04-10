import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_rules.dart';
import '../sis_liminar_theme.dart';

class SisLiminarDashboardPage extends StatelessWidget {
  const SisLiminarDashboardPage({
    super.key,
    required this.repo,
    required this.onAbrirLiminar,
  });

  final LiminaresRepository repo;
  final void Function(String liminarId) onAbrirLiminar;

  @override
  Widget build(BuildContext context) {
    final m = repo.getDashboardMetrics();
    final criticas = repo.getCriticas(limit: 10);
    final prox7 = repo.getProximos7Dias();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _KpiGrid(metrics: m),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth > 1100;
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _chartStatus(m)),
                    const SizedBox(width: 12),
                    Expanded(child: _chartComarca(m)),
                    const SizedBox(width: 12),
                    Expanded(child: _chartLinha(repo)),
                  ],
                );
              }
              return Column(
                children: [
                  _chartStatus(m),
                  const SizedBox(height: 12),
                  _chartComarca(m),
                  const SizedBox(height: 12),
                  _chartLinha(repo),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth > 900) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                        flex: 2, child: _tabelaCriticas(context, criticas)),
                    const SizedBox(width: 16),
                    Expanded(child: _proximos7(context, prox7)),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _tabelaCriticas(context, criticas),
                  const SizedBox(height: 16),
                  _proximos7(context, prox7),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _chartStatus(DashboardMetrics m) {
    final entries = m.porStatus.entries.where((e) => e.value > 0).toList();
    final colors = [
      SisLiminarTheme.primaryBlue,
      SisLiminarTheme.warning,
      SisLiminarTheme.success,
      SisLiminarTheme.danger,
      SisLiminarTheme.purple,
    ];
    return _chartCard(
      title: 'Status das liminares',
      height: 240,
      child: entries.isEmpty
          ? const Center(child: Text('Sem dados'))
          : PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 44,
                sections: List.generate(entries.length, (i) {
                  final e = entries[i];
                  return PieChartSectionData(
                    color: colors[i % colors.length],
                    value: e.value.toDouble(),
                    title: '${e.value}',
                    radius: 52,
                    titleStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
                  );
                }),
              ),
            ),
    );
  }

  Widget _chartComarca(DashboardMetrics m) {
    final top = m.porComarca.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final take = top.take(5).toList();
    return _chartCard(
      title: 'Liminares por comarca (top 5)',
      height: 240,
      child: take.isEmpty
          ? const Center(child: Text('Sem dados'))
          : BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: (take.isEmpty ? 1 : take.first.value).toDouble() + 2,
                gridData: const FlGridData(show: true),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= take.length) {
                          return const SizedBox.shrink();
                        }
                        final name = take[i].key;
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            name.length > 8 ? '${name.substring(0, 7)}…' : name,
                            style: const TextStyle(fontSize: 9),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 24),
                  ),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: true),
                barGroups: List.generate(
                  take.length,
                  (i) => BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: take[i].value.toDouble(),
                        width: 18,
                        color: SisLiminarTheme.primaryBlue,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _chartLinha(LiminaresRepository repo) {
    final m = repo.getDashboardMetrics();
    final keys = m.entradasPorDia.keys.toList()..sort();
    final spotsE = <FlSpot>[];
    final spotsC = <FlSpot>[];
    for (var i = 0; i < keys.length; i++) {
      final k = keys[i];
      spotsE.add(FlSpot(i.toDouble(), (m.entradasPorDia[k] ?? 0).toDouble()));
      spotsC
          .add(FlSpot(i.toDouble(), (m.cumprimentosPorDia[k] ?? 0).toDouble()));
    }
    return _chartCard(
      title: 'Entradas vs. cumprimentos (30 dias)',
      height: 240,
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: true),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 5,
                getTitlesWidget: (v, _) =>
                    Text('${v.toInt()}', style: const TextStyle(fontSize: 9)),
              ),
            ),
            leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: true),
          lineBarsData: [
            LineChartBarData(
              spots: spotsE,
              isCurved: true,
              color: SisLiminarTheme.primaryBlue,
              barWidth: 2,
            ),
            LineChartBarData(
              spots: spotsC,
              isCurved: true,
              color: SisLiminarTheme.success,
              barWidth: 2,
            ),
          ],
        ),
        duration: const Duration(milliseconds: 800),
      ),
    );
  }

  Widget _chartCard(
      {required String title, required double height, required Widget child}) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            SizedBox(height: height, child: child),
          ],
        ),
      ),
    );
  }

  Widget _tabelaCriticas(BuildContext context, List<Liminar> criticas) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Liminares críticas',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const Spacer(),
                TextButton(onPressed: () {}, child: const Text('Ver todas →')),
              ],
            ),
            const Divider(),
            LayoutBuilder(
              builder: (context, c) {
                if (c.maxWidth < 600) {
                  return Column(
                    children: criticas
                        .map(
                          (l) => Card(
                            child: ListTile(
                              title: Text(l.processoSigadoc),
                              subtitle:
                                  Text('${l.nomePaciente} · ${l.comarca}'),
                              trailing: FilledButton(
                                onPressed: () => onAbrirLiminar(l.id),
                                child: const Text('Registrar'),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Processo / paciente')),
                      DataColumn(label: Text('Comarca')),
                      DataColumn(label: Text('Prazo')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Assessor')),
                      DataColumn(label: Text('Ação')),
                    ],
                    rows: [
                      for (final l in criticas)
                        DataRow(
                          cells: [
                            DataCell(
                              InkWell(
                                onTap: () => onAbrirLiminar(l.id),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(l.processoSigadoc,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    Text(l.nomePaciente,
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700)),
                                  ],
                                ),
                              ),
                            ),
                            DataCell(Text(l.comarca)),
                            DataCell(Text(_contador(l))),
                            DataCell(_badgeStatus(l.status)),
                            DataCell(Text(l.assessorJuridicoNome)),
                            DataCell(
                              FilledButton(
                                onPressed: () => onAbrirLiminar(l.id),
                                style: FilledButton.styleFrom(
                                    backgroundColor:
                                        SisLiminarTheme.primaryBlue),
                                child: const Text('Registrar'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _contador(Liminar l) {
    final d = duracaoAtePrazo(l.prazoFinal, DateTime.now());
    if (d == null) return '—';
    if (d.isNegative) {
      final days = d.inDays.abs();
      return '-${days}d';
    }
    return '${d.inDays}d ${d.inHours.remainder(24)}h';
  }

  Widget _badgeStatus(StatusLiminar s) {
    Color c;
    switch (s) {
      case StatusLiminar.cumprida:
        c = SisLiminarTheme.success;
        break;
      case StatusLiminar.atrasada:
        c = SisLiminarTheme.danger;
        break;
      case StatusLiminar.emCumprimento:
        c = SisLiminarTheme.warning;
        break;
      default:
        c = SisLiminarTheme.primaryBlue;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: c),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(s.labelPt,
          style:
              TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  Widget _proximos7(BuildContext context, List<Liminar> list) {
    final df = DateFormat('dd/MM', 'pt_BR');
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Próximos 7 dias',
                style: TextStyle(fontWeight: FontWeight.w800)),
            const Divider(),
            if (list.isEmpty)
              Text('Nenhum vencimento.',
                  style: TextStyle(color: Colors.grey.shade600))
            else
              ...list.take(6).map(
                    (l) => ListTile(
                      dense: true,
                      title: Text(l.nomePaciente,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          '${l.processoSigadoc} · ${l.especialidade} · ${l.comarca}'),
                      trailing: Chip(
                        label: Text(df.format(l.prazoFinal ?? DateTime.now())),
                        backgroundColor:
                            SisLiminarTheme.warning.withValues(alpha: 0.25),
                      ),
                      onTap: () => onAbrirLiminar(l.id),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.metrics});

  final DashboardMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ');
    final items = <_KpiItem>[
      _KpiItem('Liminares ativas', '${m.totalAtivas}', Icons.balance,
          SisLiminarTheme.primaryBlue, null),
      _KpiItem('Vencendo em 24h', '${m.vencendo24h}', Icons.warning_amber,
          SisLiminarTheme.danger, SisLiminarTheme.danger),
      _KpiItem('Vencendo em 72h', '${m.vencendo72h}', Icons.schedule,
          SisLiminarTheme.warning, SisLiminarTheme.warning),
      _KpiItem('Cumpridas (semana)', '${m.cumpridasSemana}', Icons.check_circle,
          SisLiminarTheme.success, SisLiminarTheme.success),
      _KpiItem('Em atraso', '${m.emAtraso}', Icons.gavel,
          SisLiminarTheme.danger, SisLiminarTheme.danger),
      _KpiItem('Aguard. manifestação', '${m.aguardandoManifestacao}',
          Icons.trending_up, SisLiminarTheme.purple, null),
      _KpiItem('Valor em risco', fmt.format(m.valorEmRisco), Icons.attach_money,
          Colors.grey.shade700, null),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final cross = w > 1200 ? 7 : (w > 700 ? 3 : 2);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.2,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final it = items[i];
            return Material(
              color: Colors.white,
              elevation: 1,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: it.borderTop != null
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border(
                            top: BorderSide(color: it.borderTop!, width: 3)),
                      )
                    : null,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(it.icon, color: it.iconColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(it.valor,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          Text(it.titulo,
                              style: TextStyle(
                                  fontSize: 10, color: Colors.grey.shade700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _KpiItem {
  _KpiItem(this.titulo, this.valor, this.icon, this.iconColor, this.borderTop);
  final String titulo;
  final String valor;
  final IconData icon;
  final Color iconColor;
  final Color? borderTop;
}
