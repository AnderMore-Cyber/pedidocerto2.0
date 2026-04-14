import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/gestao_projetos/services/projeto_portfolio_metrics.dart';
import 'ses_projetos_theme.dart';

/// TAP virou projeto: em execução, suspenso ou encerrado (há baseline de cronograma e equipe).
bool tapVirouProjeto(StatusProjetoPublico s) =>
    s == StatusProjetoPublico.emExecucao ||
    s == StatusProjetoPublico.suspenso ||
    s == StatusProjetoPublico.encerrado;

(int totalTarefas, int tarefasComFimVencido) _contarTarefas(ProjectTree? t) {
  if (t == null) return (0, 0);
  final hoje = DateTime.now();
  final hojeD = DateTime(hoje.year, hoje.month, hoje.day);
  var tot = 0;
  var venc = 0;
  for (final a in t.areas) {
    for (final d in a.demands) {
      for (final tk in d.tasks) {
        tot++;
        final f = DateTime(tk.dataFim.year, tk.dataFim.month, tk.dataFim.day);
        if (f.isBefore(hojeD)) venc++;
      }
    }
  }
  return (tot, venc);
}

Map<StatusProjetoPublico, int> _contagemStatus(List<ProjectModel> base) {
  final map = <StatusProjetoPublico, int>{};
  for (final p in base) {
    map[p.status] = (map[p.status] ?? 0) + 1;
  }
  return map;
}

double _pctTempoDecorrido(ProjectModel p) {
  final ini = DateTime(p.dataInicio.year, p.dataInicio.month, p.dataInicio.day);
  final fim = DateTime(p.dataFim.year, p.dataFim.month, p.dataFim.day);
  final hoje = DateTime.now();
  final h = DateTime(hoje.year, hoje.month, hoje.day);
  final total = fim.difference(ini).inDays + 1;
  if (total <= 0) return 1;
  final decorrido = h.difference(ini).inDays.clamp(0, total);
  return decorrido / total;
}

String _fmtMoedaResumo(double? v) {
  if (v == null) return '—';
  final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  return fmt.format(v);
}

String _fmtDataPt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Rótulos do eixo Y (orçamento): evita “0k” repetido quando o máximo é baixo.
String _fmtEixoReais(double v) {
  if (v <= 0) return '0';
  if (v >= 1e9) return '${(v / 1e9).toStringAsFixed(1)}B';
  if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}M';
  if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(0)}k';
  return v.round().toString();
}

String _projecaoPrazo(ProjectModel p, ProjectTree? tree) {
  final hoje = DateTime.now();
  final h = DateTime(hoje.year, hoje.month, hoje.day);
  final fimP = DateTime(p.dataFim.year, p.dataFim.month, p.dataFim.day);
  final (tot, atr) = _contarTarefas(tree);
  final diasMacro = fimP.difference(h).inDays;

  if (fimP.isBefore(h)) {
    return 'Fora do prazo (data fim do projeto ultrapassada)';
  }
  if (tot == 0) {
    return diasMacro < 14
        ? 'Sem tarefas no plano: risco de visibilidade operacional'
        : 'Sem tarefas no plano: cadastre o detalhamento para projeção';
  }
  final ratioAtrasadas = atr / tot;
  if (ratioAtrasadas >= 0.35 && diasMacro < 60) {
    return 'Risco alto: muitas tarefas com fim vencido e pouco prazo macro';
  }
  if (ratioAtrasadas >= 0.15) {
    return 'Risco moderado: atraso parcial nas atividades';
  }
  if (diasMacro < 30 && p.status == StatusProjetoPublico.emExecucao) {
    return 'Atenção: prazo macro curto; manter ritmo de entregas';
  }
  return 'Dentro do esperado (com base no cronograma cadastrado)';
}

/// Relatórios estratégico, tático e operacional + matriz GUT (dados reais do Supabase).
class SesRelatoriosPage extends StatefulWidget {
  const SesRelatoriosPage({super.key});

  @override
  State<SesRelatoriosPage> createState() => _SesRelatoriosPageState();
}

