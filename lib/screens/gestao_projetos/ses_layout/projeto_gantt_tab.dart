import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import 'ses_projetos_theme.dart';

/// Escala temporal do cronograma. Padrão: [trimestre].
enum ProjetoGanttEscala {
  ano,
  semestre,
  trimestre,
  bimestre,
  mes,
  semana;

  String get labelPt {
    switch (this) {
      case ProjetoGanttEscala.ano:
        return 'Ano';
      case ProjetoGanttEscala.semestre:
        return 'Semestre';
      case ProjetoGanttEscala.trimestre:
        return 'Trimestre';
      case ProjetoGanttEscala.bimestre:
        return 'Bimestre';
      case ProjetoGanttEscala.mes:
        return 'Mês';
      case ProjetoGanttEscala.semana:
        return 'Semana';
    }
  }

  /// Uma única linha nos botões mobile (horizontal scroll); nome completo no tooltip.
  String get labelCompactaPt {
    switch (this) {
      case ProjetoGanttEscala.ano:
        return 'Ano';
      case ProjetoGanttEscala.semestre:
        return '6 meses';
      case ProjetoGanttEscala.trimestre:
        return '3 meses';
      case ProjetoGanttEscala.bimestre:
        return '2 meses';
      case ProjetoGanttEscala.mes:
        return 'Mês';
      case ProjetoGanttEscala.semana:
        return 'Semana';
    }
  }
}

enum _LinhaTipoGantt {
  projeto,
  etapa,
  entrega,
  tarefa,
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Segunda-feira como início de semana.
DateTime _inicioSemanaSegunda(DateTime d) {
  final dd = _dateOnly(d);
  return dd.subtract(Duration(days: dd.weekday - DateTime.monday));
}

DateTime _fimSemanaDomingo(DateTime d) =>
    _inicioSemanaSegunda(d).add(const Duration(days: 6));

DateTime _inicioTrimestre(DateTime d) {
  final t = ((d.month - 1) ~/ 3) * 3 + 1;
  return DateTime(d.year, t, 1);
}

DateTime _fimTrimestre(DateTime d) {
  final i = _inicioTrimestre(d);
  return DateTime(i.year, i.month + 3, 0);
}

DateTime _inicioBimestre(DateTime d) {
  final m0 = ((d.month - 1) ~/ 2) * 2 + 1;
  return DateTime(d.year, m0, 1);
}

DateTime _fimBimestre(DateTime d) {
  final i = _inicioBimestre(d);
  return DateTime(i.year, i.month + 2, 0);
}

DateTime _inicioSemestre(DateTime d) =>
    d.month <= 6 ? DateTime(d.year, 1, 1) : DateTime(d.year, 7, 1);

DateTime _fimSemestre(DateTime d) =>
    d.month <= 6 ? DateTime(d.year, 6, 30) : DateTime(d.year, 12, 31);

/// Alinha o intervalo [rawMin, rawMax] aos limites da escala (grade legível).
(DateTime inicio, DateTime fim) _alcanceAlinhado(
  DateTime rawMin,
  DateTime rawMax,
  ProjetoGanttEscala g,
) {
  final a = _dateOnly(rawMin);
  final b = _dateOnly(rawMax);
  switch (g) {
    case ProjetoGanttEscala.ano:
      return (DateTime(a.year, 1, 1), DateTime(b.year, 12, 31));
    case ProjetoGanttEscala.semestre:
      return (_inicioSemestre(a), _fimSemestre(b));
    case ProjetoGanttEscala.trimestre:
      return (_inicioTrimestre(a), _fimTrimestre(b));
    case ProjetoGanttEscala.bimestre:
      return (_inicioBimestre(a), _fimBimestre(b));
    case ProjetoGanttEscala.mes:
      return (
        DateTime(a.year, a.month, 1),
        DateTime(b.year, b.month + 1, 0),
      );
    case ProjetoGanttEscala.semana:
      return (_inicioSemanaSegunda(a), _fimSemanaDomingo(b));
  }
}

double _pixelsPorDia(ProjetoGanttEscala g) {
  switch (g) {
    case ProjetoGanttEscala.semana:
      return 10;
    case ProjetoGanttEscala.mes:
      return 4;
    case ProjetoGanttEscala.bimestre:
      return 2.8;
    case ProjetoGanttEscala.trimestre:
      return 2.0;
    case ProjetoGanttEscala.semestre:
      return 1.2;
    case ProjetoGanttEscala.ano:
      return 0.55;
  }
}

Color _corStatus(TaskStatusProjeto s) {
  switch (s) {
    case TaskStatusProjeto.aberta:
      return const Color(0xFF546E7A);
    case TaskStatusProjeto.emAndamento:
      return const Color(0xFFF9A825);
    case TaskStatusProjeto.impedida:
      return const Color(0xFFC62828);
    case TaskStatusProjeto.revisao:
      return const Color(0xFF7E57C2);
    case TaskStatusProjeto.concluida:
      return const Color(0xFF2E7D32);
  }
}

class _GanttLinha {
  _GanttLinha({
    required this.tipo,
    required this.wbs,
    required this.rotulo,
    required this.indent,
    required this.ini,
    required this.fim,
    required this.barra,
    this.subtitulo,
    this.areaId,
    this.demandId,
    this.podeExpandirEtapa = false,
    this.etapaExpandida = false,
    this.ehEntregaComLinkKanban = false,
  });

