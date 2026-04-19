import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_assessoramento_kpis.dart';
import '../../domain/liminar_dashboard_kpi_filter.dart';
import '../../domain/liminar_dashboard_metrics.dart';
import '../../domain/liminar_fluxo_inteligencia.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_rules.dart';
import '../sis_liminar_theme.dart';

class SisLiminarDashboardPage extends StatefulWidget {
  const SisLiminarDashboardPage({
    super.key,
    required this.repo,
    required this.onAbrirLiminar,
  });

  final LiminaresRepository repo;
  final void Function(String liminarId) onAbrirLiminar;

  @override
  State<SisLiminarDashboardPage> createState() => _SisLiminarDashboardPageState();
}

class _SisLiminarDashboardPageState extends State<SisLiminarDashboardPage> {
  DashboardKpiFiltro _filtroKpi = DashboardKpiFiltro.nenhum;

  void _definirOuAlternarFiltro(DashboardKpiFiltro f) {
    setState(() {
      _filtroKpi = _filtroKpi == f ? DashboardKpiFiltro.nenhum : f;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final padH = screenW < 600 ? 12.0 : 20.0;
    final agora = DateTime.now();
    final todos = widget.repo.all;
    final m = computeDashboardMetrics(todos, agora);
    final alertasRepo = widget.repo.alertas;
    final naoLidos = widget.repo.alertasNaoLidos;

    final filtrados =
        liminaresAposFiltroKpi(todos, _filtroKpi, agora, alertasRepo);
    final escopoAlertas = _filtroKpi == DashboardKpiFiltro.nenhum
        ? null
        : filtrados.map((l) => l.id).toSet();
    final kpisPastas = computeKpisPastasAssessoramento(
      liminares: filtrados,
      alertas: alertasRepo,
      liminarIdsEscopoAlertas: escopoAlertas,
    );

    final idsFiltrados = filtrados.map((l) => l.id).toSet();
    final criticasBase = widget.repo.getCriticas(limit: 50);
    final criticas = (_filtroKpi == DashboardKpiFiltro.nenhum
            ? criticasBase
            : criticasBase.where((l) => idsFiltrados.contains(l.id)))
        .take(10)
        .toList();

    final prox7Base = widget.repo.getProximos7Dias();
    final prox7 = _filtroKpi == DashboardKpiFiltro.nenhum
        ? prox7Base
        : prox7Base.where((l) => idsFiltrados.contains(l.id)).toList();

    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1560),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padH, 16, padH, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _dashboardCabecalho(context, agora, todos.length, naoLidos),
                const SizedBox(height: 14),
                _KpiGrid(
                  metrics: m,
                  alertasNaoLidos: naoLidos,
                  filtro: _filtroKpi,
                  onFiltro: _definirOuAlternarFiltro,
                ),
                if (_filtroKpi != DashboardKpiFiltro.nenhum) ...[
                  const SizedBox(height: 10),
                  _faixaFiltroAtivo(context, theme, _filtroKpi),
                ],
                const SizedBox(height: 18),
                _painelPastasAssessoramento(context, kpisPastas, _filtroKpi),
                const SizedBox(height: 18),
                _painelEstrategicoFluxo(
                  context,
                  theme,
                  filtrados,
                  agora,
                  widget.onAbrirLiminar,
                  kpisPastas,
                ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth > 1100;
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _chartStatus(context, m),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _chartLinha(context, filtrados, agora),
                          ),
                        ],
                      );
                    }
                    if (c.maxWidth > 720) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _chartStatus(context, m)),
                          const SizedBox(width: 14),
                          Expanded(child: _chartLinha(context, filtrados, agora)),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _chartStatus(context, m),
                        const SizedBox(height: 14),
                        _chartLinha(context, filtrados, agora),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, c) {
                    if (c.maxWidth > 900) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: _tabelaCriticas(
                              context,
                              theme,
                              criticas,
                              widget.onAbrirLiminar,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _proximos7(
                              context,
                              theme,
                              prox7,
                              widget.onAbrirLiminar,
                            ),
                          ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _tabelaCriticas(
                          context,
                          theme,
                          criticas,
                          widget.onAbrirLiminar,
                        ),
                        const SizedBox(height: 16),
                        _proximos7(
                          context,
                          theme,
                          prox7,
                          widget.onAbrirLiminar,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _dashboardCabecalho(
  BuildContext context,
  DateTime agora,
  int totalLiminares,
  int alertasNaoLidos,
) {
  final theme = Theme.of(context);
  final df = DateFormat("EEEE, d 'de' MMMM 'de' yyyy", 'pt_BR');
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        df.format(agora),
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: SisLiminarTheme.sidebarBg,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        '$totalLiminares liminar(es) carregada(s) · $alertasNaoLidos alerta(s) não lido(s). '
        'As pastas abaixo refletem medicamentos, procedimentos, home care, acolhimento e especialidade.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          height: 1.45,
        ),
      ),
    ],
  );
}

