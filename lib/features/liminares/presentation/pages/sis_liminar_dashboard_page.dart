import 'dart:convert';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../../domain/liminar_assessoramento_kpis.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_dashboard_strategic.dart';
import '../../domain/liminar_models.dart';
import '../../domain/sis_liminar_dashboard_kpis_dto.dart';
import '../../domain/sis_liminar_simulacao_perfil.dart';
import '../sis_liminar_theme.dart';

/// Azul primário do mock executivo (cartões e botões).
const Color _dashAccentBlue = Color(0xFF2563EB);

/// Cor do chip «Pasta n» no cartão de assessoramento (referência visual do mock).
Color _corChipPasta(PastaAssessoramentoRef pasta) {
  final e = pasta.enumValueOrNull;
  if (e != null) {
    return switch (e) {
      PastaAssessoramento.pasta1 => const Color(0xFFDC2626),
      PastaAssessoramento.pasta2 => const Color(0xFFEC4899),
      PastaAssessoramento.pasta3 => const Color(0xFF9333EA),
      PastaAssessoramento.pasta4 => const Color(0xFFF97316),
      PastaAssessoramento.pasta5 => const Color(0xFF7C3AED),
    };
  }
  return Color(corPrimariaHistoricoPorPastaNumero(pasta.numero));
}

double _pctCumprimentoIntegralPasta(PastaAssessoramentoKpi k) {
  final n = k.liminaresDistintas;
  if (n <= 0) return 0;
  return 100 * k.cumpridas / n;
}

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
  State<SisLiminarDashboardPage> createState() =>
      _SisLiminarDashboardPageState();
}

class _SisLiminarDashboardPageState extends State<SisLiminarDashboardPage> {
  int? _anoCompetenciaChegada;
  /// Mês exibido na linha do tempo (sempre dia 1); padrão = mês atual.
  DateTime _mesLinhaTempo = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final padH = screenW < 600 ? 14.0 : 22.0;
    final agora = DateTime.now();
    final todosRepo = widget.repo.all;
    final kpiDto = SisLiminarDashboardKpisDto.compute(
      todosRepo: todosRepo,
      anoCompetencia: _anoCompetenciaChegada,
      agora: agora,
    );
    final todosAno = kpiDto.liminaresNoRecorte;
    final strategic = kpiDto.strategic;
    final mPainel = kpiDto.metrics;
    final anosDisponiveis = kpiDto.anosDisponiveis;

    final seriePts = computeSerieTemporalDashboardMes(
      items: todosAno,
      ano: _mesLinhaTempo.year,
      mes: _mesLinhaTempo.month,
    );

    final setoresDash = widget.setoresMenu;
    final veTodasPastas = widget.acesso.veTodasAsPastas;
    final vinculoPastas = widget.acesso
        .pastasVinculoUsuario(widget.usuarioLogado?.id, setoresDash);

    late final List<Liminar> liminaresEscopoPastas;
    late final Set<String>? liminarIdsEscopoAlertasPastas;
    if (veTodasPastas) {
      liminaresEscopoPastas = todosAno;
      liminarIdsEscopoAlertasPastas = null;
    } else if (vinculoPastas.isEmpty) {
      liminaresEscopoPastas = const [];
      liminarIdsEscopoAlertasPastas = <String>{};
    } else {
      liminaresEscopoPastas = todosAno
          .where(
            (l) => pastasAssessoramentoParaLiminar(l)
                .any((p) => vinculoPastas.contains(p.numero)),
          )
          .toList();
      liminarIdsEscopoAlertasPastas = {
        for (final l in liminaresEscopoPastas)
          if (l.id.trim().isNotEmpty) l.id.trim(),
      };
    }

    final pastasOvAlertasDash =
        (!veTodasPastas && vinculoPastas.isNotEmpty) ? vinculoPastas : null;

    final kpisPastasFull = computeKpisPastasAssessoramento(
      liminares: liminaresEscopoPastas,
      alertas: widget.repo.alertas,
      liminarIdsEscopoAlertas: liminarIdsEscopoAlertasPastas,
      usuarioIdAlertas: widget.usuarioLogado?.id,
      administradorVeTodasPastasAlertas: widget.acesso.veTodasAsPastas,
      setoresAlertas: setoresDash,
      perfilOperadorAlertas: widget.acesso.perfilOperador,
      pastasPermitidasOverrideAlertas: pastasOvAlertasDash,
      referenciaStatus: agora,
    );
    final kpisPastasDashboard = veTodasPastas
        ? kpisPastasFull
        : kpisPastasFull
            .where((k) => vinculoPastas.contains(k.pasta.numero))
            .toList();