  final _LinhaTipoGantt tipo;
  final String wbs;
  final String rotulo;
  final int indent;
  final DateTime ini;
  final DateTime fim;
  final Color barra;
  final String? subtitulo;
  final String? areaId;
  final String? demandId;
  final bool podeExpandirEtapa;
  final bool etapaExpandida;
  final bool ehEntregaComLinkKanban;
}

/// `PointerDeviceKind.mouse` excluído para alinhar ao Kanban: arrastar com mouse
/// não compete com o scroll interno (web/desktop).
class _GanttHorizScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

/// Diagrama Gantt do projeto: TAP, etapas, entregas e tarefas, com marcação de «hoje».
class ProjetoGanttTab extends StatefulWidget {
  const ProjetoGanttTab({
    super.key,
    required this.project,
    required this.tree,
    this.onIrParaKanbanEntrega,
  });

  final ProjectModel project;
  final ProjectTree tree;
  final void Function(String demandId)? onIrParaKanbanEntrega;

  @override
  State<ProjetoGanttTab> createState() => _ProjetoGanttTabState();
}

class _ProjetoGanttTabState extends State<ProjetoGanttTab> {
  ProjetoGanttEscala _escala = ProjetoGanttEscala.trimestre;
  /// Por padrão vazio → só primeira coluna (**etapa** agregada). Expande para ver entregas e tarefas.
  final Set<String> _etapasExpandidas = {};

  @override
  Widget build(BuildContext context) {
    final linhas = _montarLinhas();
    final rawMinMax = _limitesDatasBrutas(widget.project, linhas);
    if (rawMinMax == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Sem datas definidas no plano para montar o Gantt.'),
        ),
      );
    }
    final (rInicio, rFim) = _alcanceAlinhado(
      rawMinMax.$1,
      rawMinMax.$2,
      _escala,
    );
    final totalDias = rFim.difference(rInicio).inDays + 1;
    final ppd = _pixelsPorDia(_escala);
    final timelineW = math.max(720.0, totalDias * ppd);

    final hoje = _dateOnly(DateTime.now());

    final df = DateFormat('dd/MM/yy', 'pt_BR');
    final nf = NumberFormat.decimalPattern('pt_BR');

