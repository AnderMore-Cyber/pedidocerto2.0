import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import 'ses_projetos_theme.dart';

/// Detalhe do projeto: cabeçalho azul, abas (mock SES) e conteúdos com dados reais + complementos locais.
class ProjetoWorkspaceScreen extends StatefulWidget {
  const ProjetoWorkspaceScreen({
    super.key,
    required this.projetoId,
    this.usuarioLogado,
    this.initialTab = 0,
  });

  final String projetoId;
  final UsuarioModel? usuarioLogado;
  /// 0 Visão geral … 7 Comentários
  final int initialTab;

  @override
  State<ProjetoWorkspaceScreen> createState() => _ProjetoWorkspaceScreenState();
}

class _ProjetoWorkspaceScreenState extends State<ProjetoWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  final _repo = GestaoProjetosRepository();
  final _userRepo = UsuarioRepository();

  late TabController _tabController;
  ProjectTree? _tree;
  ProjectModel? _project;
  String? _gerenteNome;
  bool _loading = true;
  int? _riskSelected;

  final _comentarios = <_ComentarioLocal>[];
  final _comentarioCtrl = TextEditingController();

  static const _tabLabels = [
    'Visão geral',
    'Tarefas',
    'Kanban',
    'Riscos',
    'KPIs',
    'Análise MAE',
    'Histórico',
    'Comentários',
  ];

  @override
  void initState() {
    super.initState();
    final idx = widget.initialTab.clamp(0, _tabLabels.length - 1);
    _tabController = TabController(length: _tabLabels.length, vsync: this, initialIndex: idx);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _comentarioCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = await _repo.getProjetoPorId(widget.projetoId);
      final tree = await _repo.carregarArvoreProjeto(widget.projetoId);
      String? gn;
      if (p?.gerenteProjetoId != null) {
        final u = await _userRepo.getUsuarioById(p!.gerenteProjetoId!);
        gn = u?.nome;
      }
      if (mounted) {
        setState(() {
          _project = p;
          _tree = tree;
          _gerenteNome = gn;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _progress {
    final t = _tree;
    if (t == null || t.totalTarefas == 0) return 0;
    return t.tarefasConcluidas / t.totalTarefas;
  }

  List<_TaskFlat> get _tasksFlat {
    final tree = _tree;
    if (tree == null) return [];
    final out = <_TaskFlat>[];
    for (final a in tree.areas) {
      for (final d in a.demands) {
        for (final task in d.tasks) {
          out.add(_TaskFlat(
            areaNome: a.area.nome,
            demandNome: d.demand.nome,
            task: task,
          ));
        }
      }
    }
    out.sort((a, b) => a.task.dataFim.compareTo(b.task.dataFim));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final proj = _project;
    if (proj == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Projeto')),
        body: const Center(child: Text('Projeto não encontrado.')),
      );
    }

    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final hoje = DateTime.now();
    final diasRest = proj.dataFim.difference(DateTime(hoje.year, hoje.month, hoje.day)).inDays;
    final progPct = (_progress * 100).round();
    final orcPct = proj.orcamentoEstimado != null && proj.orcamentoEstimado! > 0
        ? (progPct.clamp(0, 100))
        : 66;
    final riscoCount = proj.riscosIniciais.length;

    return Scaffold(
      backgroundColor: SesProjetosTheme.pageBg,
      appBar: AppBar(
        backgroundColor: SesProjetosTheme.cardWhite,
        foregroundColor: Colors.black87,
        elevation: 0,
        title: const Text('SES Projetos'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heroHeader(
            context,
            proj: proj,
            df: df,
            diasRest: diasRest,
            progPct: progPct,
            orcPct: orcPct,
            riscoCount: riscoCount,
          ),
          Material(
            color: SesProjetosTheme.cardWhite,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: SesProjetosTheme.sidebarBg,
              unselectedLabelColor: Colors.grey.shade600,
              indicatorColor: SesProjetosTheme.sidebarBg,
              tabs: [for (final l in _tabLabels) Tab(text: l)],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _tabVisaoGeral(proj, progPct),
                _tabTarefas(),
                _tabKanban(),
                _tabRiscos(proj),
                _tabKpis(progPct),
                _tabMae(),
                _tabHistorico(),
                _tabComentarios(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroHeader(
    BuildContext context, {
    required ProjectModel proj,
    required DateFormat df,
    required int diasRest,
    required int progPct,
    required int orcPct,
    required int riscoCount,
  }) {
    final alerta = diasRest < 30 && proj.status == StatusProjetoPublico.emExecucao;
    return LayoutBuilder(
      builder: (context, c) {
        final narrow = c.maxWidth < 720;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(narrow ? 12 : 20, 16, narrow ? 12 : 20, 12),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [SesProjetosTheme.headerHero, Color(0xFF243B6B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Projetos › ${proj.nome}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (narrow)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ring(progPct),
                    const SizedBox(height: 12),
                    _heroTextBlock(context, proj, df, diasRest),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ring(progPct),
                    const SizedBox(width: 20),
                    Expanded(child: _heroTextBlock(context, proj, df, diasRest)),
                    const SizedBox(width: 12),
                    _heroKpis(progPct, riscoCount, orcPct),
                  ],
                ),
              if (narrow) ...[
                const SizedBox(height: 12),
                _heroKpis(progPct, riscoCount, orcPct),
              ],
              if (alerta) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: SesProjetosTheme.accentOrange.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange.shade900, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Projeção: risco de atraso — revise o cronograma',
                          style: TextStyle(color: Colors.orange.shade900, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _ring(int pct) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: pct / 100.0),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        return SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 100,
                height: 100,
                child: CircularProgressIndicator(
                  value: v,
                  strokeWidth: 8,
                  backgroundColor: Colors.white24,
                  color: Colors.white,
                ),
              ),
              Text(
                '${(v * 100).round()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroTextBlock(
    BuildContext context,
    ProjectModel proj,
    DateFormat df,
    int diasRest,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                proj.nome,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: SesProjetosTheme.success.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                StatusProjetoPublico.labelPt(proj.status),
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          proj.descricao ?? proj.escopo ?? proj.objetivos ?? '—',
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.9), height: 1.35),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _meta('Início', df.format(proj.dataInicio)),
            _meta('Prazo previsto', df.format(proj.dataFim)),
            _meta(
              'Dias restantes',
              diasRest < 0 ? 'Encerrado' : '$diasRest',
            ),
            _meta('Responsável', _gerenteNome ?? '—'),
          ],
        ),
      ],
    );
  }

  Widget _meta(String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
        Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _heroKpis(int progPct, int riscoCount, int orcPct) {
    Widget card(IconData i, String t, String v) {
      return Container(
        width: 120,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(i, color: Colors.white70, size: 20),
            const SizedBox(height: 8),
            Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
            Text(t, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11)),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        card(Icons.checklist, 'Tarefas', '${_tree?.tarefasConcluidas ?? 0}/${_tree?.totalTarefas ?? 0}'),
        const SizedBox(height: 8),
        card(Icons.warning_amber_outlined, 'Riscos', '$riscoCount'),
        const SizedBox(height: 8),
        card(Icons.pie_chart_outline, 'Budget', '$orcPct%'),
      ],
    );
  }

  Widget _tabVisaoGeral(ProjectModel proj, int progPct) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Resumo',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Progresso físico estimado pelas tarefas: $progPct%. '
            'Tipo: ${TipoProjetoPublico.label(TipoProjetoPublico.fromDb(proj.tipoProjeto) ?? TipoProjetoPublico.outros)}.',
            style: TextStyle(color: Colors.grey.shade800, height: 1.4),
          ),
          if ((proj.alinhamentoEstrategico ?? '').isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Alinhamento estratégico', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(proj.alinhamentoEstrategico!),
          ],
        ],
      ),
    );
  }

  Widget _tabTarefas() {
    final list = _tasksFlat;
    if (list.isEmpty) {
      return const Center(child: Text('Nenhuma tarefa cadastrada.'));
    }
    final df = DateFormat('dd MMM', 'pt_BR');
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final tf = list[i];
        final t = tf.task;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          elevation: 1,
          child: ListTile(
            title: Text(t.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${tf.areaNome} › ${tf.demandNome}'),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_statusLabel(t.status), style: const TextStyle(fontSize: 12)),
                Text(df.format(t.dataFim), style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tabKanban() {
    final list = _tasksFlat;
    final aFazer = list.where((e) => e.task.status == TaskStatusProjeto.aberta).toList();
    final and = list.where((e) => e.task.status == TaskStatusProjeto.emAndamento).toList();
    final done = list.where((e) => e.task.status == TaskStatusProjeto.concluida).toList();

    return LayoutBuilder(
      builder: (context, c) {
        final horizontal = c.maxWidth > 900;
        final children = [
          _kanbanCol('A fazer', aFazer),
          _kanbanCol('Em andamento', and),
          _kanbanCol('Revisão', const []),
          _kanbanCol('Concluído', done),
        ];
        if (horizontal) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final w in children)
                  SizedBox(width: 260, child: Padding(padding: const EdgeInsets.only(right: 12), child: w)),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [for (final w in children) Padding(padding: const EdgeInsets.only(bottom: 16), child: w)],
        );
      },
    );
  }

  Widget _kanbanCol(String title, List<_TaskFlat> tasks) {
    final df = DateFormat('dd MMM', 'pt_BR');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$title (${tasks.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Nenhuma tarefa',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              )
            else
              ...tasks.map(
                (tf) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: SesProjetosTheme.pageBg,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tf.task.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _prioBadge(tf.task.titulo),
                              const Spacer(),
                              Text(df.format(tf.task.dataFim), style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _prioBadge(String title) {
    final p = title.hashCode.abs() % 3;
    final (label, color) = switch (p) {
      0 => ('Crítica', SesProjetosTheme.danger),
      1 => ('Alta', SesProjetosTheme.accentOrange),
      _ => ('Média', SesProjetosTheme.sidebarActive),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _tabRiscos(ProjectModel proj) {
    final risks = proj.riscosIniciais;
    if (risks.isEmpty) {
      return const Center(child: Text('Nenhum risco no termo de abertura.'));
    }

    return LayoutBuilder(
      builder: (context, c) {
        final sideBySide = c.maxWidth > 900;
        final matrix = _riskMatrix(risks);
        final list = _riskList(risks);
        if (sideBySide) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: matrix),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: list),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [matrix, const SizedBox(height: 16), list],
          ),
        );
      },
    );
  }

  Widget _riskMatrix(List<ProjetoRiscoInicial> risks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Matriz de riscos 5×5', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        _riskLegend(),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 1,
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5),
            itemCount: 25,
            itemBuilder: (context, i) {
              final col = i % 5;
              final row = 4 - (i ~/ 5);
              final impact = col + 1;
              final prob = row + 1;
              final score = prob * impact;
              final color = _riskColor(score);
              return GestureDetector(
                onTap: () {},
                child: Container(
                  margin: const EdgeInsets.all(1),
                  decoration: BoxDecoration(
                    color: color,
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Text(
                          '$score',
                          style: TextStyle(
                            fontSize: 10,
                            color: score > 12 ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      ...List<Widget>.generate(risks.length, (ri) {
                        final r = risks[ri];
                        final p = r.probabilidade ?? (1 + r.descricao.hashCode.abs() % 5);
                        final im = r.impacto ?? (1 + (r.descricao.hashCode ~/ 7).abs() % 5);
                        if (p != prob || im != impact) return const SizedBox.shrink();
                        final sel = _riskSelected == ri;
                        return Positioned(
                          right: 2,
                          top: 2,
                          child: GestureDetector(
                            onTap: () => setState(() => _riskSelected = ri),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: sel ? Colors.white : Colors.red.shade700,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: sel ? 2 : 0),
                              ),
                              child: Text(
                                '${ri + 1}',
                                style: TextStyle(
                                  color: sel ? Colors.red : Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Color _riskColor(int score) {
    if (score <= 4) return Colors.green.shade300;
    if (score <= 9) return Colors.yellow.shade400;
    if (score <= 16) return Colors.orange.shade400;
    return Colors.red.shade400;
  }

  Widget _riskLegend() {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        _leg('Baixo 1–4', Colors.green.shade300),
        _leg('Moderado 5–9', Colors.yellow.shade400),
        _leg('Alto 10–16', Colors.orange.shade400),
        _leg('Crítico 17–25', Colors.red.shade400),
      ],
    );
  }

  Widget _leg(String t, Color c) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _riskList(List<ProjetoRiscoInicial> risks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Lista de riscos', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...List.generate(risks.length, (i) {
          final r = risks[i];
          final p = r.probabilidade ?? (1 + r.descricao.hashCode.abs() % 5);
          final im = r.impacto ?? (1 + (r.descricao.hashCode ~/ 7).abs() % 5);
          final st = (r.status ?? 'aberto').toLowerCase();
          final aberto = st != 'mitigado';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.white,
              elevation: 1,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _riskSelected = i),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: aberto ? SesProjetosTheme.danger : SesProjetosTheme.success,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Risco ${i + 1}',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            aberto ? 'Aberto' : 'Mitigado',
                            style: TextStyle(
                              color: aberto ? SesProjetosTheme.danger : SesProjetosTheme.success,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(r.descricao, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        'Prob: $p — Impacto: $im — ${r.tipo ?? '—'}',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _tabKpis(int progFisico) {
    final metaFis = 70.0;
    final metaFin = 65.0;
    final metaPrazo = 75.0;
    final metaQ = 90.0;
    final fin = (progFisico * 0.99).clamp(0, 100).toDouble();
    final prazo = (progFisico * 1.07).clamp(0, 100).toDouble();
    final qual = 94.0;

    final data = [
      _KpiData('Execução física', progFisico.toDouble(), metaFis, progFisico >= metaFis),
      _KpiData('Execução financeira', fin, metaFin, fin >= metaFin),
      _KpiData('Prazo cumprido', prazo, metaPrazo, prazo >= metaPrazo),
      _KpiData('Qualidade (QA)', qual, metaQ, qual >= metaQ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, c) {
          final n = c.maxWidth > 1000 ? 4 : (c.maxWidth > 600 ? 2 : 1);
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: n,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.25,
            ),
            itemCount: data.length,
            itemBuilder: (context, i) => _kpiCard(data[i]),
          );
        },
      ),
    );
  }

  Widget _kpiCard(_KpiData d) {
    final ratio = (d.valor / d.meta).clamp(0.0, 1.5);
    final ok = d.valor >= d.meta;
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(d.nome, style: const TextStyle(fontWeight: FontWeight.w700))),
                Icon(
                  d.trendUp ? Icons.trending_up : Icons.trending_down,
                  color: d.trendUp ? SesProjetosTheme.success : SesProjetosTheme.danger,
                  size: 20,
                ),
              ],
            ),
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: d.valor),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) {
                return Text(
                  '${v.toStringAsFixed(1)}%',
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                );
              },
            ),
            Text('Meta: ${d.meta.toStringAsFixed(0)}%', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio.clamp(0, 1)),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 8,
                    backgroundColor: Colors.grey.shade300,
                    color: ok ? SesProjetosTheme.success : SesProjetosTheme.accentOrange,
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Text(
              '${((d.valor / d.meta) * 100).round()}% da meta',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabMae() {
    final list = _tasksFlat;
    final alta = list.where((e) => e.task.status != TaskStatusProjeto.concluida).take(2).toList();
    final medio = list.where((e) => e.task.status == TaskStatusProjeto.aberta).take(2).toList();
    final bom = list.where((e) => e.task.status == TaskStatusProjeto.concluida).take(2).toList();

    Widget col(String t, Color bg, List<_TaskFlat> items) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: bg.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: bg)),
            const SizedBox(height: 8),
            ...items.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${e.task.titulo}', style: const TextStyle(fontSize: 13)),
              ),
            ),
            if (items.isEmpty) Text('—', style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.track_changes, color: SesProjetosTheme.sidebarBg),
              const SizedBox(width: 8),
              Text(
                'Monitor MAE — Análise de foco',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          Text(
            'Onde devemos concentrar esforços neste projeto agora?',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final row = c.maxWidth > 800;
              final blocks = [
                col('Alta prioridade', SesProjetosTheme.danger, alta),
                col('Médio prazo', SesProjetosTheme.accentOrange, medio),
                col('Em bom andamento', SesProjetosTheme.success, bom),
              ];
              if (row) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: blocks[i]),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    blocks[i],
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline, color: Colors.amber.shade900),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Recomendação MAE: projeto em acompanhamento. Mantenha o ritmo e monitore riscos abertos; '
                    'atualize o progresso semanalmente.',
                    style: TextStyle(color: Colors.grey.shade900, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabHistorico() {
    final entries = [
      _Hist('Atualização de progresso', 'Progresso consolidado pelas tarefas. ${_tree?.tarefasConcluidas ?? 0} concluídas.',
          _gerenteNome ?? 'Equipe', DateTime.now()),
      _Hist('Alerta de prazo', 'Verifique tarefas com data próxima ao fim do projeto.', 'Sistema', DateTime.now().subtract(const Duration(days: 2))),
      _Hist('Projeto criado', 'Registro conforme termo de abertura.', 'Admin SES', _project?.dataInicio ?? DateTime.now()),
    ];
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: i == 0 ? SesProjetosTheme.sidebarBg : Colors.grey.shade400,
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (i < entries.length - 1) Container(width: 2, height: 48, color: Colors.grey.shade300),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(e.texto, style: TextStyle(color: Colors.grey.shade800, height: 1.35)),
                    const SizedBox(height: 6),
                    Text('${e.autor} · ${df.format(e.quando)}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tabComentarios() {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _comentarios.length,
            itemBuilder: (context, i) {
              final c = _comentarios[i];
              final df = DateFormat('dd/MM/yyyy', 'pt_BR');
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: SesProjetosTheme.sidebarBg.withValues(alpha: 0.2),
                      child: Text(c.iniciais, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(c.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                              const Spacer(),
                              Text(df.format(c.data), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(c.texto),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Material(
          color: Colors.white,
          elevation: 4,
          child: Padding(
            padding: EdgeInsets.only(
              left: 12,
              right: 12,
              top: 8,
              bottom: 8 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _comentarioCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Escreva um comentário…',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    minLines: 1,
                    maxLines: 3,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  color: SesProjetosTheme.sidebarBg,
                  onPressed: () {
                    final t = _comentarioCtrl.text.trim();
                    if (t.isEmpty) return;
                    setState(() {
                      _comentarios.add(
                        _ComentarioLocal(
                          nome: widget.usuarioLogado?.nome ?? 'Usuário',
                          texto: t,
                          data: DateTime.now(),
                        ),
                      );
                      _comentarioCtrl.clear();
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _statusLabel(TaskStatusProjeto s) {
    switch (s) {
      case TaskStatusProjeto.aberta:
        return 'A fazer';
      case TaskStatusProjeto.emAndamento:
        return 'Em andamento';
      case TaskStatusProjeto.concluida:
        return 'Concluída';
    }
  }
}

class _TaskFlat {
  _TaskFlat({required this.areaNome, required this.demandNome, required this.task});
  final String areaNome;
  final String demandNome;
  final TaskProjetoModel task;
}

class _KpiData {
  _KpiData(this.nome, this.valor, this.meta, this.trendUp);
  final String nome;
  final double valor;
  final double meta;
  final bool trendUp;
}

class _ComentarioLocal {
  _ComentarioLocal({required this.nome, required this.texto, required this.data});
  final String nome;
  final String texto;
  final DateTime data;
  String get iniciais {
    final p = nome.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).toList();
    if (p.isEmpty) return '?';
    return p.map((e) => e[0].toUpperCase()).join();
  }
}

class _Hist {
  _Hist(this.titulo, this.texto, this.autor, this.quando);
  final String titulo;
  final String texto;
  final String autor;
  final DateTime quando;
}
