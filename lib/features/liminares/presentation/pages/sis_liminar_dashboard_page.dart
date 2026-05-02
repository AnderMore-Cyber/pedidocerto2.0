import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../../domain/liminar_alertas_visibilidade.dart';
import '../../domain/liminar_assessoramento_kpis.dart';
import '../../domain/liminar_dashboard_kpi_destaque.dart';
import '../../domain/liminar_dashboard_metrics.dart';
import '../../domain/liminar_dashboard_strategic.dart';
import '../../domain/liminar_models.dart';
import '../../domain/sis_liminar_perfil_operador.dart';
import '../../domain/sis_liminar_simulacao_perfil.dart';
import '../sis_liminar_theme.dart';

class SisLiminarDashboardPage extends StatefulWidget {
  const SisLiminarDashboardPage({
    super.key,
    required this.repo,
    required this.onAbrirLiminar,
    this.usuarioLogado,
    required this.acesso,
    this.setoresMenu = const [],
  });

  final LiminaresRepository repo;
  final void Function(String liminarId) onAbrirLiminar;
  final UsuarioModel? usuarioLogado;
  final SisLiminarAcessoEfetivo acesso;
  final List<LiminarSetor> setoresMenu;

  @override
  State<SisLiminarDashboardPage> createState() => _SisLiminarDashboardPageState();
}

class _SisLiminarDashboardPageState extends State<SisLiminarDashboardPage> {
  DashboardKpiDestaque _destaqueKpi = DashboardKpiDestaque.nenhum;
  int? _anoCompetenciaChegada;
  SerieTemporalGranularidade _granularidadeSerie = SerieTemporalGranularidade.mes;
  int _limiteRanking = 5;
  /// Mini-cartão em destaque no painel SLA/lead (só evidência na faixa colorida).
  int? _destaquePainelEstrategico;