    final total = kpiDto.totalNoRecorte;
    final cumpridas = kpiDto.cumpridas;
    final atrasadas = kpiDto.atrasadas;
    final emCump = strategic.emCumprimento;

    final pct = NumberFormat('#0.0', 'pt_BR');
    final nfMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');

    return ColoredBox(
      color: const Color(0xFFF3F4F6),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padH, 18, padH, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _cabecalhoVisaoGeral(
                  context,
                  agora,
                  anosDisponiveis: anosDisponiveis,
                  anoSelecionado: _anoCompetenciaChegada,
                  onAno: (a) => setState(() => _anoCompetenciaChegada = a),
                  onCopiarJsonKpis: () async {
                    final json = const JsonEncoder.withIndent('  ')
                        .convert(kpiDto.toJson());
                    await Clipboard.setData(ClipboardData(text: json));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('KPIs do dashboard copiados (JSON).'),
                      ),
                    );
                  },
                ),
                if (widget.usuarioLogado?.sisLiminarAltaGestaoModulo == true ||
                    widget.acesso.simulacaoAtiva ==
                        SisLiminarSimulacaoPerfil.altaGestao) ...[
                  const SizedBox(height: 14),
                  _faixaVisaoExecutiva(context),
                ],
                if (widget.acesso.somenteLeitura) ...[
                  const SizedBox(height: 12),
                  _faixaSomenteLeitura(context),
                ],
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, c) {
                    final cross = c.maxWidth > 1100
                        ? 4
                        : c.maxWidth > 720
                            ? 2
                            : 1;
                    const gap = 14.0;
                    final cards = [
                      _kpiCardModerno(
                        theme,
                        titulo: 'Total de liminares',
                        valor: '$total',
                        subtitulo: 'No recorte atual',
                        icone: Icons.description_outlined,
                        corIcone: _dashAccentBlue,
                        fundoIcone: _dashAccentBlue.withValues(alpha: 0.12),
                      ),
                      _kpiCardModerno(
                        theme,
                        titulo: 'Cumpridas',
                        valor: '$cumpridas',
                        icone: Icons.check_circle_outline_rounded,
                        corIcone: const Color(0xFF059669),
                        fundoIcone:
                            const Color(0xFF059669).withValues(alpha: 0.12),
                      ),
                      _kpiCardModerno(
                        theme,
                        titulo: 'Atrasadas',
                        valor: '$atrasadas',
                        icone: Icons.cancel_outlined,
                        corIcone: const Color(0xFFDC2626),
                        fundoIcone:
                            const Color(0xFFDC2626).withValues(alpha: 0.12),
                      ),
                      _kpiCardModerno(
                        theme,
                        titulo: 'Em cumprimento',
                        valor: '$emCump',
                        tendencia: 'Carteira ativa operacional',
                        icone: Icons.schedule_rounded,
                        corIcone: const Color(0xFF0891B2),
                        fundoIcone:
                            const Color(0xFF0891B2).withValues(alpha: 0.12),
                      ),
                    ];
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (var i = 0; i < cards.length; i++)
                          SizedBox(
                            width: cross == 4
                                ? (c.maxWidth - gap * 3) / 4
                                : cross == 2
                                    ? (c.maxWidth - gap) / 2
                                    : c.maxWidth,
                            child: cards[i],
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, c) {
                    final cross2 = c.maxWidth > 1100
                        ? 4
                        : c.maxWidth > 720
                            ? 2
                            : 1;
                    const gap2 = 14.0;
                    final blocosValorStatus = [
                      _blocoMetricaIconeTexto(
                        theme,
                        icone: Icons.pie_chart_outline_rounded,
                        corIcone: const Color(0xFFD97706),
                        fundoIcone: const Color(0xFFFFF7ED),
                        valorPrincipal:
                            '${strategic.cumprimentoParcial} (${pct.format(strategic.pctParcial)}%)',
                        linha2: 'Cumprimento parcial',
                        tooltip:
                            'Liminares com cumprimento parcial: ao menos uma pasta cumprida e outras pendentes.',
                      ),
                      _blocoMetricaIconeTexto(
                        theme,
                        icone: Icons.hourglass_empty_rounded,
                        corIcone: const Color(0xFF455A64),
                        fundoIcone: const Color(0xFFE9EDF2),
                        valorPrincipal: '${mPainel.sobrestadosPreliminar}',
                        linha2: 'Sobrestado (Pré)',
                        tooltip:
                            'Cadastros em fluxo preliminar / sobrestado até existir decisão com prazo.',
                      ),
                      _blocoMetricaIconeTexto(
                        theme,
                        icone: Icons.workspace_premium_rounded,
                        corIcone: const Color(0xFFF97316),
                        fundoIcone: const Color(0xFFFFF4E6),
                        valorPrincipal:
                            '${mPainel.ativasLigadasSecretarioSaudeMt}',
                        linha2: 'Prioridade Sec. Saúde (MT)',
                        tooltip:
                            'Liminares ativas com marcação de ligação direta ao Secretário de Saúde de MT.',
                      ),
                    ];
                    final nBlocos = blocosValorStatus.length;
                    return Wrap(
                      spacing: gap2,
                      runSpacing: gap2,
                      children: [
                        for (var i = 0; i < blocosValorStatus.length; i++)
                          SizedBox(
                            width: cross2 == 4
                                ? (c.maxWidth - gap2 * (nBlocos - 1)) /
                                    nBlocos
                                : cross2 == 2
                                    ? (c.maxWidth - gap2) / 2
                                    : c.maxWidth,
                            child: blocosValorStatus[i],
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                _cartaoDistribuicaoProcessual(theme, mPainel),
                const SizedBox(height: 18),
                _cartaoSlaEValoresCausa(
                  theme,
                  mPainel,
                  strategic.slaNoPrazoPct,
                  pct,
                  nfMoeda,
                ),
                const SizedBox(height: 18),
                _secaoAssessoramentoPorPasta(theme, kpisPastasDashboard, setoresDash),
                const SizedBox(height: 18),
                _cartaoLinhaDoTempo(
                  context,
                  seriePts,
                  temLiminaresNoRecorte: todosAno.isNotEmpty,
                  mesVisivel: _mesLinhaTempo,
                  onMesAnterior: () => setState(() {
                    _mesLinhaTempo =
                        DateTime(_mesLinhaTempo.year, _mesLinhaTempo.month - 1);
                  }),
                  onMesProximo: () => setState(() {
                    _mesLinhaTempo =
                        DateTime(_mesLinhaTempo.year, _mesLinhaTempo.month + 1);
                  }),
                  onIrMesAtual: () => setState(() {
                    final n = DateTime.now();
                    _mesLinhaTempo = DateTime(n.year, n.month);
                  }),
                  onEscolherMes: () async {
                    final n = DateTime.now();
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _mesLinhaTempo,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(n.year + 2, 12, 31),
                      locale: const Locale('pt', 'BR'),
                    );
                    if (d != null && context.mounted) {
                      setState(
                        () => _mesLinhaTempo = DateTime(d.year, d.month),
                      );
                    }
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

// --- Cabeçalho ---

Widget _cabecalhoVisaoGeral(
  BuildContext context,
  DateTime agora, {
  required List<int> anosDisponiveis,
  required int? anoSelecionado,
  required ValueChanged<int?> onAno,
  VoidCallback? onCopiarJsonKpis,
}) {
  final theme = Theme.of(context);
  final dfData = DateFormat("EEEE, d 'de' MMMM 'de' yyyy", 'pt_BR');
  final narrow = MediaQuery.sizeOf(context).width < 560;

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        dfData.format(agora),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 10),
      if (narrow) ...[
        Text(
          'Visão geral do sistema',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
            color: const Color(0xFF1E293B),
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int?>(
          key: ValueKey(anoSelecionado),
          initialValue: anoSelecionado,
          decoration: InputDecoration(
            labelText: 'Ano de chegada',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: [
            const DropdownMenuItem<int?>(
                value: null, child: Text('Todos os anos')),
            for (final y in anosDisponiveis.reversed)
              DropdownMenuItem<int?>(value: y, child: Text('$y')),
          ],
          onChanged: onAno,
        ),
        if (onCopiarJsonKpis != null) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onCopiarJsonKpis,
              icon: const Icon(Icons.copy_all_outlined, size: 20),
              label: const Text('Copiar KPIs (JSON)'),
            ),
          ),
        ],
      ] else
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Visão geral do sistema',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF1E293B),
                      letterSpacing: -0.8,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'SisLiminar · Controle judicial',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            DropdownButtonHideUnderline(
              child: DropdownButton<int?>(
                value: anoSelecionado,
                hint: const Text('Ano chegada'),
                items: [
                  const DropdownMenuItem<int?>(
                      value: null, child: Text('Todos os anos')),
                  for (final y in anosDisponiveis.reversed)
                    DropdownMenuItem<int?>(value: y, child: Text('$y')),
                ],
                onChanged: onAno,
              ),
            ),
            if (onCopiarJsonKpis != null)
              IconButton(
                tooltip: 'Copiar KPIs do dashboard (JSON)',
                onPressed: onCopiarJsonKpis,
                icon: const Icon(Icons.copy_all_outlined),
              ),
          ],
        ),
    ],
  );
}

