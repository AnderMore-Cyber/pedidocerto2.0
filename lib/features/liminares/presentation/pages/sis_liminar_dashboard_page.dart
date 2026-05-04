import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../../domain/liminar_assessoramento_kpis.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_dashboard_metrics.dart';
import '../../domain/liminar_dashboard_strategic.dart';
import '../../domain/liminar_models.dart';
import '../../domain/sis_liminar_simulacao_perfil.dart';
import '../sis_liminar_theme.dart';

/// Azul primário do mock executivo (cartões e botões).
const Color _dashAccentBlue = Color(0xFF2563EB);

/// Cor do chip «Pasta n» no cartão de assessoramento (referência visual do mock).
Color _corChipPasta(PastaAssessoramento pasta) => switch (pasta) {
      PastaAssessoramento.pasta1 => const Color(0xFFDC2626),
      PastaAssessoramento.pasta2 => const Color(0xFFEC4899),
      PastaAssessoramento.pasta3 => const Color(0xFF9333EA),
      PastaAssessoramento.pasta4 => const Color(0xFFF97316),
      PastaAssessoramento.pasta5 => const Color(0xFF7C3AED),
    };

double _pctCumprimentoIntegralPasta(PastaAssessoramentoKpi k) {
  final n = k.liminaresDistintas;
  if (n <= 0) return 0;
  return 100 * k.cumpridas / n;
}

DateTime _diaSomente(DateTime d) => DateTime(d.year, d.month, d.day);

bool _carteiraAbertaNoFim(Liminar l, DateTime diaFim) {
  if (_diaSomente(l.dataRecebimento).isAfter(_diaSomente(diaFim))) return false;
  final dc = l.dataProtocoloCumprimento;
  if (dc != null && !_diaSomente(dc).isAfter(_diaSomente(diaFim))) return false;
  return true;
}

bool _emAtrasoNoFim(Liminar l, DateTime diaRef) {
  if (!_carteiraAbertaNoFim(l, diaRef)) return false;
  final pf = l.prazoFinal;
  if (pf == null) return false;
  final fimPrazo = DateTime(pf.year, pf.month, pf.day, 23, 59, 59);
  return diaRef.isAfter(fimPrazo);
}

int _contagemEntradasNoMes(List<Liminar> items, int ano, int mes) =>
    items.where((l) => l.dataRecebimento.year == ano && l.dataRecebimento.month == mes).length;

int _contagemProtocolosNoMes(List<Liminar> items, int ano, int mes) => items
    .where((l) {
      final dc = l.dataProtocoloCumprimento;
      return dc != null && dc.year == ano && dc.month == mes;
    })
    .length;

double _pctVariacao(int atual, int anterior) {
  if (anterior <= 0) return atual > 0 ? 100 : 0;
  return 100 * (atual - anterior) / anterior;
}