  void _alternarDestaqueKpi(DashboardKpiDestaque d) {
    setState(() {
      _destaqueKpi = _destaqueKpi == d ? DashboardKpiDestaque.nenhum : d;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final padH = screenW < 600 ? 12.0 : 20.0;
    final agora = DateTime.now();
    final todosRepo = widget.repo.all;
    final todosAno =
        filtrarAnoCompetenciaChegada(todosRepo, _anoCompetenciaChegada);
    final alertasRepo = widget.repo.alertas;
    final verTodos = widget.acesso.veTodasAsPastas;
    final uid = widget.usuarioLogado?.id;
    Set<int>? pastasOvAlertas;
    if (!verTodos) {
      final v = widget.acesso.pastasVinculoUsuario(uid, widget.setoresMenu);
      if (v.isNotEmpty) pastasOvAlertas = v;
    }

    final liminaresRecorte = liminaresPorCriterioDestaqueKpi(
      todosAno,
      _destaqueKpi,
      agora,
      alertasRepo,
      usuarioIdAlertas: uid,
      administradorVeTodasPastasAlertas: verTodos,
      setoresAlertas: widget.setoresMenu,
      perfilAlertas: widget.acesso.perfilOperador,
      pastasPermitidasOverrideAlertas: pastasOvAlertas,
    );
    final idsRecorte = {
      for (final l in liminaresRecorte)
        if (l.id.trim().isNotEmpty) l.id.trim(),
    };

    var alertasNaoLidosRelacionadosRecorte = 0;
    for (final al in alertasRepo) {
      if (al.lido) continue;
      final lid = al.liminarId?.trim();
      if (lid == null || lid.isEmpty || !idsRecorte.contains(lid)) continue;
      if (!alertaLiminarVisivelParaUsuario(
        al,
        uid,
        verTodosOsAlertas: verTodos,
        setores: widget.setoresMenu,
        perfilOperador: widget.acesso.perfilOperador,
        pastasPermitidasOverride: pastasOvAlertas,
        liminarPorId: widget.repo.getById,
      )) {
        continue;
      }
      alertasNaoLidosRelacionadosRecorte++;
    }

    final strategic = computeStrategicSnapshot(liminaresRecorte);
    final mPainel = computeDashboardMetrics(liminaresRecorte, agora);
    final naoLidosNoRecorte = widget.repo.alertasNaoLidosParaUsuario(
      usuarioId: uid,
      administradorVeTodasPastas: verTodos,
      setores: widget.setoresMenu,
      perfilOperador: widget.acesso.perfilOperador,
      pastasPermitidasOverride: pastasOvAlertas,
    );
    final kpisPastas = computeKpisPastasAssessoramento(
      liminares: liminaresRecorte,
      alertas: alertasRepo,
      liminarIdsEscopoAlertas:
          _destaqueKpi != DashboardKpiDestaque.nenhum ? idsRecorte : null,
      usuarioIdAlertas: uid,
      administradorVeTodasPastasAlertas: verTodos,
      setoresAlertas: widget.setoresMenu,
      perfilOperadorAlertas: widget.acesso.perfilOperador,
      pastasPermitidasOverrideAlertas: pastasOvAlertas,
    );

    final seriePontos = computeSerieTemporalLiminares(
      items: liminaresRecorte,
      granularidade: _granularidadeSerie,
    );

    final anosDisponiveis = <int>{
      for (final l in todosRepo) l.dataRecebimento.year,
    }.toList()
      ..sort();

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
                _dashboardCabecalho(
                  context,
                  agora,
                  liminaresRecorte.length,
                  todosAno.length,
                  naoLidosNoRecorte,
                  repo: widget.repo,
                  usuarioId: uid,
                  administradorVeTodasPastas: verTodos,
                  setoresMenu: widget.setoresMenu,
                  perfilOperador: widget.acesso.perfilOperador,
                  pastasPermitidasOverrideAlertas: pastasOvAlertas,
                  anosDisponiveis: anosDisponiveis,
                  anoSelecionado: _anoCompetenciaChegada,
                  onAno: (a) => setState(() => _anoCompetenciaChegada = a),
                ),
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
                const SizedBox(height: 12),
                _faixaKpisSlaLeadTime(
                  context,
                  strategic,
                  destaqueIndex: _destaquePainelEstrategico,
                  onDestaqueIndex: (i) => setState(() {
                    _destaquePainelEstrategico =
                        _destaquePainelEstrategico == i ? null : i;
                  }),
                ),
                const SizedBox(height: 14),
                _KpiGrid(
                  strategic: strategic,
                  metrics: mPainel,
                  alertasNaoLidos: alertasNaoLidosRelacionadosRecorte,
                  destaque: _destaqueKpi,
                  totalCompetenciaAno: todosAno.length,
                  totalAposFiltroKpi: liminaresRecorte.length,
                  destaqueAtivo: _destaqueKpi != DashboardKpiDestaque.nenhum,
                  onAlternarDestaque: _alternarDestaqueKpi,
                ),
                const SizedBox(height: 14),
                _barraDistribuicaoStatusPainel(mPainel),
                if (_destaqueKpi != DashboardKpiDestaque.nenhum) ...[
                  const SizedBox(height: 10),
                  _faixaDestaqueKpiAtivo(context, theme, _destaqueKpi),
                ],
                const SizedBox(height: 14),
                _painelTermometrosCriticidadeResposta(context, strategic),
                const SizedBox(height: 14),
                _painelSerieTemporal(
                  context,
                  seriePontos,
                  granularidade: _granularidadeSerie,
                  onGranularidade: (g) =>
                      setState(() => _granularidadeSerie = g),
                ),
                const SizedBox(height: 18),
                _painelPastasAssessoramento(
                  context,
                  kpisPastas,
                  strategic.termosPastas,
                ),
                const SizedBox(height: 18),
                _painelRankingsProducao(
                  context,
                  strategic,
                  limite: _limiteRanking,
                  onLimite: (n) => setState(() => _limiteRanking = n),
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
                'Painel estratégico: SLA, criticidade, série temporal e produção por pessoa. '
                'Igual aos cartões KPI: o recorte aplicado atualiza todas as métricas abaixo.',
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
  final nf = NumberFormat('#0.0', 'pt_BR');
  Color cor(StatusLiminar s) => switch (s) {
        StatusLiminar.atrasada => const Color(0xFFC62828),
        StatusLiminar.emCumprimento => const Color(0xFF1565C0),
        StatusLiminar.aCumprir => SisLiminarTheme.primaryBlue,
        StatusLiminar.aguardandoManifestacao => SisLiminarTheme.purple,
        StatusLiminar.cumprida => SisLiminarTheme.success,
      };
  return _DashboardCard(
    title: 'Distribuição por situação processual',
    subtitle:
        'Inclui em cumprimento, percentual por status e total — mesmas cores da lista.',
    minHeight: 56,
    bodyFixedHeight: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$total liminar(es) no recorte',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Row(
            children: [
              for (final s in ordem)
                if ((m.porStatus[s] ?? 0) > 0)
                  Expanded(
                    flex: m.porStatus[s] ?? 0,
                    child: Tooltip(
                      message:
                          '${s.labelPt}: ${m.porStatus[s]} · ${nf.format(100.0 * (m.porStatus[s] ?? 0) / total)}%',
                      child: Container(
                        height: 22,
                        color: cor(s),
                      ),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 10,
          children: [
            for (final s in ordem)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: cor(s).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cor(s).withValues(alpha: 0.35)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: cor(s),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${s.labelPt}: ${m.porStatus[s] ?? 0} · ${nf.format(100.0 * (m.porStatus[s] ?? 0) / total)}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color.lerp(cor(s), Colors.black87, 0.35),
                        ),
                      ),
                    ],
                  ),
                ),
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
  int liminaresPainel,
  int liminaresAnoCompetencia,
  int alertasNaoLidos, {
  required LiminaresRepository repo,
  required String? usuarioId,
  required bool administradorVeTodasPastas,
  required List<LiminarSetor> setoresMenu,
  required SisLiminarPerfilOperador? perfilOperador,
  required Set<int>? pastasPermitidasOverrideAlertas,
  required List<int> anosDisponiveis,
  required int? anoSelecionado,
  required ValueChanged<int?> onAno,
}) {
  final theme = Theme.of(context);
  final df = DateFormat("EEEE, d 'de' MMMM 'de' yyyy", 'pt_BR');
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  df.format(agora),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: SisLiminarTheme.sidebarBg,
                  ),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$liminaresPainel',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: SisLiminarTheme.primaryBlue,
                          height: 1.05,
                          letterSpacing: -0.6,
                        ),
                      ),
                      TextSpan(
                        text:
                            ' liminar(es) nos painéis${liminaresPainel != liminaresAnoCompetencia ? ' · $liminaresAnoCompetencia no ano/competência' : ''}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$alertasNaoLidos alerta(s) não lido(s) no módulo. '
                  'Os cartões KPI filtram SLA, série temporal, pastas e rankings — '
                  'toque no mesmo cartão para limpar.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  value: anoSelecionado,
                  hint: const Text('Ano chegada'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Todos os anos'),
                    ),
                    for (final y in anosDisponiveis.reversed)
                      DropdownMenuItem<int?>(
                        value: y,
                        child: Text('$y'),
                      ),
                  ],
                  onChanged: onAno,
                ),
              ),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await repo.marcarTodosAlertasLidos(
                      usuarioId: usuarioId,
                      administradorVeTodasPastas: administradorVeTodasPastas,
                      setores: setoresMenu,
                      perfilOperador: perfilOperador,
                      pastasPermitidasOverride: pastasPermitidasOverrideAlertas,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Alertas marcados como lidos.')),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('$e')));
                  }
                },
                icon: const Icon(Icons.notifications_off_outlined, size: 18),
                label: const Text('Encerrar alertas'),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