// --- KPI ---

/// Cartão compacto com ícone à esquerda e valor + legendas (valor em risco, parcial, pré, Sec. Saúde).
Widget _blocoMetricaIconeTexto(
  ThemeData theme, {
  required IconData icone,
  required Color corIcone,
  required Color fundoIcone,
  required String valorPrincipal,
  required String linha2,
  String? linha3,
  String? tooltip,
}) {
  final content = Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: Colors.grey.shade300),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: fundoIcone,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icone, color: corIcone, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  valorPrincipal,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  linha2,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                if (linha3 != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    linha3,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );

  final t = tooltip?.trim();
  if (t != null && t.isNotEmpty) {
    return Tooltip(
      message: t,
      waitDuration: const Duration(milliseconds: 350),
      child: content,
    );
  }
  return content;
}

Widget _kpiCardModerno(
  ThemeData theme, {
  required String titulo,
  required String valor,
  String? subtitulo,
  String? tendencia,
  bool? tendenciaPositiva,
  required IconData icone,
  required Color corIcone,
  required Color fundoIcone,
}) {
  Color? corTrend;
  if (tendencia != null && tendenciaPositiva != null) {
    corTrend =
        tendenciaPositiva ? const Color(0xFF059669) : const Color(0xFFDC2626);
  }
  return Material(
    color: Colors.white,
    elevation: 0,
    shadowColor: Colors.black26,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Colors.grey.shade200),
    ),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF334155),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: fundoIcone,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icone, color: corIcone, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            valor,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF0F172A),
              letterSpacing: -1,
            ),
          ),
          if (subtitulo != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitulo,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (tendencia != null) ...[
            SizedBox(height: subtitulo != null ? 10 : 4),
            Text(
              tendencia,
              style: theme.textTheme.labelLarge?.copyWith(
                color: corTrend ?? theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

// --- Distribuição ---

Widget _cartaoDistribuicaoProcessual(ThemeData theme, DashboardMetrics m) {
  final ordem = [
    StatusLiminar.atrasada,
    StatusLiminar.emCumprimentoParcial,
    StatusLiminar.emCumprimento,
    StatusLiminar.aCumprir,
    StatusLiminar.aguardandoManifestacao,
    StatusLiminar.cumprida,
  ];
  var total = 0;
  for (final s in ordem) {
    total += m.porStatus[s] ?? 0;
  }
  final nf = NumberFormat('#0.0', 'pt_BR');
  Color cor(StatusLiminar s) => switch (s) {
        StatusLiminar.atrasada => const Color(0xFFC62828),
        StatusLiminar.emCumprimentoParcial => const Color(0xFFEF6C00),
        StatusLiminar.emCumprimento => const Color(0xFF1565C0),
        StatusLiminar.aCumprir => _dashAccentBlue,
        StatusLiminar.aguardandoManifestacao => SisLiminarTheme.purple,
        StatusLiminar.cumprida => const Color(0xFF059669),
      };

  return Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Colors.grey.shade200),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Distribuição por situação processual',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            total > 0
                ? '$total liminar(es) no recorte'
                : 'Sem dados no recorte',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (total > 0) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 26,
                child: Row(
                  children: [
                    for (final s in ordem)
                      if ((m.porStatus[s] ?? 0) > 0)
                        Expanded(
                          flex: m.porStatus[s] ?? 0,
                          child: Tooltip(
                            message:
                                '${s.labelPt}: ${m.porStatus[s]} · ${nf.format(100.0 * (m.porStatus[s] ?? 0) / total)}%',
                            child: Container(color: cor(s)),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final s in ordem)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: cor(s), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${s.labelPt}: ${m.porStatus[s] ?? 0} · ${nf.format(100.0 * (m.porStatus[s] ?? 0) / total)}%',
                        style: theme.textTheme.labelMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

// --- Assessoramento por pasta ---

Widget _secaoAssessoramentoPorPasta(
  ThemeData theme,
  List<PastaAssessoramentoKpi> kpis,
  List<LiminarSetor> setores,
) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Assessoramento por pasta',
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w900,
          color: const Color(0xFF0F172A),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'Inclui em cumprimento, itens em vencimento, alertas, prioridade institucional '
        '(liberação de leito MTI) e novidades.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
      ),
      const SizedBox(height: 14),
      if (kpis.isEmpty)
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'Nenhuma pasta de assessoramento disponível para o seu perfil neste recorte.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        )
      else
        LayoutBuilder(
          builder: (context, c) {
            const gap = 12.0;
            final narrow = c.maxWidth < 720;
            if (narrow) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < kpis.length; i++) ...[
                      if (i > 0) const SizedBox(width: gap),
                      SizedBox(
                        width: math.min(268.0, c.maxWidth - 8),
                        child: _cartaoPastaAssessoramento(theme, kpis[i], setores),
                      ),
                    ],
                  ],
                ),
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < kpis.length; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(child: _cartaoPastaAssessoramento(theme, kpis[i], setores)),
                ],
              ],
            );
          },
        ),
    ],
  );
}