    return ScrollConfiguration(
      behavior: _GanttHorizScrollBehavior(),
      child: ColoredBox(
        color: SesProjetosTheme.pageBg,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.calendar_view_week,
                      color: SesProjetosTheme.sidebarBg, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cronograma (Gantt)',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: SesProjetosTheme.sidebarBg,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${df.format(rInicio)} — ${df.format(rFim)} · '
                '${nf.format(totalDias)} dia(s) no período exibido · '
                'Linha vermelha = hoje',
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Escala:',
                    style: TextStyle(
                        fontSize: 12.5, color: Colors.grey.shade800),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final e in ProjetoGanttEscala.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Tooltip(
                              message: e.labelPt,
                              child: Material(
                                color: _escala == e
                                    ? SesProjetosTheme.sidebarActive
                                    : Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: BorderSide(
                                    color: _escala == e
                                        ? SesProjetosTheme.sidebarActive
                                        : Colors.grey.shade300,
                                  ),
                                ),
                                child: InkWell(
                                  onTap: () => setState(() => _escala = e),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    child: Text(
                                      e.labelCompactaPt,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: _escala == e
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: _escala == e
                                            ? Colors.white
                                            : Colors.grey.shade800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Scrollbar(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _PainelLabels(
                              headerH: _kAlturaCabecalho,
                              rowH: _kLinhaAltura,
                              linhas: linhas,
                              onAlternarEtapa: (areaId) {
                                setState(() {
                                  if (_etapasExpandidas.contains(areaId)) {
                                    _etapasExpandidas.remove(areaId);
                                  } else {
                                    _etapasExpandidas.add(areaId);
                                  }
                                });
                              },
                              onEntregaKanbanTap: widget.onIrParaKanbanEntrega,
                            ),
                            Expanded(
                              child: Scrollbar(
                                thumbVisibility: true,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  primary: false,
                                  child: _CorpoGrade(
                                    inicioRange: rInicio,
                                    fimRange: rFim,
                                    totalDias: totalDias,
                                    timelineW: timelineW,
                                    escala: _escala,
                                    linhas: linhas,
                                    hoje: hoje,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  DateTime _minD(DateTime a, DateTime b) => a.isBefore(b) ? a : b;
  DateTime _maxD(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

  /// Agrega etapa + entregas + tarefas ativas (barra da etapa recolhida).
  (DateTime, DateTime) _intervaloAgregadoEtapa(ProjectAreaTree at) {
    var lo = _dateOnly(at.area.dataInicio);
    var hi = _dateOnly(at.area.dataFim);
    for (final dt in at.demands) {
      if (dt.demand.arquivadoAt != null) continue;
      final d = dt.demand;
      lo = _minD(lo, _dateOnly(d.dataInicio));
      hi = _maxD(hi, _dateOnly(d.dataFim));
      for (final t in dt.tasks) {
        if (t.arquivadoAt != null) continue;
        lo = _minD(lo, _dateOnly(t.dataInicio));
        hi = _maxD(hi, _dateOnly(t.dataFim));
      }
    }
    return (lo, hi);
  }

  List<_GanttLinha> _montarLinhas() {
    final p = widget.project;
    final out = <_GanttLinha>[
      _GanttLinha(
        tipo: _LinhaTipoGantt.projeto,
        wbs: '',
        rotulo: p.nome,
        indent: 0,
        ini: _dateOnly(p.dataInicio),
        fim: _dateOnly(p.dataFim),
        barra: SesProjetosTheme.sidebarBg,
        subtitulo: 'TAP / projeto',
      ),
    ];

    var ei = 0;
    for (final at in widget.tree.areas) {
      if (at.area.arquivadoAt != null) continue;
      ei++;
      final area = at.area;
      final wbsEtapa = '$ei.0';
      final demandasAtivas =
          at.demands.where((d) => d.demand.arquivadoAt == null).toList();
      final expandido = _etapasExpandidas.contains(area.id);

      if (!expandido) {
        final (lo, hi) = _intervaloAgregadoEtapa(at);
        out.add(
          _GanttLinha(
            tipo: _LinhaTipoGantt.etapa,
            wbs: wbsEtapa,
            rotulo: area.nome,
            indent: 1,
            ini: lo,
            fim: hi,
            barra: const Color(0xFF3949AB),
            subtitulo:
                'Etapa · ${area.teamNome ?? "—"}${demandasAtivas.isEmpty ? " · sem entrega" : " · ▶ toque para detalhar"}',
            areaId: area.id,
            podeExpandirEtapa: true,
            etapaExpandida: false,
          ),
        );
        continue;
      }

      out.add(
        _GanttLinha(
          tipo: _LinhaTipoGantt.etapa,
          wbs: wbsEtapa,
          rotulo: area.nome,
          indent: 1,
          ini: _dateOnly(area.dataInicio),
          fim: _dateOnly(area.dataFim),
          barra: const Color(0xFF3949AB),
          subtitulo: 'Etapa · ${area.teamNome ?? "—"} · ▼ ocultar entregas',
          areaId: area.id,
          podeExpandirEtapa: true,
          etapaExpandida: true,
        ),
      );

      var di = 0;
      for (final dt in demandasAtivas) {
        di++;
        final d = dt.demand;
        final wbsEntrega = '$ei.$di';
        out.add(
          _GanttLinha(
            tipo: _LinhaTipoGantt.entrega,
            wbs: wbsEntrega,
            rotulo: d.nome,
            indent: 2,
            ini: _dateOnly(d.dataInicio),
            fim: _dateOnly(d.dataFim),
            barra: const Color(0xFF5C6BC0),
            subtitulo:
                'Entrega${d.responsavelNome != null ? " · ${d.responsavelNome}" : ""}${widget.onIrParaKanbanEntrega != null ? " · toque → Kanban" : ""}',
            demandId: d.id,
            ehEntregaComLinkKanban: widget.onIrParaKanbanEntrega != null,
          ),
        );
        var ti = 0;
        for (final t in dt.tasks) {
          if (t.arquivadoAt != null) continue;
          ti++;
          out.add(
            _GanttLinha(
              tipo: _LinhaTipoGantt.tarefa,
              wbs: '$ei.$di.$ti',
              rotulo: t.titulo,
              indent: 3,
              ini: _dateOnly(t.dataInicio),
              fim: _dateOnly(t.dataFim),
              barra: _corStatus(t.status),
              subtitulo: t.responsavelNome,
            ),
          );
        }
      }
    }

    return out;
  }

  (DateTime, DateTime)? _limitesDatasBrutas(
    ProjectModel p,
    List<_GanttLinha> linhas,
  ) {
    if (linhas.isEmpty) return null;
    var minD = _dateOnly(p.dataInicio);
    var maxD = _dateOnly(p.dataFim);
    for (final l in linhas) {
      if (l.ini.isBefore(minD)) minD = l.ini;
      if (l.fim.isAfter(maxD)) maxD = l.fim;
    }
    if (maxD.isBefore(minD)) maxD = minD;
    return (minD, maxD);
  }
}

const double _kAlturaCabecalho = 76;
const double _kLinhaAltura = 58;

class _PainelLabels extends StatelessWidget {
  const _PainelLabels({
    required this.headerH,
    required this.rowH,
    required this.linhas,
    required this.onAlternarEtapa,
    this.onEntregaKanbanTap,
  });

  final double headerH;
  final double rowH;
  final List<_GanttLinha> linhas;
  final void Function(String areaId) onAlternarEtapa;
  final void Function(String demandId)? onEntregaKanbanTap;

  static const double _fsTituloLinhaProjeto = 12.8;
  static const double _fsTituloOutros = 11.25;
  static const double _fsSubtitulo = 9.75;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(right: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: headerH,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  'Plano / responsável · WBS',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: Colors.grey.shade800,
                  ),
                ),
              ),
            ),
          ),
          for (final l in linhas)
            _linhaLabel(l),
        ],
      ),
    );
  }

  Widget _linhaLabel(_GanttLinha l) {
    final titulo = Text(
      l.rotulo,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontWeight: l.tipo == _LinhaTipoGantt.projeto ||
                l.tipo == _LinhaTipoGantt.etapa
            ? FontWeight.w700
            : FontWeight.w600,
        fontSize: l.tipo == _LinhaTipoGantt.projeto
            ? _fsTituloLinhaProjeto
            : _fsTituloOutros,
        height: 1.1,
      ),
    );

    final wbsTexto = l.tipo == _LinhaTipoGantt.projeto
        ? (l.wbs.isEmpty ? 'TAP' : l.wbs)
        : l.wbs;
    final wbs = Text(
      wbsTexto,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.w800,
        color: SesProjetosTheme.sidebarBg,
        height: 1.0,
      ),
    );

    final sub = l.subtitulo != null && l.subtitulo!.isNotEmpty
        ? Text(
            l.subtitulo!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: _fsSubtitulo,
              height: 1.05,
              color: Colors.grey.shade600,
            ),
          )
        : null;