Widget _faixaKpisSlaLeadTime(
  BuildContext context,
  LiminarStrategicSnapshot s, {
  required int? destaqueIndex,
  required ValueChanged<int> onDestaqueIndex,
}) {
  final theme = Theme.of(context);
  final nf = NumberFormat('#0.0', 'pt_BR');
  final refSla =
      'No prazo: ${s.liminaresNoPrazoSLA} / total ${s.total} · ref. meta legal 100%';
  final refLead = s.amostrasLeadTime > 0
      ? 'Média entre chegada e protocolo · n = ${s.amostrasLeadTime} cumprida(s) com datas'
      : 'Sem protocolos com datas no recorte';
  final refMit =
      'Proxy do SLA · no prazo ${s.liminaresNoPrazoSLA} de ${s.total}';
  final refInt = 'Ref. carteira: ${s.integralmenteCumpridas} de ${s.total}';
  final refPar = 'Ref. carteira: ${s.cumprimentoParcial} de ${s.total}';
  final refEm =
      'Ref. carteira: ${s.emCumprimento} de ${s.total} (${nf.format(s.pctEmCumprimento)}%)';

  return _DashboardCard(
    title: 'Painel estratégico — cumprimento e risco',
    subtitle:
        'Meta legal: 100%. Benchmark de gestão: 95–98%. '
        'SLA = cumpridas no prazo ÷ total no recorte (carteira aberta pesa no denominador). '
        'Lead time = média em dias entre chegada e protocolo. Índice de astreintes usa o SLA como proxy de mitigação financeira.',
    minHeight: 0,
    bodyFixedHeight: false,
    child: Wrap(
      spacing: 14,
      runSpacing: 12,
      children: [
        _miniKpiTile(
          theme,
          titulo: 'SLA (no prazo)',
          valor: '${nf.format(s.slaNoPrazoPct)}%',
          referencia: refSla,
          icon: Icons.timer_outlined,
          selecionado: destaqueIndex == 0,
          onTap: () => onDestaqueIndex(0),
        ),
        _miniKpiTile(
          theme,
          titulo: 'Lead time médio',
          valor: '${nf.format(s.leadTimeMedioDias)} d',
          referencia: refLead,
          icon: Icons.timeline_outlined,
          selecionado: destaqueIndex == 1,
          onTap: () => onDestaqueIndex(1),
        ),
        _miniKpiTile(
          theme,
          titulo: 'Mitigação multas (proxy)',
          valor: '${nf.format(s.indiceMitigacaoAstreintesPct)}%',
          referencia: refMit,
          icon: Icons.savings_outlined,
          selecionado: destaqueIndex == 2,
          onTap: () => onDestaqueIndex(2),
        ),
        _miniKpiTile(
          theme,
          titulo: 'Integral',
          valor: '${nf.format(s.pctIntegralmente)}%',
          referencia: refInt,
          icon: Icons.task_alt_outlined,
          selecionado: destaqueIndex == 3,
          onTap: () => onDestaqueIndex(3),
        ),
        _miniKpiTile(
          theme,
          titulo: 'Parcial',
          valor: '${nf.format(s.pctParcial)}%',
          referencia: refPar,
          icon: Icons.pie_chart_outline_outlined,
          selecionado: destaqueIndex == 4,
          onTap: () => onDestaqueIndex(4),
        ),
        _miniKpiTile(
          theme,
          titulo: 'Em cumprimento',
          valor: '${nf.format(s.pctEmCumprimento)}%',
          referencia: refEm,
          icon: Icons.play_circle_outline_rounded,
          selecionado: destaqueIndex == 5,
          onTap: () => onDestaqueIndex(5),
        ),
      ],
    ),
  );
}