DateTime _ultimoDiaMes(int ano, int mes) => DateTime(ano, mes + 1, 0);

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
  int? _anoCompetenciaChegada;
  SerieTemporalGranularidade _granularidadeSerie = SerieTemporalGranularidade.semana;

  Future<void> _exportarRelatorioResumo(
    BuildContext context,
    LiminarStrategicSnapshot strategic,
    DashboardMetrics m,
    int totalRecorte,
  ) async {
    final nf = NumberFormat('#0.0', 'pt_BR');
    final df = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(level: 0, text: 'SisLiminar — relatório do dashboard'),
          pw.Text('Gerado em ${df.format(DateTime.now())}', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.SizedBox(height: 12),
          pw.Text('Total no recorte: $totalRecorte'),
          pw.Text('Cumpridas (status): ${m.porStatus[StatusLiminar.cumprida] ?? 0}'),
          pw.Text('Em atraso (carteira): ${m.emAtraso}'),
          pw.Text('Em cumprimento: ${strategic.emCumprimento}'),
          pw.SizedBox(height: 8),
          pw.Text('SLA global (no prazo): ${nf.format(strategic.slaNoPrazoPct)}%'),
          pw.Text('Lead time médio: ${nf.format(strategic.leadTimeMedioDias)} dias'),
        ],
      ),
    );
    try {
      await Printing.sharePdf(bytes: await doc.save(), filename: 'sisliminar_dashboard.pdf');
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Exportação: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final padH = screenW < 600 ? 14.0 : 22.0;
    final agora = DateTime.now();
    final todosRepo = widget.repo.all;
    final todosAno = filtrarAnoCompetenciaChegada(todosRepo, _anoCompetenciaChegada);

    final strategic = computeStrategicSnapshot(todosAno);
    final mPainel = computeDashboardMetrics(todosAno, agora);
    final seriePts = computeSerieTemporalDashboardLinhas(
      items: todosAno,
      granularidade: _granularidadeSerie,
    );

    final setoresDash = widget.setoresMenu;
    final veTodasPastas = widget.acesso.veTodasAsPastas;
    final vinculoPastas =
        widget.acesso.pastasVinculoUsuario(widget.usuarioLogado?.id, setoresDash);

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
            (l) => pastasAssessoramentoParaLiminar(l).any((p) => vinculoPastas.contains(p.numero)),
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
    );
    final kpisPastasDashboard = veTodasPastas
        ? kpisPastasFull
        : kpisPastasFull.where((k) => vinculoPastas.contains(k.pasta.numero)).toList();

    final anosDisponiveis = <int>{
      for (final l in todosRepo) l.dataRecebimento.year,
    }.toList()
      ..sort();

    final total = todosAno.length;
    final cumpridas = mPainel.porStatus[StatusLiminar.cumprida] ?? 0;
    final atrasadas = mPainel.emAtraso;
    final emCump = strategic.emCumprimento;

    final cy = agora.year;
    final cm = agora.month;
    final py = cm == 1 ? cy - 1 : cy;
    final pm = cm == 1 ? 12 : cm - 1;

    final trendTotal = _pctVariacao(
      _contagemEntradasNoMes(todosAno, cy, cm),
      _contagemEntradasNoMes(todosAno, py, pm),
    );
    final trendCump = _pctVariacao(
      _contagemProtocolosNoMes(todosAno, cy, cm),
      _contagemProtocolosNoMes(todosAno, py, pm),
    );
    final ultCur = _ultimoDiaMes(cy, cm);
    final ultPrev = _ultimoDiaMes(py, pm);
    final stockAtrasoCur = todosAno.where((l) => _emAtrasoNoFim(l, ultCur)).length;
    final stockAtrasoPrev = todosAno.where((l) => _emAtrasoNoFim(l, ultPrev)).length;
    final trendAtraso = _pctVariacao(stockAtrasoCur, stockAtrasoPrev);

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
                  onExportar: widget.acesso.somenteLeitura
                      ? null
                      : () => _exportarRelatorioResumo(context, strategic, mPainel, total),
                ),
                if (widget.usuarioLogado?.sisLiminarAltaGestaoModulo == true ||
                    widget.acesso.simulacaoAtiva == SisLiminarSimulacaoPerfil.altaGestao) ...[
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
                        tendencia: '${trendTotal >= 0 ? '+' : ''}${pct.format(trendTotal)}% vs. mês anterior',
                        tendenciaPositiva: trendTotal >= 0,
                        icone: Icons.description_outlined,
                        corIcone: _dashAccentBlue,
                        fundoIcone: _dashAccentBlue.withValues(alpha: 0.12),
                      ),
                      _kpiCardModerno(
                        theme,
                        titulo: 'Cumpridas',
                        valor: '$cumpridas',
                        subtitulo: '${total > 0 ? pct.format(100 * cumpridas / total) : '0,0'}% do total',
                        tendencia: '${trendCump >= 0 ? '+' : ''}${pct.format(trendCump)}% vs. mês anterior',
                        tendenciaPositiva: trendCump >= 0,
                        icone: Icons.check_circle_outline_rounded,
                        corIcone: const Color(0xFF059669),
                        fundoIcone: const Color(0xFF059669).withValues(alpha: 0.12),
                      ),
                      _kpiCardModerno(
                        theme,
                        titulo: 'Atrasadas',
                        valor: '$atrasadas',
                        subtitulo: '${total > 0 ? pct.format(100 * atrasadas / total) : '0,0'}% do total',
                        tendencia: '${trendAtraso <= 0 ? '' : '+'}${pct.format(trendAtraso)}% vs. mês anterior',
                        tendenciaPositiva: trendAtraso <= 0,
                        icone: Icons.cancel_outlined,
                        corIcone: const Color(0xFFDC2626),
                        fundoIcone: const Color(0xFFDC2626).withValues(alpha: 0.12),
                      ),
                      _kpiCardModerno(
                        theme,
                        titulo: 'Em cumprimento',
                        valor: '$emCump',
                        subtitulo: '${total > 0 ? pct.format(100 * emCump / total) : '0,0'}% do total',
                        tendencia: 'Carteira ativa operacional',
                        tendenciaPositiva: null,
                        icone: Icons.schedule_rounded,
                        corIcone: const Color(0xFF0891B2),
                        fundoIcone: const Color(0xFF0891B2).withValues(alpha: 0.12),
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
                    final nCumpPainel = mPainel.porStatus[StatusLiminar.cumprida] ?? 0;
                    final blocosValorStatus = [
                      _blocoMetricaIconeTexto(
                        theme,
                        icone: Icons.attach_money_rounded,
                        corIcone: const Color(0xFF475569),
                        fundoIcone: const Color(0xFFF1F5F9),
                        valorPrincipal: nfMoeda.format(mPainel.valorEmRisco),
                        linha2: 'Valor em risco · não cumpridas',
                        linha3:
                            '$nCumpPainel ${nCumpPainel == 1 ? 'cumprida' : 'cumpridas'} · ${nfMoeda.format(mPainel.valorCausaCumpridas)} em valor de causa já quitado',
                        tooltip:
                            'Soma do valor da causa das liminares ainda não integralmente cumpridas. '
                            'A linha inferior consolida cumpridas no recorte e o montante já quitado.',
                      ),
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
                        valorPrincipal: '${mPainel.ativasLigadasSecretarioSaudeMt}',
                        linha2: 'Prioridade Sec. Saúde (MT)',
                        tooltip:
                            'Liminares ativas com marcação de ligação direta ao Secretário de Saúde de MT.',
                      ),
                    ];
                    return Wrap(
                      spacing: gap2,
                      runSpacing: gap2,
                      children: [
                        for (var i = 0; i < blocosValorStatus.length; i++)
                          SizedBox(
                            width: cross2 == 4
                                ? (c.maxWidth - gap2 * 3) / 4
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
                LayoutBuilder(
                  builder: (context, c) {
                    final criticidade = _cartaoMatrizCriticidade(theme, strategic);
                    final sla = _cartaoSlaGlobal(theme, strategic.slaNoPrazoPct, pct);
                    if (c.maxWidth > 960) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: criticidade),
                          const SizedBox(width: 16),
                          Expanded(flex: 2, child: sla),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        criticidade,
                        const SizedBox(height: 14),
                        sla,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                _secaoAssessoramentoPorPasta(theme, kpisPastasDashboard),
                const SizedBox(height: 18),
                _cartaoLinhaDoTempo(context, seriePts, granularidade: _granularidadeSerie, onGranularidade: (g) {
                  setState(() => _granularidadeSerie = g);
                }),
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
  required VoidCallback? onExportar,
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
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onExportar,
            icon: const Icon(Icons.insights_outlined, size: 20),
            label: const Text('Exportar relatório'),
            style: FilledButton.styleFrom(
              backgroundColor: _dashAccentBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(height: 10),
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
            const DropdownMenuItem<int?>(value: null, child: Text('Todos os anos')),
            for (final y in anosDisponiveis.reversed)
              DropdownMenuItem<int?>(value: y, child: Text('$y')),
          ],
          onChanged: onAno,
        ),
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
                  const DropdownMenuItem<int?>(value: null, child: Text('Todos os anos')),
                  for (final y in anosDisponiveis.reversed)
                    DropdownMenuItem<int?>(value: y, child: Text('$y')),
                ],
                onChanged: onAno,
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: onExportar,
              icon: const Icon(Icons.show_chart_rounded, size: 20),
              label: const Text('Exportar relatório'),
              style: FilledButton.styleFrom(
                backgroundColor: _dashAccentBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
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
  required String subtitulo,
  required String tendencia,
  required bool? tendenciaPositiva,
  required IconData icone,
  required Color corIcone,
  required Color fundoIcone,
}) {
  Color? corTrend;
  if (tendenciaPositiva != null) {
    corTrend = tendenciaPositiva ? const Color(0xFF059669) : const Color(0xFFDC2626);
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
          const SizedBox(height: 4),
          Text(
            subtitulo,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            tendencia,
            style: theme.textTheme.labelLarge?.copyWith(
              color: corTrend ?? theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

// --- Distribuição ---

Widget _cartaoDistribuicaoProcessual(ThemeData theme, DashboardMetrics m) {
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
  final nf = NumberFormat('#0.0', 'pt_BR');
  Color cor(StatusLiminar s) => switch (s) {
        StatusLiminar.atrasada => const Color(0xFFC62828),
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
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            total > 0 ? '$total liminar(es) no recorte' : 'Sem dados no recorte',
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
                        decoration: BoxDecoration(color: cor(s), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${s.labelPt}: ${m.porStatus[s] ?? 0} · ${nf.format(100.0 * (m.porStatus[s] ?? 0) / total)}%',
                        style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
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

Widget _secaoAssessoramentoPorPasta(ThemeData theme, List<PastaAssessoramentoKpi> kpis) {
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
                        child: _cartaoPastaAssessoramento(theme, kpis[i]),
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
                  Expanded(child: _cartaoPastaAssessoramento(theme, kpis[i])),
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
            kpi.pasta.tituloAmigavel,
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
                style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
              ),
              TextSpan(text: descricao),
            ],
          ),
        ),
      ),
    ],
  );
}

// --- Matriz + SLA ---

Widget _cartaoMatrizCriticidade(ThemeData theme, LiminarStrategicSnapshot s) {
  final nf = NumberFormat('#0.0', 'pt_BR');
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
            'Matriz de criticidade e tempo de resposta',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            'Faixas: altíssima (100% meta), alta (98%), média (95%). '
            'Barra = realização no prazo ÷ meta da faixa.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.35,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          for (final t in s.termosCriticidade) ...[
            _linhaTermometroCriticidade(theme, t, nf),
            const SizedBox(height: 14),
          ],
        ],
      ),
    ),
  );
}