Widget _faixaFiltroAtivo(
  BuildContext context,
  ThemeData theme,
  DashboardKpiFiltro filtro,
) {
  if (filtro == DashboardKpiFiltro.nenhum) return const SizedBox.shrink();
  return Material(
    color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.12),
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.filter_alt_rounded, color: SisLiminarTheme.sidebarBg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Filtro ativo: ${legendaFiltroKpi(filtro)} · pastas, gráficos e painéis abaixo mostram só este recorte. '
              'Toque de novo no mesmo KPI para limpar.',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Cartões por pasta (1–5): volume, abertos e alertas — alinhado a [computeKpisPastasAssessoramento].
Widget _painelPastasAssessoramento(
  BuildContext context,
  List<PastaAssessoramentoKpi> kpis,
  DashboardKpiFiltro filtroKpi,
) {
  final theme = Theme.of(context);
  const accents = <Color>[
    Color(0xFF3949AB),
    Color(0xFF00897B),
    Color(0xFF5E35B1),
    Color(0xFFE65100),
    Color(0xFF455A64),
  ];

  return _DashboardCard(
    title: 'Assessoramento por pasta',
    subtitle:
        'Competência por tipo de pedido: quantas liminares tocaram cada pasta, o que segue em aberto e alertas novos não lidos.'
        '${filtroKpi != DashboardKpiFiltro.nenhum ? ' Números filtrados pelo KPI selecionado acima.' : ''}',
    minHeight: 72,
    bodyFixedHeight: false,
    child: LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final cross = w > 1080
            ? 5
            : w > 720
                ? 3
                : w > 420
                    ? 2
                    : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            // Células um pouco mais altas que 1.22/1.35 para evitar overflow no rodapé.
            childAspectRatio: cross >= 3 ? 1.16 : 1.28,
          ),
          itemCount: kpis.length,
          itemBuilder: (context, i) {
            final k = kpis[i];
            final p = k.pasta;
            final cor = accents[i % accents.length];
            return DecoratedBox(
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cor.withValues(alpha: 0.28)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: Transform.rotate(
                            angle: -0.22,
                            child: Text(
                              p.marcaDaguaAssessoramento,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 38,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                                color: cor.withValues(alpha: 0.16),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: cor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            p.tipoBadge,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: cor,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (k.alertasNaoLidosDestaPasta > 0)
                          Tooltip(
                            message: 'Alertas não lidos desta pasta',
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.red.shade700,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.notifications_active, size: 14, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${k.alertasNaoLidosDestaPasta}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      p.tituloAmigavel,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ref. encaminhamento: ${p.marcaDaguaAssessoramento}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    const Divider(height: 14),
                    _linhaMetricaPasta(theme, '${k.liminaresDistintas}', 'liminares com pedido nesta pasta'),
                    _linhaMetricaPasta(theme, '${k.emAberto}', 'em aberto (a cumprir, andamento, atraso ou manifestação)'),
                    _linhaMetricaPasta(theme, '${k.novasUltimos30Dias}', 'entraram nos últimos 30 dias'),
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
    ),
  );
}

Widget _linhaMetricaPasta(ThemeData theme, String valor, String legenda) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          child: Text(
            valor,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: Text(
            legenda,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.25,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _painelEstrategicoFluxo(
  BuildContext context,
  ThemeData theme,
  List<Liminar> todos,
  DateTime agora,
  void Function(String) onAbrirLiminar,
  List<PastaAssessoramentoKpi> kpisPastas,
) {
  final risco = liminaresComRiscoDeAtraso(todos, agora);
  final gargalos = gargalosPorEtapaFluxo(todos, agora);
  final topGargalos = gargalos.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  PastaAssessoramentoKpi? pastaMaiorFila;
  var maxAberto = 0;
  for (final k in kpisPastas) {
    if (k.emAberto > maxAberto) {
      maxAberto = k.emAberto;
      pastaMaiorFila = k;
    }
  }

  return _DashboardCard(
    title: 'Painel estratégico — fluxo e risco',
    subtitle:
        'Processos com risco de atraso (semáforo) e etapas onde mais há pendências',
    minHeight: 120,
    bodyFixedHeight: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pastaMaiorFila != null && maxAberto > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: SisLiminarTheme.sidebarBg.withValues(alpha: 0.25),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.insights_outlined, color: SisLiminarTheme.sidebarBg, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Maior fila operacional por pasta: ${pastaMaiorFila.pasta.tipoBadge} '
                        '(${pastaMaiorFila.pasta.tituloAmigavel}) com $maxAberto liminar(es) em aberto. '
                        'Priorize encaminhamentos e respostas nesta competência.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Text(
          'Risco de atraso na entrega (${risco.length})',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (risco.isEmpty)
          Text(
            'Nenhuma liminar ativa em zona amarela ou vermelha.',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
          )
        else
          ...risco.take(12).map(
                (l) => ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.warning_amber_rounded,
                    color: semaforoPrazo(l.prazoFinal, agora) == 'vermelho'
                        ? Colors.red.shade700
                        : Colors.amber.shade800,
                  ),
                  title: Text(
                    l.processoSigadoc,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l.prazoFinal != null
                        ? 'Prazo ${DateFormat('dd/MM/yyyy', 'pt_BR').format(l.prazoFinal!)} · ${l.nomePaciente}'
                        : l.nomePaciente,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onAbrirLiminar(l.id),
                ),
              ),
        const Divider(height: 28),
        Text(
          'Onde o processo mais “para” (pendente ou em andamento)',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (topGargalos.isEmpty)
          Text(
            'Sem gargalos mapeados.',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: topGargalos.take(10).map((e) {
              return Chip(
                avatar: CircleAvatar(
                  backgroundColor: SisLiminarTheme.sidebarBg.withValues(alpha: 0.2),
                  child: Text(
                    '${e.value}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
                label: Text(e.key, style: const TextStyle(fontSize: 12)),
              );
            }).toList(),
          ),
      ],
    ),
  );
}

Widget _chartStatus(BuildContext context, DashboardMetrics m) {
  final entries = m.porStatus.entries.where((e) => e.value > 0).toList();
  final colors = [
    SisLiminarTheme.primaryBlue,
    SisLiminarTheme.warning,
    SisLiminarTheme.success,
    SisLiminarTheme.danger,
    SisLiminarTheme.purple,
  ];
  final theme = Theme.of(context);
  return _DashboardCard(
    title: 'Status das liminares',
    subtitle: 'Distribuição por situação processual',
    minHeight: 240,
    child: entries.isEmpty
        ? Center(
            child: Text(
              'Sem dados para o período',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          )
        : Column(
            children: [
              Expanded(
                child: PieChart(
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
                          color: Colors.white,
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < entries.length; i++)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: colors[i % colors.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${entries[i].key.labelPt} · ${entries[i].value}',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
  );
}

Widget _chartLinha(BuildContext context, List<Liminar> filtrados, DateTime agora) {
  final m = computeDashboardMetrics(filtrados, agora);
  final keys = m.entradasPorDia.keys.toList()..sort();
  final spotsE = <FlSpot>[];
  final spotsC = <FlSpot>[];
  for (var i = 0; i < keys.length; i++) {
    final k = keys[i];
    spotsE.add(FlSpot(i.toDouble(), (m.entradasPorDia[k] ?? 0).toDouble()));
    spotsC.add(FlSpot(i.toDouble(), (m.cumprimentosPorDia[k] ?? 0).toDouble()));
  }
  final theme = Theme.of(context);
  return _DashboardCard(
    title: 'Entradas vs. cumprimentos',
    subtitle: 'Últimos 30 dias (recebimento x protocolo de cumprimento)',
    minHeight: 240,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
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
                  sideTitles: SideTitles(showTitles: true, reservedSize: 28),
                ),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legendaLinha(theme, SisLiminarTheme.primaryBlue, 'Entradas (recebimento)'),
            const SizedBox(width: 20),
            _legendaLinha(theme, SisLiminarTheme.success, 'Cumprimentos (protocolo)'),
          ],
        ),
      ],
    ),
  );
}

Widget _legendaLinha(ThemeData theme, Color cor, String texto) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 18,
        height: 3,
        decoration: BoxDecoration(
          color: cor,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 8),
      Text(texto, style: theme.textTheme.labelSmall),
    ],
  );
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.title,
    this.subtitle,
    required this.minHeight,
    required this.child,
    this.bodyFixedHeight = true,
  });

  final String title;
  final String? subtitle;
  final double minHeight;
  final Widget child;

  /// Quando `true`, o corpo do card tem altura exatamente [minHeight] (gráficos).
  /// Quando `false`, usa só altura mínima para o conteúdo poder crescer sem overflow.
  final bool bodyFixedHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = bodyFixedHeight
        ? SizedBox(height: minHeight, child: child)
        : ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: child,
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
        boxShadow: SisLiminarTheme.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 10),
            body,
          ],
        ),
      ),
    );
  }
}