Widget _miniKpiTile(
  ThemeData theme, {
  required String titulo,
  required String valor,
  required String referencia,
  required IconData icon,
  required bool selecionado,
  required VoidCallback onTap,
}) {
  final base = theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45);
  final fill = selecionado
      ? SisLiminarTheme.sidebarBg.withValues(alpha: 0.06)
      : base;
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        width: 174,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selecionado
                ? SisLiminarTheme.sidebarBg.withValues(alpha: 0.42)
                : theme.dividerColor.withValues(alpha: 0.55),
            width: selecionado ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: SisLiminarTheme.sidebarBg),
            const SizedBox(height: 6),
            Text(
              valor,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              titulo,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              referencia,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                height: 1.35,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.82),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _painelTermometrosCriticidadeResposta(
  BuildContext context,
  LiminarStrategicSnapshot s,
) {
  final theme = Theme.of(context);
  final nf = NumberFormat('#0.0', 'pt_BR');
  return _DashboardCard(
    title: 'Matriz de criticidade e tempo de resposta',
    subtitle:
        'Faixas: altíssima (100% meta), alta (98%), média (95%). Barra = realização no prazo ÷ meta da faixa.',
    minHeight: 0,
    bodyFixedHeight: false,
    child: LayoutBuilder(
      builder: (context, c) {
        final criticColumns = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in s.termosCriticidade)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _termometroLinhaCriticidade(theme, t, nf),
              ),
          ],
        );
        final slaBox = _termometroSlaGlobalResumo(theme, s.slaNoPrazoPct, nf);
        if (c.maxWidth > 920) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: criticColumns),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: slaBox),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            criticColumns,
            const SizedBox(height: 8),
            slaBox,
          ],
        );
      },
    ),
  );
}