String _labelNivelCriticidadeUi(NivelCriticidadeLiminar n) => switch (n) {
      NivelCriticidadeLiminar.altissima => 'Altíssima (vida / PD / Sec. Saúde)',
      NivelCriticidadeLiminar.alta => 'Alta (urgência / P1 / bloqueios)',
      NivelCriticidadeLiminar.media => 'Média (demais obrigações)',
    };

Widget _linhaTermometroCriticidade(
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
              _labelNivelCriticidadeUi(t.nivel),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Meta ${nf.format(metaPct)}% · Real ${t.totalNoRecorte > 0 ? nf.format(realPct) : '—'}%',
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: fill,
          minHeight: 10,
          backgroundColor: Colors.grey.shade200,
          color: fill >= 0.95
              ? const Color(0xFF059669)
              : fill >= 0.85
                  ? Colors.orange.shade700
                  : const Color(0xFFDC2626),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'n=${t.totalNoRecorte} · cumpridas no prazo=${t.cumpridasNoPrazo}',
        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    ],
  );
}

Widget _cartaoSlaGlobal(ThemeData theme, double slaPct, NumberFormat nf) {
  final fill = (slaPct / 100).clamp(0.0, 1.0);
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.track_changes_rounded, color: Colors.orange.shade800, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SLA global (resposta no prazo)',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${nf.format(slaPct)}%',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'em relação ao total exibido — referência 100%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: fill,
              minHeight: 12,
              backgroundColor: Colors.grey.shade200,
              color: Colors.orange.shade700,
            ),
          ),
        ],
      ),
    ),
  );
}

