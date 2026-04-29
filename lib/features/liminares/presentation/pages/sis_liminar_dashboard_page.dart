import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../../domain/liminar_assessoramento_kpis.dart';
import '../../domain/liminar_alertas_visibilidade.dart';
import '../../domain/liminar_dashboard_kpi_filter.dart';
import '../../domain/liminar_dashboard_metrics.dart';
import '../../domain/liminar_models.dart';
import '../../domain/sis_liminar_simulacao_perfil.dart';
import '../../domain/liminar_rules.dart';
import '../sis_liminar_theme.dart';
import '../widgets/liminar_processo_sigadoc_label.dart';

class SisLiminarDashboardPage extends StatefulWidget {
  const SisLiminarDashboardPage({
    super.key,
    required this.repo,
    required this.onAbrirLiminar,
    this.usuarioLogado,
    required this.acesso,
  });

  final LiminaresRepository repo;
  final void Function(String liminarId) onAbrirLiminar;
  final UsuarioModel? usuarioLogado;
  final SisLiminarAcessoEfetivo acesso;

  @override
  State<SisLiminarDashboardPage> createState() => _SisLiminarDashboardPageState();
}

class _SisLiminarDashboardPageState extends State<SisLiminarDashboardPage> {
  DashboardKpiFiltro _filtroKpi = DashboardKpiFiltro.nenhum;
  static const int _itensPorPaginaDashboard = 5;
  int _paginaCriticas = 0;
  int _paginaProximos7 = 0;