Widget _tabelaCriticas(
  BuildContext context,
  ThemeData theme,
  List<Liminar> criticas,
  void Function(String liminarId) onAbrirLiminar,
) {
  return DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
      border: Border.all(
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
      ),
      boxShadow: SisLiminarTheme.cardShadow,
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Liminares críticas',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {},
                child: const Text('Ver todas'),
              ),
            ],
          ),
          Text(
            'Priorize cumprimento e manifestações',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Divider(height: 24),
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 600) {
                return Column(
                  children: criticas
                      .map(
                        (l) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: theme.colorScheme.outlineVariant),
                          ),
                          child: ListTile(
                            title: Text(l.processoSigadoc),
                            subtitle: Text('${l.nomePaciente} · ${l.comarca}'),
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
                  headingRowColor: WidgetStatePropertyAll(
                    theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  ),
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
                                  Text(
                                    l.processoSigadoc,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    l.nomePaciente,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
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
                                backgroundColor: SisLiminarTheme.primaryBlue,
                              ),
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
    child: Text(
      s.labelPt,
      style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

Widget _proximos7(
  BuildContext context,
  ThemeData theme,
  List<Liminar> list,
  void Function(String liminarId) onAbrirLiminar,
) {
  final df = DateFormat('dd/MM', 'pt_BR');
  return DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
      border: Border.all(
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
      ),
      boxShadow: SisLiminarTheme.cardShadow,
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Próximos 7 dias',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            'Prazos a vencer',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Divider(height: 20),
          if (list.isEmpty)
            Text(
              'Nenhum vencimento.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            )
          else
            ...list.take(6).map(
                  (l) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l.nomePaciente,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${l.processoSigadoc} · ${l.especialidade} · ${l.comarca}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Chip(
                      label: Text(df.format(l.prazoFinal ?? DateTime.now())),
                      backgroundColor: SisLiminarTheme.warning.withValues(alpha: 0.22),
                      side: BorderSide.none,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onTap: () => onAbrirLiminar(l.id),
                  ),
                ),
        ],
      ),
    ),
  );
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({
    required this.metrics,
    required this.alertasNaoLidos,
    required this.filtro,
    required this.onFiltro,
  });

  final DashboardMetrics metrics;
  final int alertasNaoLidos;
  final DashboardKpiFiltro filtro;
  final void Function(DashboardKpiFiltro) onFiltro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = metrics;
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ');
    final corAlerta =
        alertasNaoLidos > 0 ? Colors.red.shade700 : theme.colorScheme.outline;
    final items = <_KpiItem>[
      _KpiItem('Liminares ativas', '${m.totalAtivas}', Icons.balance_rounded,
          SisLiminarTheme.primaryBlue),
      _KpiItem(
        'Alertas não lidos',
        '$alertasNaoLidos',
        Icons.notifications_active_rounded,
        corAlerta,
      ),
      _KpiItem('Vencendo em 24h', '${m.vencendo24h}', Icons.warning_amber_rounded,
          SisLiminarTheme.danger),
      _KpiItem('Vencendo em 72h', '${m.vencendo72h}', Icons.schedule_rounded,
          SisLiminarTheme.warning),
      _KpiItem('Cumpridas (semana)', '${m.cumpridasSemana}', Icons.check_circle_rounded,
          SisLiminarTheme.success),
      _KpiItem('Em atraso', '${m.emAtraso}', Icons.gavel_rounded,
          SisLiminarTheme.danger),
      _KpiItem('Aguard. manifestação', '${m.aguardandoManifestacao}',
          Icons.trending_up_rounded, SisLiminarTheme.purple),
      _KpiItem('Valor em risco', fmt.format(m.valorEmRisco), Icons.attach_money_rounded,
          theme.colorScheme.onSurfaceVariant),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final cross = w > 1300
            ? 4
            : w > 1000
                ? 4
                : w > 700
                    ? 2
                    : w > 520
                        ? 2
                        : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: cross == 1 ? 3.5 : 2.25,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final it = items[i];
            final f = dashboardKpiFiltroPorIndiceCartao(i);
            final sel = filtro == f;
            return Tooltip(
              message:
                  'Toque para filtrar pastas, gráficos e painéis por «${it.titulo}». Toque de novo para limpar.',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
                  onTap: () => onFiltro(f),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
                      border: Border.all(
                        color: sel
                            ? SisLiminarTheme.sidebarActive
                            : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                        width: sel ? 2.5 : 1,
                      ),
                      boxShadow: SisLiminarTheme.cardShadow,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: it.iconColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(it.icon, color: it.iconColor, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                it.valor,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                it.titulo,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  height: 1.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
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
  _KpiItem(this.titulo, this.valor, this.icon, this.iconColor);
  final String titulo;
  final String valor;
  final IconData icon;
  final Color iconColor;
}