// --- Linha do tempo ---

const List<SerieTemporalGranularidade> _granularidadesDashboard = [
  SerieTemporalGranularidade.semana,
  SerieTemporalGranularidade.mes,
  SerieTemporalGranularidade.trimestre,
];

Widget _cartaoLinhaDoTempo(
  BuildContext context,
  List<DashboardLinhaTempoPonto> pontosBrutos, {
  required SerieTemporalGranularidade granularidade,
  required ValueChanged<SerieTemporalGranularidade> onGranularidade,
}) {
  final theme = Theme.of(context);
  var pts = pontosBrutos;
  if (pts.length > 36) {
    pts = pts.sublist(pts.length - 36);
  }

  if (pts.isEmpty) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Sem períodos suficientes para a linha do tempo. Ajuste o filtro de ano ou aguarde mais dados.',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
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
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            'Evolução das liminares ao longo do tempo',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final g in _granularidadesDashboard)
                ChoiceChip(
                  label: Text(labelGranularidadePt(g)),
                  selected: g == granularidade,
                  onSelected: (_) => onGranularidade(g),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 300,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (pts.length - 1).toDouble(),
                minY: 0,
                maxY: maxY * 1.15,
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchSpotThreshold: 72,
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
                    tooltipPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    tooltipMargin: 10,
                    tooltipBorder: BorderSide(color: Colors.grey.shade300),
                    maxContentWidth: 280,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    showOnTopOfTheChartBoxArea: false,
                    getTooltipItems: (touchedSpots) {
                      if (touchedSpots.isEmpty) return [];
                      final i = touchedSpots.first.spotIndex.clamp(0, pts.length - 1);
                      final p = pts[i];
                      final item = LineTooltipItem(
                        p.rotulo,
                        const TextStyle(
                          color: Color(0xFF0F172A),
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          height: 1.35,
                        ),
                        textAlign: TextAlign.left,
                        children: [
                          const TextSpan(text: '\n'),
                          const TextSpan(text: 'Cumpridas: ', style: TextStyle(fontSize: 11)),
                          TextSpan(
                            text: '${p.cumpridasNoPeriodo}\n',
                            style: const TextStyle(
                              color: Color(0xFF059669),
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          const TextSpan(text: 'Atrasadas: ', style: TextStyle(fontSize: 11)),
                          TextSpan(
                            text: '${p.atrasadasSaldoFim}\n',
                            style: const TextStyle(
                              color: Color(0xFFDC2626),
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          const TextSpan(text: 'Em cumprimento: ', style: TextStyle(fontSize: 11)),
                          TextSpan(
                            text: '${p.emCumprimentoSaldoFim}',
                            style: const TextStyle(
                              color: Color(0xFF1565C0),
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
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
                  getDrawingHorizontalLine: (v) =>
                      FlLine(color: Colors.grey.withValues(alpha: 0.22), strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      getTitlesWidget: (v, m) => Text(
                        '${v.toInt()}',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: math.max(1, (pts.length / 6).ceilToDouble()),
                      getTitlesWidget: (v, m) {
                        final i = v.round().clamp(0, pts.length - 1);
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            pts[i].rotulo,
                            style: const TextStyle(fontSize: 9.5),
                            maxLines: 1,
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
                        FlSpot(i.toDouble(), pts[i].cumpridasNoPeriodo.toDouble()),
                    ],
                    color: const Color(0xFF059669),
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                  ),
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < pts.length; i++)
                        FlSpot(i.toDouble(), pts[i].atrasadasSaldoFim.toDouble()),
                    ],
                    color: const Color(0xFFDC2626),
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                  ),
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < pts.length; i++)
                        FlSpot(i.toDouble(), pts[i].emCumprimentoSaldoFim.toDouble()),
                    ],
                    color: const Color(0xFF1565C0),
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 8,
            children: [
              _legendaLinha(const Color(0xFF059669), 'Cumpridas (protocolos no período)'),
              _legendaLinha(const Color(0xFFDC2626), 'Atrasadas (saldo ao fim do período)'),
              _legendaLinha(const Color(0xFF1565C0), 'Em cumprimento (saldo ao fim)'),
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
      Text(texto, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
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
        Icon(Icons.insights_rounded, color: Colors.white.withValues(alpha: 0.95), size: 30),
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