Widget _termometroLinhaCriticidade(
    ThemeData theme, TermometroCriticidade t, NumberFormat nf) {
  final metaPct = t.meta * 100;
  final realPct = t.realizacao * 100;
  final fill = t.razaoVsMeta.clamp(0.0, 1.0);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              labelNivelCriticidade(t.nivel),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Meta ${nf.format(metaPct)}% · Real ${t.totalNoRecorte > 0 ? nf.format(realPct) : '—'}%',
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: fill,
          minHeight: 10,
          backgroundColor: Colors.grey.shade300,
          color: fill >= 0.95
              ? SisLiminarTheme.success
              : fill >= 0.85
                  ? Colors.orange.shade700
                  : Colors.red.shade700,
        ),
      ),
      Text(
        'n=${t.totalNoRecorte} · cumpridas no prazo=${t.cumpridasNoPrazo}',
        style: theme.textTheme.labelSmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    ],
  );
}

Widget _termometroSlaGlobalResumo(ThemeData theme, double slaPct, NumberFormat nf) {
  final fill = (slaPct / 100).clamp(0.0, 1.0);
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SisLiminarTheme.sidebarBg.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.35),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'SLA global (resposta no prazo)',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          '${nf.format(slaPct)}% em relação ao total exibido — referência 100%.',
          maxLines: 4,
          softWrap: true,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, height: 1.25),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: fill,
            minHeight: 14,
            backgroundColor: Colors.grey.shade300,
            color: SisLiminarTheme.primaryBlue,
          ),
        ),
      ],
    ),
  );
}