Widget _cartaoPastaAssessoramento(
  ThemeData theme,
  PastaAssessoramentoKpi kpi,
  List<LiminarSetor> setores,
) {
  final nf = NumberFormat('#0.0', 'pt_BR');
  final pct = _pctCumprimentoIntegralPasta(kpi).clamp(0, 100);
  final chipBg = _corChipPasta(kpi.pasta);

  return Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: Colors.grey.shade300),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                kpi.pasta.tipoBadge,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            kpi.pasta.tituloParaExibicao(setores),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Cumprimento integral nesta pasta:',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${nf.format(pct)}%',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF059669),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: kpi.liminaresDistintas > 0 ? pct / 100 : 0,
              minHeight: 7,
              backgroundColor: Colors.grey.shade200,
              color: const Color(0xFF059669),
            ),
          ),
          const SizedBox(height: 14),
          _linhaMetricaPasta(
            theme,
            Icons.description_outlined,
            const Color(0xFF64748B),
            kpi.emAberto,
            'Em dever (cumprir, encaminhar, entregar e manifestações)',
          ),
          const SizedBox(height: 10),
          _linhaMetricaPasta(
            theme,
            Icons.notifications_none_rounded,
            const Color(0xFFF97316),
            kpi.alertasNaoLidosDestaPasta,
            'Em alerta (perto do vencimento)',
          ),
          const SizedBox(height: 10),
          _linhaMetricaPasta(
            theme,
            Icons.warning_amber_rounded,
            const Color(0xFFDC2626),
            kpi.prioridadeSecretarioSaudeMt,
            'Prioridade máx. (ligação Sec. Saúde MTI)',
          ),
          const SizedBox(height: 10),
          _linhaMetricaPasta(
            theme,
            Icons.history_rounded,
            const Color(0xFF0891B2),
            kpi.novasUltimos30Dias,
            'Novas cadências nos últimos 30 dias',
          ),
        ],
      ),
    ),
  );
}