  void _definirOuAlternarFiltro(DashboardKpiFiltro f) {
    setState(() {
      _filtroKpi = _filtroKpi == f ? DashboardKpiFiltro.nenhum : f;
      _paginaCriticas = 0;
      _paginaProximos7 = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final padH = screenW < 600 ? 12.0 : 20.0;
    final agora = DateTime.now();
    final todos = widget.repo.all;
    final alertasRepo = widget.repo.alertas;
    final verTodos = widget.acesso.veTodasAsPastas;
    final uid = widget.usuarioLogado?.id;
    final filtrados = liminaresAposFiltroKpi(
      todos,
      _filtroKpi,
      agora,
      alertasRepo,
      usuarioIdAlertas: uid,
      administradorVeTodasPastasAlertas: verTodos,
    );
    /// Com filtro ativo, os KPI usam o mesmo recorte das pastas / listas (coerência visual).
    final mPainel = computeDashboardMetrics(
      _filtroKpi == DashboardKpiFiltro.nenhum ? todos : filtrados,
      agora,
    );
    final escopoAlertas = _filtroKpi == DashboardKpiFiltro.nenhum
        ? null
        : filtrados.map((l) => l.id).toSet();
    final naoLidosNoRecorte = _filtroKpi == DashboardKpiFiltro.nenhum
        ? widget.repo.alertasNaoLidosParaUsuario(
            usuarioId: uid,
            administradorVeTodasPastas: verTodos,
          )
        : contarAlertasNaoLidosVisiveis(
            alertasRepo
                .where((a) {
                  final id = a.liminarId?.trim();
                  if (id == null || id.isEmpty) return false;
                  return escopoAlertas!.contains(id);
                })
                .toList(),
            uid,
            verTodosOsAlertas: verTodos,
          );
    final kpisPastas = computeKpisPastasAssessoramento(
      liminares: filtrados,
      alertas: alertasRepo,
      liminarIdsEscopoAlertas: escopoAlertas,
      usuarioIdAlertas: uid,
      administradorVeTodasPastasAlertas: verTodos,
    );

    final idsFiltrados = filtrados.map((l) => l.id).toSet();
    final criticasBase = widget.repo.getCriticas(limit: 500);
    final criticasFull = (_filtroKpi == DashboardKpiFiltro.nenhum
            ? criticasBase
            : criticasBase.where((l) => idsFiltrados.contains(l.id)))
        .toList()
      ..sort((a, b) {
        if (a.ligadaSecretarioSaudeMt != b.ligadaSecretarioSaudeMt) {
          return a.ligadaSecretarioSaudeMt ? -1 : 1;
        }
        final pa = a.prazoFinal;
        final pb = b.prazoFinal;
        if (pa == null && pb == null) return 0;
        if (pa == null) return 1;
        if (pb == null) return -1;
        return pa.compareTo(pb);
      });

    final totalCriticas = criticasFull.length;
    final maxPagCriticas = totalCriticas == 0
        ? 0
        : ((totalCriticas - 1) ~/ _itensPorPaginaDashboard);
    final pagCriticasEfetiva =
        math.min(_paginaCriticas, maxPagCriticas).clamp(0, 999);
    if (totalCriticas > 0 && pagCriticasEfetiva != _paginaCriticas) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _paginaCriticas = pagCriticasEfetiva);
      });
    }
    final inicioCriticas = pagCriticasEfetiva * _itensPorPaginaDashboard;
    final criticas = inicioCriticas >= totalCriticas
        ? <Liminar>[]
        : criticasFull.sublist(
            inicioCriticas,
            math.min(inicioCriticas + _itensPorPaginaDashboard, totalCriticas),
          );

    final prox7Base = widget.repo.getProximos7Dias();
    final prox7Full = _filtroKpi == DashboardKpiFiltro.nenhum
        ? prox7Base
        : prox7Base.where((l) => idsFiltrados.contains(l.id)).toList();

    final totalProx7 = prox7Full.length;
    final maxPagProx7 = totalProx7 == 0
        ? 0
        : ((totalProx7 - 1) ~/ _itensPorPaginaDashboard);
    final pagProx7Efetiva =
        math.min(_paginaProximos7, maxPagProx7).clamp(0, 999);
    if (totalProx7 > 0 && pagProx7Efetiva != _paginaProximos7) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _paginaProximos7 = pagProx7Efetiva);
      });
    }
    final inicioProx7 = pagProx7Efetiva * _itensPorPaginaDashboard;
    final prox7 = inicioProx7 >= totalProx7
        ? <Liminar>[]
        : prox7Full.sublist(
            inicioProx7,
            math.min(inicioProx7 + _itensPorPaginaDashboard, totalProx7),
          );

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
                _dashboardCabecalho(context, agora, todos.length, naoLidosNoRecorte),
                if (widget.usuarioLogado?.sisLiminarAltaGestaoModulo == true ||
                    widget.acesso.simulacaoAtiva ==
                        SisLiminarSimulacaoPerfil.altaGestao) ...[
                  const SizedBox(height: 12),
                  _faixaVisaoExecutiva(context),
                ],
                if (widget.acesso.somenteLeitura) ...[
                  const SizedBox(height: 10),
                  _faixaSomenteLeitura(context),
                ],
                const SizedBox(height: 14),
                _KpiGrid(
                  metrics: mPainel,
                  alertasNaoLidos: naoLidosNoRecorte,
                  filtro: _filtroKpi,
                  totalNoRecorte: filtrados.length,
                  filtroAtivo: _filtroKpi != DashboardKpiFiltro.nenhum,
                  onFiltro: _definirOuAlternarFiltro,
                ),
                const SizedBox(height: 14),
                _barraDistribuicaoStatusPainel(mPainel),
                if (_filtroKpi != DashboardKpiFiltro.nenhum) ...[
                  const SizedBox(height: 10),
                  _faixaFiltroAtivo(context, theme, _filtroKpi),
                ],
                const SizedBox(height: 18),
                _painelPastasAssessoramento(context, kpisPastas, _filtroKpi),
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
                              paginaZeroBased: pagCriticasEfetiva,
                              totalItens: totalCriticas,
                              pageSize: _itensPorPaginaDashboard,
                              onAnterior: pagCriticasEfetiva > 0
                                  ? () => setState(() => _paginaCriticas--)
                                  : null,
                              onProxima: (pagCriticasEfetiva + 1) *
                                          _itensPorPaginaDashboard <
                                      totalCriticas
                                  ? () => setState(() => _paginaCriticas++)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _proximos7(
                              context,
                              theme,
                              prox7,
                              widget.onAbrirLiminar,
                              paginaZeroBased: pagProx7Efetiva,
                              totalItens: totalProx7,
                              pageSize: _itensPorPaginaDashboard,
                              onAnterior: pagProx7Efetiva > 0
                                  ? () => setState(() => _paginaProximos7--)
                                  : null,
                              onProxima: (pagProx7Efetiva + 1) *
                                          _itensPorPaginaDashboard <
                                      totalProx7
                                  ? () => setState(() => _paginaProximos7++)
                                  : null,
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
                          paginaZeroBased: pagCriticasEfetiva,
                          totalItens: totalCriticas,
                          pageSize: _itensPorPaginaDashboard,
                          onAnterior: pagCriticasEfetiva > 0
                              ? () => setState(() => _paginaCriticas--)
                              : null,
                          onProxima: (pagCriticasEfetiva + 1) *
                                      _itensPorPaginaDashboard <
                                  totalCriticas
                              ? () => setState(() => _paginaCriticas++)
                              : null,
                        ),
                        const SizedBox(height: 16),
                        _proximos7(
                          context,
                          theme,
                          prox7,
                          widget.onAbrirLiminar,
                          paginaZeroBased: pagProx7Efetiva,
                          totalItens: totalProx7,
                          pageSize: _itensPorPaginaDashboard,
                          onAnterior: pagProx7Efetiva > 0
                              ? () => setState(() => _paginaProximos7--)
                              : null,
                          onProxima: (pagProx7Efetiva + 1) *
                                      _itensPorPaginaDashboard <
                                  totalProx7
                              ? () => setState(() => _paginaProximos7++)
                              : null,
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

Widget _faixaVisaoExecutiva(BuildContext context) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          SisLiminarTheme.sidebarBg,
          SisLiminarTheme.sidebarBg.withValues(alpha: 0.85),
          SisLiminarTheme.primaryBlue.withValues(alpha: 0.55),
        ],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: SisLiminarTheme.sidebarBg.withValues(alpha: 0.25),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Row(
      children: [
        Icon(Icons.insights_rounded, color: Colors.white.withValues(alpha: 0.95), size: 32),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Visão executiva — Alta gestão',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Painel consolidado para decisão: carteira, risco de prazo, pastas de assessoramento e fila crítica. '
                'Use os cartões acima para filtrar o recorte.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _faixaSomenteLeitura(BuildContext context) {
  return Material(
    color: Colors.blueGrey.shade50,
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.visibility_outlined, color: Colors.blueGrey.shade800),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Perfil convidado: visualização do dashboard e da ficha da liminar sem alterações.',
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: Colors.blueGrey.shade900,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _barraDistribuicaoStatusPainel(DashboardMetrics m) {
  final ordem = [
    StatusLiminar.atrasada,
    StatusLiminar.emCumprimento,
    StatusLiminar.aCumprir,
    StatusLiminar.aguardandoManifestacao,
    StatusLiminar.cumprida,
  ];
  var total = 0;
  for (final s in ordem) {
    total += m.porStatus[s] ?? 0;
  }
  if (total <= 0) return const SizedBox.shrink();
  Color cor(StatusLiminar s) => switch (s) {
        StatusLiminar.atrasada => Colors.red.shade700,
        StatusLiminar.emCumprimento => Colors.orange.shade800,
        StatusLiminar.aCumprir => SisLiminarTheme.primaryBlue,
        StatusLiminar.aguardandoManifestacao => SisLiminarTheme.purple,
        StatusLiminar.cumprida => SisLiminarTheme.success,
      };
  return _DashboardCard(
    title: 'Distribuição por situação processual',
    subtitle:
        'Proporção das liminares no recorte atual (cores alinhadas ao status exibido na lista).',
    minHeight: 56,
    bodyFixedHeight: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Row(
            children: [
              for (final s in ordem)
                if ((m.porStatus[s] ?? 0) > 0)
                  Expanded(
                    flex: m.porStatus[s] ?? 0,
                    child: Container(
                      height: 14,
                      color: cor(s),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final s in ordem)
              if ((m.porStatus[s] ?? 0) > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: cor(s),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${s.labelPt}: ${m.porStatus[s]}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
          ],
        ),
      ],
    ),
  );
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
          const Icon(Icons.filter_alt_rounded, color: SisLiminarTheme.sidebarBg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Filtro ativo: ${legendaFiltroKpi(filtro)} · pastas e painéis abaixo mostram só este recorte. '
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
        'Volume na competência, filas operacionais, atrasos, prioridade institucional (Secretário de Saúde MT) e novidades.'
        '${filtroKpi != DashboardKpiFiltro.nenhum ? ' Valores conforme o filtro do painel superior.' : ''}',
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
            // Pastas com 5 KPIs + cabeçalho: precisam de células mais altas (ratio menor → mais altura).
            childAspectRatio: switch (cross) {
              5 => 0.68,
              3 => 0.76,
              2 => 0.82,
              _ => 0.9,
            },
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
                    const SizedBox(height: 8),
                    const Divider(height: 10),
                    _metricaPastaIcone(
                      theme,
                      Icons.folder_open_outlined,
                      '${k.liminaresDistintas}',
                      'Liminares com pedido nesta pasta',
                      cor,
                    ),
                    _metricaPastaIcone(
                      theme,
                      Icons.play_circle_outline,
                      '${k.emAberto}',
                      'Em aberto (cumprir, andamento, atraso ou manifestação)',
                      cor,
                    ),
                    _metricaPastaIcone(
                      theme,
                      Icons.gavel_rounded,
                      '${k.atrasadas}',
                      'Em atraso (prazo vencido)',
                      k.atrasadas > 0 ? SisLiminarTheme.danger : cor,
                      destaque: k.atrasadas > 0,
                    ),
                    _metricaPastaIcone(
                      theme,
                      Icons.workspace_premium_rounded,
                      '${k.prioridadeSecretarioSaudeMt}',
                      'Prioridade máx. (ligação Sec. Saúde MT)',
                      const Color(0xFFE65100),
                      destaque: k.prioridadeSecretarioSaudeMt > 0,
                    ),
                    _metricaPastaIcone(
                      theme,
                      Icons.calendar_today_outlined,
                      '${k.novasUltimos30Dias}',
                      'Novos cadastros nos últimos 30 dias',
                      cor,
                    ),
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

Widget _metricaPastaIcone(
  ThemeData theme,
  IconData icon,
  String valor,
  String legenda,
  Color corIcone, {
  bool destaque = false,
}) {
  final bg = destaque
      ? corIcone.withValues(alpha: 0.12)
      : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4);
  return Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: destaque ? Border.all(color: corIcone.withValues(alpha: 0.35)) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: corIcone),
            const SizedBox(width: 8),
            Text(
              valor,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(width: 6),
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
      ),
    ),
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

Widget _rodapePaginacaoDashboard(
  ThemeData theme, {
  required int paginaZeroBased,
  required int totalItens,
  required int pageSize,
  required VoidCallback? onAnterior,
  required VoidCallback? onProxima,
}) {
  if (totalItens <= 0) return const SizedBox.shrink();
  final totalPaginas = math.max(
    1,
    (totalItens + pageSize - 1) ~/ pageSize,
  );
  return Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Página ${paginaZeroBased + 1} de $totalPaginas · '
            '$totalItens registro(s) · $pageSize por página',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TextButton(
          onPressed: onAnterior,
          child: const Text('Anterior'),
        ),
        TextButton(
          onPressed: onProxima,
          child: const Text('Próxima'),
        ),
      ],
    ),
  );
}