Widget _painelSerieTemporal(
  BuildContext context,
  List<PontoSerieTemporal> pontos, {
  required SerieTemporalGranularidade granularidade,
  required ValueChanged<SerieTemporalGranularidade> onGranularidade,
}) {
  final theme = Theme.of(context);
  var pts = pontos;
  if (pts.length > 48) {
    pts = pts.sublist(pts.length - 48);
  }
  if (pts.isEmpty) {
    return _DashboardCard(
      title: 'Linha do tempo — chegadas × cumprimentos',
      subtitle: 'Sem períodos no recorte atual.',
      minHeight: 72,
      bodyFixedHeight: false,
      child: Text(
        'Inclua liminares no período ou ajuste o ano de competência no topo.',
        style: theme.textTheme.bodySmall,
      ),
    );
  }
  final maxY = pts
      .map((p) => math.max(p.recebidas, p.cumpridas))
      .fold<int>(1, math.max);

  return _DashboardCard(
    title: 'Linha do tempo — chegadas × cumprimentos',
    subtitle:
        'Azul: contagens por data de chegada. Verde: por data do protocolo de cumprimento. Eixos com referência dd/MM/yyyy.',
    minHeight: 320,
    bodyFixedHeight: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final g in SerieTemporalGranularidade.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(labelGranularidadePt(g)),
                    selected: g == granularidade,
                    onSelected: (_) => onGranularidade(g),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: (pts.length - 1).toDouble(),
              minY: 0,
              maxY: maxY.toDouble() * 1.12,
              lineTouchData: LineTouchData(
                enabled: true,
                handleBuiltInTouches: true,
                touchTooltipData: LineTouchTooltipData(
                  tooltipBgColor: Colors.white,
                  tooltipRoundedRadius: 10,
                  tooltipPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  tooltipMargin: 8,
                  maxContentWidth: 260,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  tooltipBorder: BorderSide(color: Colors.grey.shade300, width: 1),
                  getTooltipItems: (List<LineBarSpot> touchedSpots) {
                    if (touchedSpots.isEmpty) return [];
                    final i = touchedSpots.first.spotIndex.clamp(0, pts.length - 1);
                    final p = pts[i];
                    return [
                      LineTooltipItem(
                        '',
                        const TextStyle(fontSize: 1, height: 0),
                        textAlign: TextAlign.left,
                        children: [
                          TextSpan(
                            text: '${p.rotulo}\n',
                            style: const TextStyle(
                              color: Color(0xFF263238),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                          const TextSpan(
                            text: 'Chegadas ',
                            style: TextStyle(
                                color: Color(0xFF546E7A), fontSize: 11.5, height: 1.35),
                          ),
                          TextSpan(
                            text: '${p.recebidas}',
                            style: const TextStyle(
                              color: SisLiminarTheme.primaryBlue,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          const TextSpan(
                            text: '\nCumprimentos ',
                            style: TextStyle(
                                color: Color(0xFF546E7A), fontSize: 11.5, height: 1.35),
                          ),
                          TextSpan(
                            text: '${p.cumpridas}',
                            style: const TextStyle(
                              color: SisLiminarTheme.success,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      for (var k = 1; k < touchedSpots.length; k++) null,
                    ];
                  },
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (v) =>
                    FlLine(color: Colors.grey.withValues(alpha: 0.2), strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 32,
                    getTitlesWidget: (v, m) => Text(
                      '${v.toInt()}',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: math.max(1, (pts.length / 7).ceilToDouble()),
                    getTitlesWidget: (v, m) {
                      final i = v.round().clamp(0, pts.length - 1);
                      final p = pts[i];
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          p.rotulo,
                          style: const TextStyle(fontSize: 9.5),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < pts.length; i++)
                      FlSpot(i.toDouble(), pts[i].recebidas.toDouble()),
                  ],
                  color: SisLiminarTheme.primaryBlue,
                  barWidth: 2.5,
                  dotData: const FlDotData(show: true),
                ),
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < pts.length; i++)
                      FlSpot(i.toDouble(), pts[i].cumpridas.toDouble()),
                  ],
                  color: SisLiminarTheme.success,
                  barWidth: 2.5,
                  dotData: const FlDotData(show: true),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            _legendaSerieCor(SisLiminarTheme.primaryBlue, 'Recebidas (chegada)'),
            _legendaSerieCor(SisLiminarTheme.success, 'Cumprimentos (protocolo)'),
          ],
        ),
      ],
    ),
  );
}

Widget _legendaSerieCor(Color c, String texto) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        texto,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

Widget _painelRankingsProducao(
  BuildContext context,
  LiminarStrategicSnapshot s, {
  required int limite,
  required ValueChanged<int> onLimite,
}) {
  final theme = Theme.of(context);
  final nf = NumberFormat('#0.0', 'pt_BR');
  List<PessoaRankingKpi> recorte(List<PessoaRankingKpi> l) {
    if (limite >= 999) return l;
    if (l.length <= limite) return l;
    return l.sublist(0, limite);
  }

  return _DashboardCard(
    title: 'Assessores, setores e administrativos',
    subtitle:
        'Produção (cumprimentos registrados), SLA próprio da carteira e lead time médio. Assessores = campo assessor jurídico; setores = setor competente; administrativos = técnico responsável.',
    minHeight: 0,
    bodyFixedHeight: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            Text('Exibir:', style: theme.textTheme.labelLarge),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 5, label: Text('Top 5')),
                ButtonSegment(value: 10, label: Text('Top 10')),
                ButtonSegment(value: 999, label: Text('Todos')),
              ],
              selected: {limite},
              onSelectionChanged: (set) => onLimite(set.first),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth > 1100) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _rankingColTable(
                        theme, 'Assessor jurídico', recorte(s.rankingAssessores), nf),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _rankingColTable(
                        theme, 'Setor competente', recorte(s.rankingSetores), nf),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _rankingColTable(theme, 'Técnico / administrativo',
                        recorte(s.rankingAdministrativos), nf),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _rankingColTable(
                    theme, 'Assessor jurídico', recorte(s.rankingAssessores), nf),
                const SizedBox(height: 14),
                _rankingColTable(
                    theme, 'Setor competente', recorte(s.rankingSetores), nf),
                const SizedBox(height: 14),
                _rankingColTable(theme, 'Técnico / administrativo',
                    recorte(s.rankingAdministrativos), nf),
              ],
            );
          },
        ),
      ],
    ),
  );
}