Widget _linhaMetricaPasta(
  ThemeData theme,
  IconData icon,
  Color iconColor,
  int valor,
  String descricao,
) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 20, color: iconColor),
      const SizedBox(width: 10),
      Expanded(
        child: Text.rich(
          TextSpan(
            style: theme.textTheme.bodySmall?.copyWith(
              height: 1.35,
              color: const Color(0xFF334155),
              fontWeight: FontWeight.w600,
            ),
            children: [
              TextSpan(
                text: '$valor ',
                style: const TextStyle(
                    fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
              ),
              TextSpan(text: descricao),
            ],
          ),
        ),
      ),
    ],
  );
}

// --- SLA global + valores da causa ---

Widget _cartaoSlaEValoresCausa(
  ThemeData theme,
  DashboardMetrics m,
  double slaPct,
  NumberFormat nfPct,
  NumberFormat nfMoeda,
) {
  final fill = (slaPct / 100).clamp(0.0, 1.0);
  final totalValor = m.valorCausaTotalRecorte;
  final nRecorte = m.totalAtivas + m.quantidadeLiminaresCumpridas;

  const ordemAberto = [
    StatusLiminar.atrasada,
    StatusLiminar.emCumprimentoParcial,
    StatusLiminar.emCumprimento,
    StatusLiminar.aCumprir,
    StatusLiminar.aguardandoManifestacao,
  ];

  Color corStatus(StatusLiminar s) => switch (s) {
        StatusLiminar.atrasada => const Color(0xFFC62828),
        StatusLiminar.emCumprimentoParcial => const Color(0xFFEF6C00),
        StatusLiminar.emCumprimento => const Color(0xFF1565C0),
        StatusLiminar.aCumprir => _dashAccentBlue,
        StatusLiminar.aguardandoManifestacao => SisLiminarTheme.purple,
        StatusLiminar.cumprida => const Color(0xFF059669),
      };

  const corForaPrazo = Color(0xFFEA580C);
  const corNoPrazo = Color(0xFF059669);

  final segmentos = <({String label, double valor, Color color})>[
    for (final s in ordemAberto)
      (
        label: s.labelPt,
        valor: m.valorCausaPorStatusAberto[s] ?? 0,
        color: corStatus(s),
      ),
    (
      label: 'Cumprida fora do prazo',
      valor: m.valorCausaCumpridasForaPrazo,
      color: corForaPrazo,
    ),
    (
      label: 'Cumprida no prazo',
      valor: m.valorCausaCumpridasNoPrazo,
      color: corNoPrazo,
    ),
  ];

  return Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Colors.grey.shade200),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.track_changes_rounded,
                  color: Colors.orange.shade800,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SLA global (resposta no prazo)',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Em relação a $nRecorte liminar(es) no recorte — referência 100%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${nfPct.format(slaPct)}%',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF2563EB),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: LinearProgressIndicator(
              value: fill,
              minHeight: 10,
              backgroundColor: Colors.grey.shade200,
              color: Colors.orange.shade700,
            ),
          ),
          Divider(height: 36, thickness: 1, color: Colors.grey.shade200),
          Text(
            'Valores da causa no recorte',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            totalValor > 0
                ? '$nRecorte liminar(es) · ${nfMoeda.format(totalValor)} somados no valor da causa'
                : 'Sem valores de causa informados neste recorte',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            nfMoeda.format(totalValor),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: const Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Valor total (carteira em litígio + quitado)',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${nfMoeda.format(m.valorEmRisco)} em carteira (não cumpridas) · '
            '${nfMoeda.format(m.valorCausaCumpridas)} já quitado (cumpridas) · '
            '${m.quantidadeLiminaresCumpridas} cumprida(s)',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          if (totalValor > 0) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 26,
                child: Row(
                  children: [
                    for (final seg in segmentos)
                      if (seg.valor > 0)
                        Expanded(
                          flex: math.max(
                            1,
                            (seg.valor / totalValor * 100000).round(),
                          ),
                          child: Tooltip(
                            message:
                                '${seg.label}: ${nfMoeda.format(seg.valor)} · ${nfPct.format(100 * seg.valor / totalValor)}%',
                            child: Container(color: seg.color),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final seg in segmentos)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: seg.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${seg.label}: ${nfMoeda.format(seg.valor)} · ${nfPct.format(100 * seg.valor / totalValor)}%',
                        style: theme.textTheme.labelMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

// --- Linha do tempo (mensal: um ponto por dia) ---

Widget _cartaoLinhaDoTempo(
  BuildContext context,
  List<DashboardLinhaTempoPonto> pontosBrutos, {
  required bool temLiminaresNoRecorte,
  required DateTime mesVisivel,
  required VoidCallback onMesAnterior,
  required VoidCallback onMesProximo,
  required VoidCallback onIrMesAtual,
  required Future<void> Function() onEscolherMes,
}) {
  final theme = Theme.of(context);
  final pts = pontosBrutos;
  final tituloMes =
      toBeginningOfSentenceCase(DateFormat('MMMM yyyy', 'pt_BR').format(mesVisivel));
  final agora = DateTime.now();
  final mesCorrente =
      mesVisivel.year == agora.year && mesVisivel.month == agora.month;

  if (pts.isEmpty) {
    final msg = !temLiminaresNoRecorte
        ? 'Sem dados para montar a linha do tempo. Ajuste o filtro de ano de chegada ou aguarde cadastros.'
        : 'Sem dados para montar a linha do tempo.';
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          msg,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }

  final maxY = pts
      .map((p) => math.max(
            p.cumpridasNoPeriodo,
            math.max(p.atrasadasSaldoFim, p.emCumprimentoSaldoFim),
          ))
      .fold<int>(1, math.max);

  const cCump = Color(0xFF059669);
  const cAtras = Color(0xFFDC2626);
  const cEm = Color(0xFF1565C0);

  List<FlSpot> spotsReaisY(double Function(DashboardLinhaTempoPonto) y) => [
        for (var i = 0; i < pts.length; i++)
          if (!pts[i].projecao) FlSpot(i.toDouble(), y(pts[i])),
      ];

  List<FlSpot> spotsProjY(double Function(DashboardLinhaTempoPonto) y) {
    var firstP = -1;
    for (var i = 0; i < pts.length; i++) {
      if (pts[i].projecao) {
        firstP = i;
        break;
      }
    }
    if (firstP < 0) return [];
    return [
      if (firstP > 0) FlSpot((firstP - 1).toDouble(), y(pts[firstP - 1])),
      for (var i = firstP; i < pts.length; i++) FlSpot(i.toDouble(), y(pts[i])),
    ];
  }

  FlDotData dotData(Color lineColor, {bool show = true}) => FlDotData(
        show: show,
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 2.4,
          color: lineColor,
          strokeWidth: 0,
        ),
      );

  LineChartBarData barCumpridas() {
    return LineChartBarData(
      spots: [
        for (var i = 0; i < pts.length; i++)
          FlSpot(i.toDouble(), pts[i].cumpridasNoPeriodo.toDouble()),
      ],
      color: cCump,
      barWidth: 1.25,
      isCurved: true,
      curveSmoothness: 0.12,
      preventCurveOverShooting: true,
      dotData: dotData(cCump),
      belowBarData: BarAreaData(
        show: true,
        color: cCump.withValues(alpha: 0.1),
        applyCutOffY: true,
        cutOffY: 0,
      ),
    );
  }

  LineChartBarData barSaldo({
    required List<FlSpot> spots,
    required Color color,
    required bool projection,
  }) {
    return LineChartBarData(
      spots: spots,
      color: projection ? color.withValues(alpha: 0.65) : color,
      barWidth: projection ? 1.1 : 1.25,
      dashArray: projection ? const [6, 5] : null,
      isCurved: true,
      curveSmoothness: 0.12,
      preventCurveOverShooting: true,
      dotData: dotData(color, show: !projection),
      belowBarData: BarAreaData(
        show: !projection,
        color: color.withValues(alpha: projection ? 0.04 : 0.1),
        applyCutOffY: true,
        cutOffY: 0,
      ),
    );
  }

  final intervaloEixoX =
      pts.length > 22 ? 2.0 : (pts.length > 14 ? 2.0 : 1.0);

  final atrR = spotsReaisY((p) => p.atrasadasSaldoFim.toDouble());
  final atrP = spotsProjY((p) => p.atrasadasSaldoFim.toDouble());
  final emR = spotsReaisY((p) => p.emCumprimentoSaldoFim.toDouble());
  final emP = spotsProjY((p) => p.emCumprimentoSaldoFim.toDouble());

  final lineBars = <LineChartBarData>[
    barCumpridas(),
    if (atrR.isNotEmpty) barSaldo(spots: atrR, color: cAtras, projection: false),
    if (atrP.isNotEmpty) barSaldo(spots: atrP, color: cAtras, projection: true),
    if (emR.isNotEmpty) barSaldo(spots: emR, color: cEm, projection: false),
    if (emP.isNotEmpty) barSaldo(spots: emP, color: cEm, projection: true),
  ];

  final chart = LineChart(
    LineChartData(
      minX: 0,
      maxX: (pts.length - 1).toDouble(),
      minY: 0,
      maxY: maxY * 1.12,
      extraLinesData: ExtraLinesData(
        verticalLines: [
          if (mesCorrente)
            VerticalLine(
              x: (agora.day - 1).toDouble(),
              color: const Color(0xFF64748B),
              strokeWidth: 1.4,
              dashArray: const [4, 4],
            ),
        ],
      ),
      lineTouchData: LineTouchData(
        enabled: true,
        touchSpotThreshold: 48,
        mouseCursorResolver: (event, response) {
          final spots = response?.lineBarSpots;
          if (spots != null && spots.isNotEmpty) {
            return SystemMouseCursors.click;
          }
          return MouseCursor.defer;
        },
        touchTooltipData: LineTouchTooltipData(
          tooltipBgColor: Colors.white,
          tooltipRoundedRadius: 12,
          tooltipPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          tooltipMargin: 10,
          tooltipBorder: BorderSide(color: Colors.grey.shade300),
          maxContentWidth: 280,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          showOnTopOfTheChartBoxArea: false,
          getTooltipItems: (touchedSpots) {
            if (touchedSpots.isEmpty) return [];
            // Várias séries têm listas de spots de tamanhos diferentes: [spotIndex]
            // é posição *dentro da linha*, não o dia no eixo X. Usar sempre [x].
            final xs = [for (final t in touchedSpots) t.x];
            final xMed =
                xs.fold<double>(0, (s, x) => s + x) / xs.length;
            final i = xMed.round().clamp(0, pts.length - 1);
            final p = pts[i];
            final rot = toBeginningOfSentenceCase(
              DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(p.inicio),
            );
            final item = LineTooltipItem(
              rot,
              const TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w800,
                fontSize: 12,
                height: 1.35,
              ),
              textAlign: TextAlign.left,
              children: [
                const TextSpan(text: '\n'),
                const TextSpan(
                    text: 'Cumpridas: ', style: TextStyle(fontSize: 11)),
                TextSpan(
                  text: '${p.cumpridasNoPeriodo}\n',
                  style: const TextStyle(
                    color: cCump,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const TextSpan(
                    text: 'Atrasadas: ', style: TextStyle(fontSize: 11)),
                TextSpan(
                  text: '${p.atrasadasSaldoFim}',
                  style: TextStyle(
                    color: cAtras,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    fontStyle:
                        p.projecao ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
                TextSpan(
                  text: p.projecao ? ' (projeção)\n' : '\n',
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const TextSpan(
                    text: 'Em cumprimento: ',
                    style: TextStyle(fontSize: 11)),
                TextSpan(
                  text: '${p.emCumprimentoSaldoFim}',
                  style: TextStyle(
                    color: cEm,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    fontStyle:
                        p.projecao ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
                TextSpan(
                  text: p.projecao ? ' (projeção)' : '',
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (p.projecao)
                  const TextSpan(
                    text:
                        '\nProjeção pela tendência dos dias já registrados (MMQ) — indicativo.',
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.45,
                      color: Color(0xFF64748B),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            );
            return List<LineTooltipItem?>.generate(
              touchedSpots.length,
              (idx) => idx == 0 ? item : null,
            );
          },
        ),
      ),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        getDrawingHorizontalLine: (v) => FlLine(
            color: Colors.grey.withValues(alpha: 0.22), strokeWidth: 1),
      ),
      titlesData: FlTitlesData(
        topTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 38,
            getTitlesWidget: (v, m) => Text(
              '${v.toInt()}',
              style: const TextStyle(fontSize: 10),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: intervaloEixoX,
            reservedSize: mesCorrente ? 34 : 30,
            getTitlesWidget: (v, m) {
              final i = v.round().clamp(0, pts.length - 1);
              final diaNum = pts[i].inicio.day;
              final rotuloHoje =
                  mesCorrente && diaNum == agora.day;
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: rotuloHoje
                    ? Text.rich(
                        TextSpan(
                          style: const TextStyle(
                            fontSize: 9.5,
                            height: 1.15,
                          ),
                          children: [
                            TextSpan(
                              text: '$diaNum',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Colors.grey.shade800,
                              ),
                            ),
                            TextSpan(
                              text: ' · ',
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 8.5,
                              ),
                            ),
                            const TextSpan(
                              text: 'hoje',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 8.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                      )
                    : Text(
                        diaNum.toString(),
                        style: const TextStyle(fontSize: 9.5),
                        maxLines: 1,
                      ),
              );
            },
          ),
        ),
      ),
      borderData: FlBorderData(show: false),
      lineBarsData: lineBars,
    ),
  );

  return Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Colors.grey.shade200),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Linha do tempo — progresso × cumprimento',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            mesCorrente
                ? 'Eixo com todos os dias do mês. Linha contínua: saldos reais; tracejado: projeção pela tendência (MMQ) dos pontos já registados; linha vertical tracejada: hoje.'
                : 'Cada ponto é um dia do mês; contínuo = real; tracejado = projeção pela tendência dos registos do mês atual.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton(
                tooltip: 'Mês anterior',
                onPressed: onMesAnterior,
                icon: const Icon(Icons.chevron_left_rounded),
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onEscolherMes(),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      tituloMes,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Próximo mês',
                onPressed: onMesProximo,
                icon: const Icon(Icons.chevron_right_rounded),
                visualDensity: VisualDensity.compact,
              ),
              TextButton(
                onPressed: onIrMesAtual,
                child: const Text('Mês atual'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Dias do mês · arraste no gráfico para mudar o mês',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 300,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragEnd: (details) {
                final v = details.primaryVelocity ?? 0;
                if (v < -180) {
                  onMesProximo();
                } else if (v > 180) {
                  onMesAnterior();
                }
              },
              child: chart,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Eixo horizontal: dia (1…${pts.length})',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 8,
            children: [
              _legendaLinha(
                cCump,
                'Cumpridas (protocolos no dia)',
              ),
              _legendaLinha(
                cAtras,
                'Atrasadas (saldo ao fim do dia)',
              ),
              _legendaLinha(
                cEm,
                'Em cumprimento (saldo ao fim do dia)',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _legendaLinha(Color c, String texto) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(texto,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
    ],
  );
}

// --- Faixas condicionais ---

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
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: SisLiminarTheme.sidebarBg.withValues(alpha: 0.2),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Row(
      children: [
        Icon(Icons.insights_rounded,
            color: Colors.white.withValues(alpha: 0.95), size: 30),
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
                'Indicadores consolidados do recorte filtrado pelo ano de chegada.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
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
    borderRadius: BorderRadius.circular(12),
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