Widget _tabelaCriticas(
  BuildContext context,
  ThemeData theme,
  List<Liminar> criticas,
  void Function(String liminarId) onAbrirLiminar, {
  required int paginaZeroBased,
  required int totalItens,
  required int pageSize,
  required VoidCallback? onAnterior,
  required VoidCallback? onProxima,
}) {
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
                onPressed: () {
                  // Navegação para lista filtrada pode ser ligada ao shell no futuro.
                },
                child: const Text('Ver todas'),
              ),
            ],
          ),
          Text(
            'Processos em situação crítica (ex.: atraso). Destaque laranja: prioridade máxima — ligação direta ao Secretário de Saúde de MT.',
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
                            side: BorderSide(
                              color: l.ligadaSecretarioSaudeMt
                                  ? const Color(0xFFE65100).withValues(alpha: 0.45)
                                  : theme.colorScheme.outlineVariant,
                              width: l.ligadaSecretarioSaudeMt ? 1.5 : 1,
                            ),
                          ),
                          child: ListTile(
                            title: LiminarProcessoSigadocLabel(
                              l.processoSigadoc,
                              fontWeight: FontWeight.w700,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${l.nomePaciente} · ${l.comarca}'),
                                const SizedBox(height: 6),
                                _chipPrioridadeCritica(l),
                              ],
                            ),
                            trailing: FilledButton(
                              onPressed: () => onAbrirLiminar(l.id),
                              child: const Text('Abrir'),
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
                  dataRowMinHeight: 64,
                  dataRowMaxHeight: 88,
                  headingRowColor: WidgetStatePropertyAll(
                    theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  ),
                  columnSpacing: 20,
                  columns: const [
                    DataColumn(label: Text('Processo / paciente')),
                    DataColumn(label: Text('Prioridade')),
                    DataColumn(label: Text('Comarca')),
                    DataColumn(label: Text('Prazo')),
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
                                  LiminarProcessoSigadocLabel(
                                    l.processoSigadoc,
                                    fontWeight: FontWeight.w600,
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
                          DataCell(_chipPrioridadeCritica(l)),
                          DataCell(Text(l.comarca)),
                          DataCell(Text(_contador(l), style: const TextStyle(fontWeight: FontWeight.w700))),
                          DataCell(
                            Text(
                              l.assessorJuridicoNome.trim().isEmpty || l.assessorJuridicoNome == '—'
                                  ? '—'
                                  : l.assessorJuridicoNome,
                            ),
                          ),
                          DataCell(
                            FilledButton(
                              onPressed: () => onAbrirLiminar(l.id),
                              style: FilledButton.styleFrom(
                                backgroundColor: SisLiminarTheme.primaryBlue,
                              ),
                              child: const Text('Abrir'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
          _rodapePaginacaoDashboard(
            theme,
            paginaZeroBased: paginaZeroBased,
            totalItens: totalItens,
            pageSize: pageSize,
            onAnterior: onAnterior,
            onProxima: onProxima,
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

Widget _chipPrioridadeCritica(Liminar l) {
  if (l.ligadaSecretarioSaudeMt) {
    return Material(
      color: const Color(0xFFE65100).withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.workspace_premium_rounded, size: 16, color: Colors.orange.shade900),
            const SizedBox(width: 6),
            Text(
              'Prioridade máx. · Sec. Saúde (MT)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.orange.shade900,
              ),
            ),
          ],
        ),
      ),
    );
  }
  return Text(
    'Demais prioridades',
    style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
  );
}

Widget _proximos7(
  BuildContext context,
  ThemeData theme,
  List<Liminar> list,
  void Function(String liminarId) onAbrirLiminar, {
  required int paginaZeroBased,
  required int totalItens,
  required int pageSize,
  required VoidCallback? onAnterior,
  required VoidCallback? onProxima,
}) {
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
          else ...[
            ...list.map(
              (l) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l.nomePaciente,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LiminarProcessoSigadocLabel(
                      l.processoSigadoc,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      '${l.especialidade} · ${l.comarca}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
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
            _rodapePaginacaoDashboard(
              theme,
              paginaZeroBased: paginaZeroBased,
              totalItens: totalItens,
              pageSize: pageSize,
              onAnterior: onAnterior,
              onProxima: onProxima,
            ),
          ],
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
    required this.totalNoRecorte,
    required this.filtroAtivo,
    required this.onFiltro,
  });

  final DashboardMetrics metrics;
  final int alertasNaoLidos;
  final DashboardKpiFiltro filtro;
  /// Quantidade de liminares no recorte atual (reflete o filtro KPI).
  final int totalNoRecorte;
  final bool filtroAtivo;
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
      _KpiItem(
        'Prioridade Sec. Saúde (MT)',
        '${m.ativasLigadasSecretarioSaudeMt}',
        Icons.workspace_premium_rounded,
        const Color(0xFFE65100),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (filtroAtivo)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: SisLiminarTheme.sidebarBg.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.filter_list_rounded,
                        size: 18, color: SisLiminarTheme.sidebarBg),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Números dos cartões = recorte atual ($totalNoRecorte liminar(es)). '
                        'Pastas, críticas e próximos 7 dias seguem o mesmo filtro.',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        LayoutBuilder(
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
                childAspectRatio: cross == 1 ? 3.2 : 2.1,
              ),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final it = items[i];
                final f = dashboardKpiFiltroPorIndiceCartao(i);
                final sel = filtro == f;
                final card = Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onFiltro(f),
                    splashColor: it.iconColor.withValues(alpha: 0.12),
                    highlightColor: it.iconColor.withValues(alpha: 0.06),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        gradient: sel
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  it.iconColor.withValues(alpha: 0.14),
                                  Colors.white,
                                  SisLiminarTheme.sidebarActive.withValues(alpha: 0.06),
                                ],
                              )
                            : null,
                        color: sel ? null : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: sel
                              ? SisLiminarTheme.sidebarActive
                              : theme.colorScheme.outlineVariant
                                  .withValues(alpha: 0.35),
                          width: sel ? 2 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: sel
                                ? SisLiminarTheme.sidebarActive.withValues(alpha: 0.22)
                                : Colors.black.withValues(alpha: 0.06),
                            blurRadius: sel ? 14 : 8,
                            offset: Offset(0, sel ? 4 : 2),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: sel ? 48 : 44,
                            height: sel ? 48 : 44,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  it.iconColor.withValues(alpha: 0.2),
                                  it.iconColor.withValues(alpha: 0.08),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: it.iconColor.withValues(alpha: sel ? 0.45 : 0.2),
                              ),
                              boxShadow: sel
                                  ? [
                                      BoxShadow(
                                        color: it.iconColor.withValues(alpha: 0.25),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Icon(it.icon, color: it.iconColor, size: sel ? 24 : 22),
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
                                    fontWeight: FontWeight.w900,
                                    fontSize: sel ? 22 : 20,
                                    letterSpacing: -0.5,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  it.titulo,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    height: 1.25,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          if (sel)
                            const Padding(
                              padding: EdgeInsets.only(left: 4),
                              child: Icon(
                                Icons.check_circle_rounded,
                                size: 20,
                                color: SisLiminarTheme.sidebarActive,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );

                return Tooltip(
                  message: filtroAtivo
                      ? 'Toque para trocar o recorte ou no mesmo cartão para limpar o filtro. '
                          'Critério: «${it.titulo}».'
                      : 'Toque para filtrar pastas e painéis abaixo por «${it.titulo}». '
                          'Toque de novo no mesmo cartão para limpar.',
                  waitDuration: const Duration(milliseconds: 400),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: filtroAtivo && !sel ? 0.58 : 1,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 160),
                      scale: sel ? 1.02 : 1,
                      child: card,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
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