class _SesRelatoriosPageState extends State<SesRelatoriosPage> {
  final _repo = GestaoProjetosRepository();
  List<ProjectModel> _projetos = [];
  Map<String, ProjectTree> _arvores = {};
  bool _loading = true;
  int _nivel = 0;
  int _ano = DateTime.now().year;
  String? _filtroProjetoId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final trees = await _repo.carregarArvoreCompleta();
      final list = await _repo.listarProjetos();
      if (!mounted) return;
      setState(() {
        _projetos = list;
        _arvores = {for (final t in trees) t.project.id: t};
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _portifolioLiberado =>
      _projetos.any((p) => tapVirouProjeto(p.status));

  List<ProjectModel> get _filtrados {
    return _projetos.where((p) {
      if (_filtroProjetoId != null && p.id != _filtroProjetoId) return false;
      final ai = p.dataInicio.year;
      final af = p.dataFim.year;
      return ai <= _ano && af >= _ano;
    }).toList();
  }

  List<ProjectModel> get _filtradosExecucao =>
      _filtrados.where((p) => tapVirouProjeto(p.status)).toList();

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (!_portifolioLiberado) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_clock_outlined,
                      size: 48, color: Colors.grey.shade600),
                  const SizedBox(height: 16),
                  Text(
                    'Relatórios executivos',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Os painéis estratégicos, táticos e operacionais ficam disponíveis quando '
                    'pelo menos um projeto tiver o TAP aprovado e estiver em execução (ou suspenso / encerrado). '
                    'Enquanto o portfólio estiver só em rascunho ou em análise, concentre-se no cadastro do TAP e na trilha de aprovação.',
                    textAlign: TextAlign.center,
                    style: TextStyle(height: 1.45, color: Colors.grey.shade800),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Verificar novamente'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final screenW = MediaQuery.sizeOf(context).width;
    final padH = screenW > 960 ? 28.0 : (screenW > 520 ? 16.0 : 12.0);

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(padH, 16, padH, 24),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    final wideHeader = c.maxWidth >= 640;
                    final titulo = Text(
                      'Relatórios do portfólio',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                    );
                    final subtitulo = Text(
                      'Estratégico, tático e operacional · KPIs, % de entregas, projeção e matriz GUT.',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: wideHeader ? 14 : 13,
                        height: 1.35,
                      ),
                    );
                    final excel = OutlinedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Exportação Excel em evolução (dados já filtrados na tela).'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.table_chart_outlined, size: 20),
                      label: const Text('Excel'),
                    );
                    final pdf = FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: SesProjetosTheme.sidebarBg),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Exportação PDF consolidado em evolução.')),
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                      label: const Text('PDF'),
                    );
                    if (wideHeader) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                titulo,
                                const SizedBox(height: 6),
                                subtitulo,
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          excel,
                          const SizedBox(width: 8),
                          pdf,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        titulo,
                        const SizedBox(height: 6),
                        subtitulo,
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            excel,
                            pdf,
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final rowInfo = c.maxWidth >= 480;
                    final infoText = Text(
                      'Indicadores usam tarefas do plano cadastrado. A projeção combina prazo macro do projeto, '
                      '% de tempo decorrido e volume de tarefas com data fim vencida. '
                      'A matriz GUT e o recorte ano/projeto aplicam-se a todo o portfólio visível nos filtros.',
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: Colors.grey.shade800),
                    );
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color:
                            SesProjetosTheme.sidebarBg.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: SesProjetosTheme.sidebarBg
                                .withValues(alpha: 0.2)),
                      ),
                      child: rowInfo
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.info_outline,
                                    size: 20,
                                    color: SesProjetosTheme.sidebarBg),
                                const SizedBox(width: 10),
                                Expanded(child: infoText),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.info_outline,
                                    size: 20,
                                    color: SesProjetosTheme.sidebarBg),
                                const SizedBox(height: 8),
                                infoText,
                              ],
                            ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                _filtros(),
                const SizedBox(height: 14),
                _faixaRecortePortfolio(),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, c) {
                    final w = c.maxWidth;
                    final cards = [
                      _nivelCard(0, Icons.public, 'Estratégico',
                          'Portfólio, GUT, prioridades'),
                      _nivelCard(1, Icons.hub_outlined, 'Tático',
                          'Tipos, orçamento, ritmo'),
                      _nivelCard(2, Icons.precision_manufacturing_outlined,
                          'Operacional', 'Entregas e prazos'),
                    ];
                    if (w >= 720) {
                      return Row(
                          children: [for (final x in cards) Expanded(child: x)]);
                    }
                    if (w >= 520) {
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final x in cards)
                            SizedBox(
                              width: (w - 8) / 2,
                              child: x,
                            ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final x in cards)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: x,
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  child: KeyedSubtree(
                    key: ValueKey<int>(_nivel),
                    child: _conteudoNivel(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _faixaRecortePortfolio() {
    final base = _filtrados;
    if (base.isEmpty) {
      return Material(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.filter_alt_off_outlined, color: Colors.orange.shade900),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Nenhum projeto no recorte (ajuste o ano ou o projeto nos filtros acima).',
                  style: TextStyle(
                    color: Colors.grey.shade900,
                    height: 1.35,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    int n(StatusProjetoPublico s) => base.where((p) => p.status == s).length;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          gradient: LinearGradient(
            colors: [
              SesProjetosTheme.sidebarBg.withValues(alpha: 0.05),
              Colors.white,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.insights_outlined,
                    size: 22, color: SesProjetosTheme.sidebarBg),
                const SizedBox(width: 8),
                Text(
                  'Panorama do recorte',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: Colors.grey.shade900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chipRecorte(
                    'Total', '${base.length}', Icons.folder_special_outlined),
                _chipRecorte('Rascunho',
                    '${n(StatusProjetoPublico.rascunho)}', Icons.drafts_outlined),
                _chipRecorte(
                    'Em análise',
                    '${n(StatusProjetoPublico.emAnalise)}',
                    Icons.pending_actions_outlined),
                _chipRecorte(
                    'Em execução',
                    '${n(StatusProjetoPublico.emExecucao)}',
                    Icons.play_circle_outline),
                _chipRecorte('Aprovado (aguardando início)',
                    '${n(StatusProjetoPublico.aprovado)}', Icons.verified_outlined),
                _chipRecorte('Suspenso',
                    '${n(StatusProjetoPublico.suspenso)}', Icons.pause_circle_outline),
                _chipRecorte('Encerrado',
                    '${n(StatusProjetoPublico.encerrado)}', Icons.flag_outlined),
                _chipRecorte('Cancelado',
                    '${n(StatusProjetoPublico.cancelado)}', Icons.cancel_outlined),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Mesmo recorte de ano${_filtroProjetoId != null ? ' e projeto' : ''} usado nas abas Estratégico, Tático e Operacional. '
              '“Em análise” costuma indicar TAP aguardando homologação.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipRecorte(String label, String value, IconData icon) {
    return Container(
      constraints: const BoxConstraints(minWidth: 108),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: SesProjetosTheme.sidebarBg),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.2,
                    color: Colors.grey.shade700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtros() {
    final anos = {
      for (final p in _projetos) p.dataInicio.year,
      for (final p in _projetos) p.dataFim.year,
    }.toList()
      ..sort();
    if (anos.isEmpty) anos.add(DateTime.now().year);
    final dec = InputDecoration(
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    );
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      child: LayoutBuilder(
        builder: (context, c) {
          final stack = c.maxWidth < 520;
          final anoField = DropdownButtonFormField<int>(
            decoration: dec.copyWith(labelText: 'Ano'),
            initialValue: _ano,
            items: anos
                .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                .toList(),
            onChanged: (v) => setState(() => _ano = v ?? _ano),
          );
          final projField = DropdownButtonFormField<String?>(
            decoration: dec.copyWith(labelText: 'Projeto'),
            initialValue: _filtroProjetoId,
            hint: const Text('Todos os projetos'),
            isExpanded: true,
            items: [
              const DropdownMenuItem<String?>(
                  value: null, child: Text('Todos os projetos')),
              ..._projetos.map(
                (p) => DropdownMenuItem(
                  value: p.id,
                  child: Text(p.nome,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (v) => setState(() => _filtroProjetoId = v),
          );
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: stack
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.filter_list,
                              size: 22, color: SesProjetosTheme.sidebarBg),
                          const SizedBox(width: 8),
                          Text(
                            'Recorte',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      anoField,
                      const SizedBox(height: 10),
                      projField,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Icon(Icons.filter_list,
                          size: 22, color: SesProjetosTheme.sidebarBg),
                      const SizedBox(width: 10),
                      SizedBox(width: 110, child: anoField),
                      const SizedBox(width: 12),
                      Expanded(child: projField),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _nivelCard(int i, IconData icon, String t, String sub) {
    final sel = _nivel == i;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: sel
            ? SesProjetosTheme.sidebarBg.withValues(alpha: 0.08)
            : Colors.white,
        elevation: sel ? 2 : 1,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _nivel = i),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color:
                      sel ? SesProjetosTheme.sidebarBg : Colors.grey.shade300,
                  width: sel ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(icon, color: SesProjetosTheme.sidebarBg),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(sub,
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade700)),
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

  Widget _conteudoNivel() {
    switch (_nivel) {
      case 0:
        return _estrategico();
      case 1:
        return _tatico();
      case 2:
      default:
        return _operacional();
    }
  }

  Widget _estrategico() {
    final base = _filtrados;
    final exec = _filtradosExecucao;
    final estr = base.where((p) => p.projetoEstrategico).length;
    final comGut = base.where((p) => p.gutProduto != null).toList();
    final mediaGut = comGut.isEmpty
        ? 0.0
        : comGut.map((p) => p.gutProduto!).reduce((a, b) => a + b) /
            comGut.length;
    final treesRecorte =
        base.map((p) => _arvores[p.id]).whereType<ProjectTree>();
    final agg = agregarTarefasPortfolio(treesRecorte);
    final pctEntrega =
        agg.total == 0 ? null : (100.0 * agg.concluidas / agg.total);
    final nRiscoLinear = contarProjetosProjecaoAposPrazo(exec, _arvores);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiWrap(
          [
            _KpiData(
              'Projetos (filtro)',
              '${base.length}',
              'No recorte de ano${_filtroProjetoId != null ? ' / projeto' : ''}',
            ),
            _KpiData('Em execução / suspenso / encerrado', '${exec.length}',
                'Com TAP virado projeto'),
            _KpiData(
                'Projetos estratégicos', '$estr', 'Prioridade no portfólio'),
            _KpiData(
              'Média GUT (produto)',
              comGut.isEmpty ? '—' : mediaGut.toStringAsFixed(1),
              'Só projetos com G×U×T preenchidos',
            ),
            _KpiData(
              '% tarefas concluídas',
              pctEntrega == null ? '—' : '${pctEntrega.toStringAsFixed(0)}%',
              agg.total == 0
                  ? 'Sem tarefas no recorte'
                  : '${agg.concluidas} / ${agg.total} no plano',
              progress: pctEntrega == null ? null : pctEntrega / 100.0,
            ),
            _KpiData(
              'Risco (projeção linear)',
              '$nRiscoLinear',
              'Em execução com término projetado após data fim',
              accent: nRiscoLinear > 0
                  ? SesProjetosTheme.danger
                  : SesProjetosTheme.success,
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final sideBySide = c.maxWidth >= 720;
            final pieCard = _card(
              title: 'Distribuição por status',
              child: SizedBox(
                height: sideBySide ? 280 : 240,
                child: _pieStatusComLegenda(base),
              ),
            );
            final barCard = _card(
              title: 'Projetos por tipo',
              child: SizedBox(
                height: sideBySide ? 260 : 220,
                child: _barTipos(base),
              ),
            );
            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: pieCard),
                  const SizedBox(width: 12),
                  Expanded(flex: 6, child: barCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pieCard,
                const SizedBox(height: 12),
                barCard,
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Matriz GUT — prioridade (Gravidade × Urgência × Tendência)',
          subtitle: 'Ordenado pelo produto G×U×T. E = estratégico.',
          child: _tabelaGut(base),
        ),
      ],
    );
  }

  Widget _tatico() {
    final base = _filtradosExecucao;
    final orcamentos = base.where((p) => p.orcamentoEstimado != null).toList();
    final somaOrc =
        orcamentos.fold<double>(0, (s, p) => s + p.orcamentoEstimado!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiWrap(
          [
            _KpiData('Projetos em curso (filtro)', '${base.length}',
                'Execução / suspenso / encerrado'),
            _KpiData('Com orçamento estimado', '${orcamentos.length}',
                'De ${base.length} no recorte'),
            _KpiData(
                'Soma orçamentos',
                somaOrc <= 0 ? '—' : 'R\$ ${somaOrc.toStringAsFixed(0)}',
                'Valores cadastrados no TAP'),
            _KpiData(
                'Estratégicos no recorte',
                '${base.where((p) => p.projetoEstrategico).length}',
                'Demanda maior de governança'),
          ],
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Orçamento estimado por projeto (R\$)',
          subtitle: 'Projetos sem valor aparecem como 0 na barra cinza.',
          child: SizedBox(height: 320, child: _barOrcamento(base)),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Ritmo temporal: tempo decorrido do prazo macro (%)',
          subtitle:
              'Média dos projetos em curso no filtro (hoje vs início–fim do projeto).',
          child: SizedBox(
            height: 240,
            child: _lineTempoMedio(base),
          ),
        ),
      ],
    );
  }

  Widget _operacional() {
    final base = _filtradosExecucao;
    final nRiscoLin = contarProjetosProjecaoAposPrazo(base, _arvores);
    final aggOp = agregarTarefasPortfolio(
        base.map((p) => _arvores[p.id]).whereType<ProjectTree>());
    final pctOp =
        aggOp.total == 0 ? null : 100.0 * aggOp.concluidas / aggOp.total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          title: 'Painel de desempenho e projeção de entregas',
          subtitle:
              'Tarefas com data fim antes de hoje são contadas como “fim vencido” (indicador de atraso potencial).',
          child: Column(
            children: [
              _kpiWrap(
                [
                  _KpiData(
                    'Tarefas totais',
                    '${base.fold<int>(0, (s, p) => s + _contarTarefas(_arvores[p.id]).$1)}',
                    'Plano cadastrado',
                  ),
                  _KpiData(
                    'Com fim vencido',
                    '${base.fold<int>(0, (s, p) => s + _contarTarefas(_arvores[p.id]).$2)}',
                    'Requer replanejamento?',
                  ),
                  _KpiData(
                    'Projetos com alerta',
                    '${base.where((p) {
                      final (_, atr) = _contarTarefas(_arvores[p.id]);
                      return atr > 0;
                    }).length}',
                    'Ao menos uma tarefa vencida',
                  ),
                  _KpiData(
                    'Prazo macro estourado',
                    '${base.where((p) {
                      final h = DateTime.now();
                      final f = DateTime(
                          p.dataFim.year, p.dataFim.month, p.dataFim.day);
                      return f.isBefore(DateTime(h.year, h.month, h.day));
                    }).length}',
                    'Data fim do projeto',
                  ),
                  _KpiData(
                    '% concluído (tarefas)',
                    pctOp == null ? '—' : '${pctOp.toStringAsFixed(0)}%',
                    aggOp.total == 0
                        ? 'Sem tarefas'
                        : '${aggOp.concluidas} / ${aggOp.total}',
                    progress: pctOp == null ? null : pctOp / 100.0,
                  ),
                  _KpiData(
                    'Projeção após prazo',
                    '$nRiscoLin',
                    'Ritmo linear (em execução)',
                    accent: nRiscoLin > 0
                        ? SesProjetosTheme.danger
                        : SesProjetosTheme.success,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Projeção por projeto',
          subtitle:
              'Em telas estreitas cada projeto vira um cartão; em telas largas, use a tabela com rolagem horizontal.',
          child: _projecaoPorProjetoResponsiva(base),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Riscos iniciais (cadastro do TAP)',
          child: _listaRiscosFiltrada(base),
        ),
      ],
    );
  }

  Widget _projecaoPorProjetoResponsiva(List<ProjectModel> base) {
    if (base.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Nenhum projeto em execução, suspenso ou encerrado no recorte.',
          style: TextStyle(color: Colors.grey.shade700, height: 1.4),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 800) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _dataTableProjecao(base),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final p in base) _projecaoCardMobile(p)],
        );
      },
    );
  }

  Widget _badgeStatusOperacional(String texto, {bool alerta = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: alerta
            ? SesProjetosTheme.danger.withValues(alpha: 0.12)
            : SesProjetosTheme.sidebarBg.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: alerta
              ? SesProjetosTheme.danger.withValues(alpha: 0.35)
              : SesProjetosTheme.sidebarBg.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: alerta ? SesProjetosTheme.danger : SesProjetosTheme.sidebarBg,
        ),
      ),
    );
  }

  Widget _projecaoCardMobile(ProjectModel p) {
    final tree = _arvores[p.id];
    final (tot, atr) = _contarTarefas(tree);
    final pctEnt = percentualTarefasConcluidas(tree);
    final h = DateTime.now();
    final f = DateTime(p.dataFim.year, p.dataFim.month, p.dataFim.day);
    final dias = f.difference(DateTime(h.year, h.month, h.day)).inDays;
    final pctT =
        (_pctTempoDecorrido(p) * 100).clamp(0, 100).toStringAsFixed(0);
    final tipo = TipoProjetoPublico.fromDb(p.tipoProjeto);
    final tipoStr =
        tipo == null ? (p.tipoProjeto ?? '—') : TipoProjetoPublico.label(tipo);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.nome,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _badgeStatusOperacional(
                      StatusProjetoPublico.labelPt(p.status)),
                  _badgeStatusOperacional('Tipo: $tipoStr'),
                  if (p.projetoEstrategico) _badgeStatusOperacional('Estratégico'),
                  if (atr > 0)
                    _badgeStatusOperacional('$atr fim venc.', alerta: true),
                ],
              ),
              const SizedBox(height: 10),
              _linhaInfoMobile('Prazo macro (fim)', _fmtDataPt(p.dataFim)),
              _linhaInfoMobile(
                'Dias até o fim',
                dias < 0 ? '$dias (atrasado)' : '$dias',
              ),
              _linhaInfoMobile('Tarefas no plano', '$tot'),
              _linhaInfoMobile(
                '% entregas',
                pctEnt == null ? '—' : '${pctEnt.toStringAsFixed(0)}%',
              ),
              _linhaInfoMobile('% tempo decorrido', '$pctT%'),
              _linhaInfoMobile(
                  'Orçamento TAP', _fmtMoedaResumo(p.orcamentoEstimado)),
              _linhaInfoMobile(
                  'GUT (G×U×T)', p.gutProduto?.toString() ?? '—'),
              if ((p.orgaoUnidade ?? '').trim().isNotEmpty)
                _linhaInfoMobile('Órgão / unidade', p.orgaoUnidade!.trim()),
              const SizedBox(height: 10),
              const Text(
                'Projeção',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: SesProjetosTheme.sidebarBg,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _projecaoPrazo(p, tree),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: Colors.grey.shade800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _linhaInfoMobile(String rotulo, String valor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              rotulo,
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dataTableProjecao(List<ProjectModel> base) {
    return DataTable(
      headingRowColor: WidgetStateProperty.all(const Color(0xFFE8EAF6)),
      columns: const [
        DataColumn(label: Text('Projeto')),
        DataColumn(label: Text('Tipo')),
        DataColumn(label: Text('Status')),
        DataColumn(label: Text('Fim')),
        DataColumn(label: Text('Dias p/ fim')),
        DataColumn(label: Text('Tarefas')),
        DataColumn(label: Text('% entrega')),
        DataColumn(label: Text('Fim venc.')),
        DataColumn(label: Text('% tempo')),
        DataColumn(label: Text('Orçamento')),
        DataColumn(label: Text('Projeção')),
        DataColumn(label: Text('Est.')),
        DataColumn(label: Text('GUT')),
      ],
      rows: [
        for (final p in base)
          () {
            final tree = _arvores[p.id];
            final (tot, atr) = _contarTarefas(tree);
            final pctEnt = percentualTarefasConcluidas(tree);
            final h = DateTime.now();
            final f =
                DateTime(p.dataFim.year, p.dataFim.month, p.dataFim.day);
            final dias =
                f.difference(DateTime(h.year, h.month, h.day)).inDays;
            final pctT = (_pctTempoDecorrido(p) * 100)
                .clamp(0, 100)
                .toStringAsFixed(0);
            final tipo = TipoProjetoPublico.fromDb(p.tipoProjeto);
            final tipoStr = tipo == null
                ? (p.tipoProjeto ?? '—')
                : TipoProjetoPublico.label(tipo);
            return DataRow(
              cells: [
                DataCell(SizedBox(
                  width: 200,
                  child: Text(p.nome, overflow: TextOverflow.ellipsis),
                )),
                DataCell(Text(tipoStr)),
                DataCell(Text(StatusProjetoPublico.labelPt(p.status))),
                DataCell(Text(_fmtDataPt(p.dataFim))),
                DataCell(Text('$dias')),
                DataCell(Text('$tot')),
                DataCell(Text(pctEnt == null
                    ? '—'
                    : '${pctEnt.toStringAsFixed(0)}%')),
                DataCell(Text('$atr')),
                DataCell(Text('$pctT%')),
                DataCell(Text(_fmtMoedaResumo(p.orcamentoEstimado))),
                DataCell(SizedBox(
                  width: 260,
                  child: Text(
                    _projecaoPrazo(p, tree),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                )),
                DataCell(Text(p.projetoEstrategico ? 'Sim' : '—')),
                DataCell(Text(p.gutProduto?.toString() ?? '—')),
              ],
            );
          }(),
      ],
    );
  }

  Widget _listaRiscosFiltrada(List<ProjectModel> base) {
    final comRisco = base.where((p) => p.riscosIniciais.isNotEmpty).toList();
    if (comRisco.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Nenhum risco cadastrado nos projetos do recorte.'),
      );
    }
    return Column(
      children: [
        for (final p in comRisco)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              tileColor: Colors.grey.shade50,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              title: Text(p.nome,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in p.riscosIniciais)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                          '• ${r.descricao} (${r.tipo ?? '—'}) · score ${r.score}'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _pieStatusComLegenda(List<ProjectModel> base) {
    if (base.isEmpty) return const Center(child: Text('Sem dados'));
    final map = _contagemStatus(base);
    final entries = map.entries.toList();
    final colors = [
      Colors.blueGrey,
      SesProjetosTheme.sidebarBg,
      Colors.teal,
      Colors.indigo,
      Colors.orange,
      Colors.brown,
      Colors.redAccent,
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final side = math.min(c.maxWidth, c.maxHeight);
        final radius = (side * 0.34).clamp(24.0, 48.0);
        final hole = radius * 0.48;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Center(
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 1,
                    centerSpaceRadius: hole,
                    sections: [
                      for (var i = 0; i < entries.length; i++)
                        PieChartSectionData(
                          color: colors[i % colors.length],
                          value: entries[i].value.toDouble(),
                          title: '${entries[i].value}',
                          radius: radius,
                          titleStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (var i = 0; i < entries.length; i++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${StatusProjetoPublico.labelPt(entries[i].key)}: ${entries[i].value}',
                        style: const TextStyle(fontSize: 10.5),
                        maxLines: 2,
                        softWrap: true,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _barTipos(List<ProjectModel> base) {
    if (base.isEmpty) return const Center(child: Text('Sem dados'));
    final tipos = <String, int>{};
    for (final p in base) {
      final t = (p.tipoProjeto == null || p.tipoProjeto!.isEmpty)
          ? 'Não informado'
          : p.tipoProjeto!;
      tipos[t] = (tipos[t] ?? 0) + 1;
    }
    final keys = tipos.keys.toList()..sort();
    final vals = tipos.values.toList();
    final maxVal = vals.isEmpty ? 1 : vals.reduce(math.max);
    final maxY = math.max(1, maxVal).toDouble();
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        minY: 0,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY <= 5 ? 1 : null,
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, m) {
                final i = v.toInt();
                if (i < 0 || i >= keys.length) return const SizedBox.shrink();
                final k = keys[i];
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    k.length > 10 ? '${k.substring(0, 8)}…' : k,
                    style: const TextStyle(fontSize: 9),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: maxY <= 6 ? 1 : math.max(1, (maxY / 4).ceilToDouble()),
              getTitlesWidget: (v, m) {
                final i = v.round();
                if ((v - i).abs() > 0.01) return const SizedBox.shrink();
                if (v < 0 || v > maxY + 0.01) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text('$i', style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        barGroups: [
          for (var i = 0; i < keys.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: tipos[keys[i]]!.toDouble(),
                  width: 18,
                  color: SesProjetosTheme.sidebarBg,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _barOrcamento(List<ProjectModel> base) {
    if (base.isEmpty) {
      return const Center(child: Text('Nenhum projeto em curso no filtro'));
    }
    final maxOrc = base.fold<double>(
      0,
      (s, p) => math.max(s, p.orcamentoEstimado ?? 0),
    );
    if (maxOrc <= 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.payments_outlined,
                  size: 44, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                'Sem orçamento estimado no TAP',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${base.length} projeto(s) no recorte — preencha o valor no cadastro '
                'do TAP para visualizar barras comparativas.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final maxY = maxOrc * 1.18;
    final interval = maxY <= 0 ? 1.0 : math.max(maxY / 5, 1.0);
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        minY: 0,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: interval,
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 52,
              getTitlesWidget: (v, m) {
                final i = v.toInt();
                if (i < 0 || i >= base.length) return const SizedBox.shrink();
                final n = base[i].nome;
                final short = n.length > 14 ? '${n.substring(0, 12)}…' : n;
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    short,
                    style: const TextStyle(fontSize: 9, height: 1.1),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 46,
              interval: interval,
              getTitlesWidget: (v, m) {
                if (v < -0.01 || v > maxY + 0.01) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    _fmtEixoReais(v),
                    style: const TextStyle(fontSize: 9.5),
                  ),
                );
              },
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        barGroups: [
          for (var i = 0; i < base.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: base[i].orcamentoEstimado ?? 0,
                  width: math.min(20, 280 / math.max(base.length, 1)),
                  color: base[i].projetoEstrategico
                      ? Colors.deepOrange
                      : SesProjetosTheme.sidebarBg,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _lineTempoMedio(List<ProjectModel> base) {
    if (base.isEmpty) return const Center(child: Text('Sem projetos'));
    final pts = <FlSpot>[];
    for (var i = 0; i < base.length; i++) {
      pts.add(FlSpot(
          i.toDouble(), (_pctTempoDecorrido(base[i]) * 100).clamp(0, 100)));
    }
    final maxX = (base.length - 1).toDouble();
    final padX = base.length <= 1 ? 0.8 : 0.35;
    return LineChart(
      LineChartData(
        minX: -padX,
        maxX: math.max(maxX, 0) + padX,
        minY: 0,
        maxY: 100,
        gridData: const FlGridData(
          show: true,
          horizontalInterval: 25,
          drawVerticalLine: false,
        ),
        lineTouchData: LineTouchData(
          enabled: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touched) {
              return touched.map((LineBarSpot spot) {
                final i = spot.x.round().clamp(0, base.length - 1);
                final n = base[i].nome;
                return LineTooltipItem(
                  '$n\n${spot.y.toStringAsFixed(0)}%',
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                );
              }).toList();
            },
          ),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              interval: base.length > 6 ? (maxX / 4).clamp(1, 99) : 1,
              getTitlesWidget: (v, m) {
                final i = v.round();
                if (i < 0 || i >= base.length) return const SizedBox.shrink();
                final n = base[i].nome;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    n.length > 10 ? '${n.substring(0, 8)}…' : n,
                    style: const TextStyle(fontSize: 8.5),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              interval: 25,
              getTitlesWidget: (v, m) =>
                  Text('${v.toInt()}%', style: const TextStyle(fontSize: 10)),
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          LineChartBarData(
            spots: pts,
            isCurved: base.length > 2,
            color: SesProjetosTheme.sidebarBg,
            barWidth: 3,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, bar, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: SesProjetosTheme.sidebarBg,
                  strokeWidth: 1.5,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabelaGut(List<ProjectModel> base) {
    final sorted = [...base]..sort((a, b) {
        final ga = a.gutProduto ?? -1;
        final gb = b.gutProduto ?? -1;
        return gb.compareTo(ga);
      });
    String tipoLabel(ProjectModel p) {
      final e = TipoProjetoPublico.fromDb(p.tipoProjeto);
      return e == null ? (p.tipoProjeto ?? '—') : TipoProjetoPublico.label(e);
    }

    return LayoutBuilder(
      builder: (context, c) {
        final dense = c.maxWidth < 640;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              headingRowHeight: dense ? 44 : 48,
              dataRowMinHeight: dense ? 40 : 44,
              dataRowMaxHeight: dense ? 52 : 64,
              headingRowColor:
                  WidgetStateProperty.all(const Color(0xFFE8EAF6)),
              columns: const [
                DataColumn(label: Text('Projeto')),
                DataColumn(label: Text('Tipo')),
                DataColumn(label: Text('Início')),
                DataColumn(label: Text('Fim')),
                DataColumn(label: Text('Orçamento')),
                DataColumn(label: Text('Estrat.')),
                DataColumn(label: Text('G')),
                DataColumn(label: Text('U')),
                DataColumn(label: Text('T')),
                DataColumn(label: Text('G×U×T')),
                DataColumn(label: Text('Status')),
              ],
              rows: [
                for (final p in sorted.take(50))
                  DataRow(
                    color: WidgetStateProperty.all(
                      p.projetoEstrategico ? Colors.orange.shade50 : null,
                    ),
                    cells: [
                      DataCell(
                        SizedBox(
                          width: dense ? 160 : 220,
                          child: Text(
                            p.nome,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          ),
                        ),
                      ),
                      DataCell(Text(tipoLabel(p))),
                      DataCell(Text(_fmtDataPt(p.dataInicio))),
                      DataCell(Text(_fmtDataPt(p.dataFim))),
                      DataCell(Text(_fmtMoedaResumo(p.orcamentoEstimado))),
                      DataCell(Text(p.projetoEstrategico ? 'Sim' : 'Não')),
                      DataCell(Text(p.gutGravidade?.toString() ?? '—')),
                      DataCell(Text(p.gutUrgencia?.toString() ?? '—')),
                      DataCell(Text(p.gutTendencia?.toString() ?? '—')),
                      DataCell(Text(p.gutProduto?.toString() ?? '—')),
                      DataCell(
                        Text(
                          StatusProjetoPublico.labelPt(p.status),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _card(
      {required String title, String? subtitle, required Widget child}) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Color(0xFF0F172A)),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                    fontSize: 12, height: 1.35, color: Colors.grey.shade700),
              ),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  /// Grade responsiva (1 / 2 / 3 colunas) — evita overflow em telas estreitas.
  Widget _kpiWrap(List<_KpiData> items) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 10.0;
        final w = c.maxWidth;
        final cols = w > 960 ? 3 : (w > 520 ? 2 : 1);
        final cellW = cols <= 1 ? w : (w - (cols - 1) * gap) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final k in items) SizedBox(width: cellW, child: _kpiTile(k))
          ],
        );
      },
    );
  }

  Widget _kpiTile(_KpiData d) {
    final accent = d.accent ?? SesProjetosTheme.sidebarBg;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            SesProjetosTheme.sidebarBg.withValues(alpha: 0.04),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: 20,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  d.titulo,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                      height: 1.25),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            d.valor,
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          Text(
            d.sub,
            style: TextStyle(
                fontSize: 10.5, height: 1.3, color: Colors.grey.shade700),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          if (d.progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: d.progress!.clamp(0, 1),
                minHeight: 4,
                backgroundColor: accent.withValues(alpha: 0.12),
                color: accent,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiData {
  _KpiData(
    this.titulo,
    this.valor,
    this.sub, {
    this.progress,
    this.accent,
  });
  final String titulo;
  final String valor;
  final String sub;
  final double? progress;
  final Color? accent;
}