    final conteudo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 40,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: wbs,
              ),
            ),
            Expanded(child: titulo),
          ],
        ),
        if (sub != null) sub,
      ],
    );

    final inner = Padding(
      padding: EdgeInsets.fromLTRB(6 + l.indent * 8.0, 2, 6, 2),
      child: conteudo,
    );

    final tap =
        l.podeExpandirEtapa && l.areaId != null
            ? InkWell(
                onTap: () => onAlternarEtapa(l.areaId!),
                child: inner,
              )
            : l.ehEntregaComLinkKanban && l.demandId != null
                ? InkWell(
                    onTap: () => onEntregaKanbanTap?.call(l.demandId!),
                    child: inner,
                  )
                : inner;

    return Container(
      height: rowH,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      alignment: Alignment.centerLeft,
      child: tap,
    );
  }
}

class _CorpoGrade extends StatelessWidget {
  const _CorpoGrade({
    required this.inicioRange,
    required this.fimRange,
    required this.totalDias,
    required this.timelineW,
    required this.escala,
    required this.linhas,
    required this.hoje,
  });

  final DateTime inicioRange;
  final DateTime fimRange;
  final int totalDias;
  final double timelineW;
  final ProjetoGanttEscala escala;
  final List<_GanttLinha> linhas;
  final DateTime hoje;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: timelineW,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CabecalhoTimeline(
            inicio: inicioRange,
            fim: fimRange,
            totalDias: totalDias,
            largura: timelineW,
            escala: escala,
          ),
          for (var i = 0; i < linhas.length; i++)
            _LinhaBarra(
              linha: linhas[i],
              inicioRange: inicioRange,
              totalDias: totalDias,
              largura: timelineW,
              hoje: hoje,
              zebra: i.isOdd,
            ),
        ],
      ),
    );
  }
}