Widget _rankingColTable(
  ThemeData theme,
  String titulo,
  List<PessoaRankingKpi> linhas,
  NumberFormat nf,
) {
  if (linhas.isEmpty) {
    return Text('Sem dados: $titulo.', style: theme.textTheme.bodySmall);
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        titulo,
        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          horizontalMargin: 8,
          columnSpacing: 14,
          columns: const [
            DataColumn(label: Text('Nome')),
            DataColumn(label: Text('Cart.'), numeric: true),
            DataColumn(label: Text('Cumpr.'), numeric: true),
            DataColumn(label: Text('SLA%'), numeric: true),
            DataColumn(label: Text('Lead'), numeric: true),
          ],
          rows: [
            for (final r in linhas)
              DataRow(
                cells: [
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 200),
                      child: Text(
                        r.nome,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                    ),
                  ),
                  DataCell(Text('${r.volumeCarteira}')),
                  DataCell(Text('${r.cumpridas}')),
                  DataCell(Text(nf.format(r.slaNoPrazoPct))),
                  DataCell(Text(nf.format(r.leadTimeMedioDias))),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}

Widget _faixaDestaqueKpiAtivo(
  BuildContext context,
  ThemeData theme,
  DashboardKpiDestaque destaque,
) {
  if (destaque == DashboardKpiDestaque.nenhum) return const SizedBox.shrink();
  return Material(
    color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.12),
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.label_important_outline_rounded,
              color: SisLiminarTheme.sidebarBg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'KPI em evidência: ${legendaDestaqueKpi(destaque)}. '
              'Os painéis abaixo estão filtrados por este critério. '
              'Toque de novo no mesmo cartão para voltar ao panorama completo do ano.',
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
  List<TermometroPastaCumprimento> termosPastasStrategic,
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
        'Volume na competência, filas operacionais, atrasos, prioridade institucional (Secretário de Saúde MT) e novidades.',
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
                    if (i < termosPastasStrategic.length &&
                        termosPastasStrategic[i].liminaresComPasta > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Cumprimento integral nesta pasta: '
                        '${(termosPastasStrategic[i].pctCumprimentoIntegral * 100).toStringAsFixed(1)}%',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: termosPastasStrategic[i]
                              .pctCumprimentoIntegral
                              .clamp(0, 1),
                          minHeight: 7,
                          backgroundColor: cor.withValues(alpha: 0.12),
                          color: SisLiminarTheme.success,
                        ),
                      ),
                    ],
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

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({
    required this.strategic,
    required this.metrics,
    required this.alertasNaoLidos,
    required this.destaque,
    required this.totalCompetenciaAno,
    required this.totalAposFiltroKpi,
    required this.destaqueAtivo,
    required this.onAlternarDestaque,
  });

  final LiminarStrategicSnapshot strategic;
  final DashboardMetrics metrics;
  final int alertasNaoLidos;
  final DashboardKpiDestaque destaque;
  /// Quantidade com ano de competência aplicado (filtro do topo).
  final int totalCompetenciaAno;
  /// Mesma base usada nos painéis (recorte KPI em vigor).
  final int totalAposFiltroKpi;
  final bool destaqueAtivo;
  final void Function(DashboardKpiDestaque) onAlternarDestaque;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = metrics;
    final s = strategic;
    final nf = NumberFormat('#0.0', 'pt_BR');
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
      _KpiItem(
        'Cumpridas integralmente',
        '${s.integralmenteCumpridas} (${nf.format(s.pctIntegralmente)}%)',
        Icons.task_alt_outlined,
        SisLiminarTheme.success,
      ),
      _KpiItem(
        'Cumprimento parcial',
        '${s.cumprimentoParcial} (${nf.format(s.pctParcial)}%)',
        Icons.pie_chart_outline_outlined,
        SisLiminarTheme.warning,
      ),
      _KpiItem(
        'Em cumprimento',
        '${s.emCumprimento} (${nf.format(s.pctEmCumprimento)}%)',
        Icons.play_circle_outline_rounded,
        const Color(0xFF1565C0),
      ),
      _KpiItem('Em atraso', '${m.emAtraso}', Icons.gavel_rounded,
          SisLiminarTheme.danger),
      _KpiItem('Aguard. manifestação', '${m.aguardandoManifestacao}',
          Icons.trending_up_rounded, SisLiminarTheme.purple),
      _KpiItem(
        'Valor em risco · não cumpridas',
        fmt.format(m.valorEmRisco),
        Icons.attach_money_rounded,
        theme.colorScheme.onSurfaceVariant,
        rodape:
            '${m.quantidadeLiminaresCumpridas} cumprida(s) · ${fmt.format(m.valorCausaCumpridas)} em valor de causa já quitado',
      ),
      _KpiItem(
        'Prioridade Sec. Saúde (MT)',
        '${m.ativasLigadasSecretarioSaudeMt}',
        Icons.workspace_premium_rounded,
        const Color(0xFFE65100),
      ),
      _KpiItem(
        'Sobrestado (Pré)',
        '${m.sobrestadosPreliminar}',
        Icons.hourglass_empty_rounded,
        const Color(0xFF546E7A),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: SisLiminarTheme.sidebarBg.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: SisLiminarTheme.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            SisLiminarTheme.primaryBlue.withValues(alpha: 0.38),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$totalCompetenciaAno',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: SisLiminarTheme.primaryBlue,
                              height: 1.05,
                              letterSpacing: -0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Total de liminares',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (destaqueAtivo &&
                              totalAposFiltroKpi != totalCompetenciaAno) ...[
                            const SizedBox(height: 4),
                            Text(
                              '$totalAposFiltroKpi no recorte do cartão',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: SisLiminarTheme.sidebarBg,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 20,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            destaqueAtivo
                                ? 'Ano/competência mantém o total ao lado. '
                                    'SLA, série temporal, pastas e rankings usam '
                                    '$totalAposFiltroKpi liminar(es) filtrada(s) pelo cartão.'
                                : 'Base do ano/competência acima. Toque num KPI '
                                    'abaixo para filtrar painéis e gráficos ao mesmo recorte.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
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
                childAspectRatio: cross == 1 ? 2.75 : 1.88,
              ),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final it = items[i];
                final f = dashboardKpiDestaquePorIndiceCartao(i);
                final sel = destaque == f;
                final card = Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onAlternarDestaque(f),
                    splashColor: it.iconColor.withValues(alpha: 0.08),
                    highlightColor: it.iconColor.withValues(alpha: 0.04),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: sel ? it.iconColor : theme.colorScheme.outlineVariant
                              .withValues(alpha: 0.35),
                          width: sel ? 2.5 : 1,
                          strokeAlign: BorderSide.strokeAlignInside,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 6,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                                    letterSpacing: -0.5,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  it.titulo,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.95),
                                    height: 1.28,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (it.rodape != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    it.rodape!,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      height: 1.32,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
                                    ),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );

                return Tooltip(
                  message: destaqueAtivo
                      ? 'Destaque: «${it.titulo}». Toque noutro KPI para mudar o filtro ou no mesmo para limpar.'
                      : 'Filtra SLA, gráficos, pastas e rankings por este indicador. Competência do ano permanece no topo.',
                  waitDuration: const Duration(milliseconds: 400),
                  child: card,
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
  _KpiItem(
    this.titulo,
    this.valor,
    this.icon,
    this.iconColor, {
    this.rodape,
  });

  final String titulo;
  final String valor;
  final IconData icon;
  final Color iconColor;
  final String? rodape;
}