class _CabecalhoTimeline extends StatelessWidget {
  const _CabecalhoTimeline({
    required this.inicio,
    required this.fim,
    required this.totalDias,
    required this.largura,
    required this.escala,
  });

  final DateTime inicio;
  final DateTime fim;
  final int totalDias;
  final double largura;
  final ProjetoGanttEscala escala;

  static const _coresFaixa = [
    Color(0xFF00ACC1),
    Color(0xFF1976D2),
    Color(0xFF7E57C2),
  ];

  @override
  Widget build(BuildContext context) {
    final major = _segmentos(inicio, fim, escala);
    final df = DateFormat('dd/MM', 'pt_BR');
    final mesAbbr = DateFormat('MMM', 'pt_BR');

    return SizedBox(
      height: _kAlturaCabecalho,
      child: Column(
        children: [
          SizedBox(
            height: 36,
            child: Row(
              children: [
                for (var i = 0; i < major.length; i++)
                  Expanded(
                    flex: major[i].dias,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _coresFaixa[i % _coresFaixa.length],
                      ),
                      child: Text(
                        major[i].tituloTopo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: _kAlturaCabecalho - 36,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < major.length; i++)
                  Expanded(
                    flex: major[i].dias,
                    child: Row(
                      children: [
                        for (final sub in major[i].subdivisoes)
                          Expanded(
                            flex: sub.$1,
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _coresFaixa[i % _coresFaixa.length]
                                    .withValues(alpha: 0.35),
                                border: Border(
                                  left: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                                  right: BorderSide(
                                    color: Colors.black.withValues(alpha: 0.06),
                                  ),
                                  top: BorderSide(
                                    color:
                                        Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                              ),
                              child: Text(
                                _rotuloInferior(sub.$2, sub.$3, mesAbbr, df),
                                style: const TextStyle(
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w700,
                                  color: SesProjetosTheme.sidebarBg,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _rotuloInferior(
    DateTime a,
    DateTime b,
    DateFormat mesAbbr,
    DateFormat df,
  ) {
    if (a.month == b.month && a.year == b.year) {
      return mesAbbr.format(a).toUpperCase();
    }
    return '${df.format(a)}–${df.format(b)}';
  }

  List<_SegmentoCabecalho> _segmentos(
    DateTime ini,
    DateTime f,
    ProjetoGanttEscala g,
  ) {
    final out = <_SegmentoCabecalho>[];

    DateTime mover(DateTime x) => x.add(const Duration(days: 1));

    switch (g) {
      case ProjetoGanttEscala.semana:
        var cursor = ini;
        while (!cursor.isAfter(f)) {
          final wIni = cursor;
          var wFim = _fimSemanaDomingo(cursor);
          if (wFim.isAfter(f)) wFim = f;
          final diasSeg = wFim.difference(wIni).inDays + 1;
          final subs = _quebrarDias(wIni, wFim);
          out.add(_SegmentoCabecalho(
            dias: diasSeg,
            tituloTopo:
                'Sem ${wIni.day.toString().padLeft(2, "0")}/${wIni.month}–${wFim.day}/${wFim.month}',
            subdivisoes: subs,
          ));
          cursor = mover(wFim);
        }
        break;

      case ProjetoGanttEscala.mes:
        var cursor = ini;
        while (!cursor.isAfter(f)) {
          final mIni = DateTime(cursor.year, cursor.month, 1);
          var mFim = DateTime(cursor.year, cursor.month + 1, 0);
          final start = mIni.isBefore(ini) ? ini : mIni;
          if (mFim.isAfter(f)) mFim = f;
          final diasMes = mFim.difference(start).inDays + 1;
          final ss = _semanasDentro(start, mFim);
          out.add(_SegmentoCabecalho(
            dias: diasMes,
            tituloTopo: DateFormat('MMMM yyyy', 'pt_BR').format(start),
            subdivisoes: ss,
          ));
          cursor = mover(mFim);
        }
        break;

      case ProjetoGanttEscala.bimestre:
      case ProjetoGanttEscala.trimestre:
      case ProjetoGanttEscala.semestre:
      case ProjetoGanttEscala.ano:
        var cursor = ini;
        while (!cursor.isAfter(f)) {
          late DateTime majIni;
          late DateTime majFim;
          late String topo;
          if (g == ProjetoGanttEscala.trimestre) {
            majIni = _inicioTrimestre(cursor);
            majFim = _fimTrimestre(cursor);
            final q = ((majIni.month - 1) ~/ 3) + 1;
            topo =
                '${majIni.year} · T$q (${DateFormat('MMM', 'pt_BR').format(majIni)}–${DateFormat('MMM', 'pt_BR').format(majFim)})';
          } else if (g == ProjetoGanttEscala.bimestre) {
            majIni = _inicioBimestre(cursor);
            majFim = _fimBimestre(cursor);
            topo =
                '${majIni.year} · B${_bimNum(majIni)} (${DateFormat('MMM', 'pt_BR').format(majIni)}–${DateFormat('MMM', 'pt_BR').format(majFim)})';
          } else if (g == ProjetoGanttEscala.semestre) {
            majIni = _inicioSemestre(cursor);
            majFim = _fimSemestre(cursor);
            topo = majIni.month == 1
                ? '${majIni.year} · 1º sem.'
                : '${majIni.year} · 2º sem.';
          } else {
            majIni = DateTime(cursor.year, 1, 1);
            majFim = DateTime(cursor.year, 12, 31);
            topo = '${majIni.year}';
          }

          final start = majIni.isBefore(ini) ? ini : majIni;
          final end = majFim.isAfter(f) ? f : majFim;

          final subdiv = _mesesDentro(start, end);

          final diasSeg = end.difference(start).inDays + 1;
          out.add(_SegmentoCabecalho(
            dias: diasSeg,
            tituloTopo: topo,
            subdivisoes: subdiv,
          ));
          cursor = mover(end);
        }
        break;
    }

    if (out.isEmpty) {
      out.add(_SegmentoCabecalho(
        dias: totalDias,
        tituloTopo: DateFormat('yyyy', 'pt_BR').format(ini),
        subdivisoes: [(totalDias, ini, f)],
      ));
    }
    return out;
  }

  int _bimNum(DateTime d) => ((d.month - 1) ~/ 2) + 1;

  List<(int, DateTime, DateTime)> _semanasDentro(DateTime ini, DateTime f) {
    final r = <(int, DateTime, DateTime)>[];
    var weekStart = _inicioSemanaSegunda(ini);
    if (weekStart.isBefore(ini)) weekStart = ini;
    while (!weekStart.isAfter(f)) {
      var weekEnd = _fimSemanaDomingo(weekStart);
      if (weekEnd.isAfter(f)) weekEnd = f;
      r.add((weekEnd.difference(weekStart).inDays + 1, weekStart, weekEnd));
      weekStart = weekEnd.add(const Duration(days: 1));
    }
    return r.isEmpty ? [(f.difference(ini).inDays + 1, ini, f)] : r;
  }

  List<(int, DateTime, DateTime)> _mesesDentro(DateTime ini, DateTime f) {
    final r = <(int, DateTime, DateTime)>[];
    var c = ini;
    while (!c.isAfter(f)) {
      final mi = DateTime(c.year, c.month, 1);
      final mf = DateTime(c.year, c.month + 1, 0);
      final a = mi.isBefore(ini) ? ini : mi;
      final b = mf.isAfter(f) ? f : mf;
      r.add((b.difference(a).inDays + 1, a, b));
      c = DateTime(c.year, c.month + 1, 1);
    }
    return r.isEmpty ? [(f.difference(ini).inDays + 1, ini, f)] : r;
  }

  List<(int, DateTime, DateTime)> _quebrarDias(DateTime ini, DateTime f) {
    final r = <(int, DateTime, DateTime)>[];
    var c = ini;
    while (!c.isAfter(f)) {
      r.add((1, c, c));
      c = c.add(const Duration(days: 1));
    }
    return r;
  }
}

class _SegmentoCabecalho {
  _SegmentoCabecalho({
    required this.dias,
    required this.tituloTopo,
    required this.subdivisoes,
  });

  final int dias;
  final String tituloTopo;
  final List<(int dias, DateTime a, DateTime b)> subdivisoes;
}

class _LinhaBarra extends StatelessWidget {
  const _LinhaBarra({
    required this.linha,
    required this.inicioRange,
    required this.totalDias,
    required this.largura,
    required this.hoje,
    required this.zebra,
  });

  final _GanttLinha linha;
  final DateTime inicioRange;
  final int totalDias;
  final double largura;
  final DateTime hoje;
  final bool zebra;

  @override
  Widget build(BuildContext context) {
    final pxPorDia = largura / totalDias;

    double xParaData(DateTime d) {
      final off = _dateOnly(d).difference(inicioRange).inDays.toDouble().clamp(
            0.0,
            totalDias.toDouble(),
          );
      return off * pxPorDia;
    }

    final xIni = xParaData(linha.ini);
    final span = math.max(
      4.0,
      (_dateOnly(linha.fim).difference(_dateOnly(linha.ini)).inDays + 1) *
          pxPorDia,
    );

    final xHoje = xParaData(hoje);
    final dentroHoje = !_dateOnly(hoje).isBefore(inicioRange) &&
        !_dateOnly(hoje).isAfter(
          inicioRange.add(Duration(days: totalDias - 1)),
        );

    final df = DateFormat('dd/MM', 'pt_BR');

    return Container(
      height: _kLinhaAltura,
      decoration: BoxDecoration(
        color: zebra ? const Color(0xFFF9FAFB) : Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: Size(largura, _kLinhaAltura),
            painter: _GridPainter(
              totalDias: totalDias,
              largura: largura,
            ),
          ),
          if (dentroHoje)
            Positioned(
              left: xHoje,
              top: 0,
              bottom: 0,
              child: Container(
                width: 2,
                color: SesProjetosTheme.danger.withValues(alpha: 0.92),
              ),
            ),
          Positioned(
            left: xIni + 1,
            width: math.min(span - 2, largura - xIni),
            top: 7,
            height: _kLinhaAltura - 14,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      linha.barra.withValues(alpha: 0.92),
                      linha.barra.withValues(alpha: 0.75),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.5)),
                  boxShadow: [
                    BoxShadow(
                      color: linha.barra.withValues(alpha: 0.28),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DefaultTextStyle(
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        shadows: [
                          Shadow(
                            blurRadius: 2,
                            color: Color(0x33000000),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${df.format(linha.ini)} · ${df.format(linha.fim)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.totalDias, required this.largura});

  final int totalDias;
  final double largura;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..strokeWidth = 1;
    final pw = largura / totalDias;

    void linhaVx(double dx) {
      p.color = Colors.black.withValues(alpha: 0.038);
      canvas.drawLine(
        Offset(dx, 0),
        Offset(dx, size.height),
        p,
      );
    }

    final step = totalDias <= 21
        ? 1
        : totalDias <= 120
            ? 7
            : math.max(7, (totalDias / 28).ceil());
    for (var d = 0; d <= totalDias; d += step) {
      linhaVx(d * pw);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      oldDelegate.totalDias != totalDias || oldDelegate.largura != largura;
}
