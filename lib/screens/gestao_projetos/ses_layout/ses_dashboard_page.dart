import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/gestao_projetos/services/projeto_portfolio_metrics.dart';
import 'projeto_workspace_screen.dart';
import 'ses_projetos_theme.dart';

/// Painel: KPIs no topo e listagem de projetos abaixo (filtros + tabela).
class SesDashboardPage extends StatefulWidget {
  const SesDashboardPage({super.key});

  @override
  State<SesDashboardPage> createState() => _SesDashboardPageState();
}

class _SesDashboardPageState extends State<SesDashboardPage> {
  final _repo = GestaoProjetosRepository();
  final _busca = TextEditingController();

  List<ProjectModel> _todos = [];
  Map<String, ProjectTree> _arvores = {};
  List<ProjectModel> _lista = [];
  bool _loading = true;
  bool _loadingLista = false;
  String? _erroLista;

  TipoProjetoPublico? _filtroTipo;
  StatusProjetoPublico? _filtroStatus;

  @override
  void initState() {
    super.initState();
    _refreshTudo();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _refreshTudo() async {
    setState(() {
      _loading = true;
      _erroLista = null;
    });
    try {
      final all = await _repo.listarProjetos();
      List<ProjectTree> trees = [];
      try {
        trees = await _repo.carregarArvoreCompleta();
      } catch (_) {
        /* árvore opcional para KPIs — lista de projetos segue disponível */
      }
      if (!mounted) return;
      setState(() {
        _todos = all;
        _arvores = {for (final t in trees) t.project.id: t};
      });
      await _carregarLista();
    } catch (e) {
      if (mounted) {
        setState(() => _erroLista = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Só permite excluir do painel projetos ainda não em execução (rascunho / em análise).
  bool _podeExcluirNoPainel(ProjectModel p) {
    return p.status == StatusProjetoPublico.rascunho ||
        p.status == StatusProjetoPublico.emAnalise;
  }

  Future<void> _confirmarExcluirProjeto(ProjectModel p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir projeto?'),
        content: Text(
          'O projeto "${p.nome}" sairá do portfólio (exclusão lógica). '
          'Esta ação não pode ser desfeita pelo painel.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.excluirProjetoSoft(p.id);
      await _refreshTudo();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Projeto excluído.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível excluir: $e')),
        );
      }
    }
  }

  Future<void> _carregarLista() async {
    setState(() {
      _loadingLista = true;
      _erroLista = null;
    });
    try {
      final list = await _repo.listarProjetos(
        tipoProjeto: _filtroTipo?.dbValue,
        status: _filtroStatus,
        buscaNome: _busca.text.trim().isEmpty ? null : _busca.text.trim(),
      );
      if (mounted) {
        setState(() {
          _lista = list;
          _loadingLista = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erroLista = e.toString();
          _loadingLista = false;
        });
      }
    }
  }

  String _tipoLabel(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  Map<StatusProjetoPublico, int> _contagemPorStatus() {
    final m = <StatusProjetoPublico, int>{};
    for (final p in _todos) {
      m[p.status] = (m[p.status] ?? 0) + 1;
    }
    return m;
  }

  /// KPIs em [Wrap]: altura intrínseca por card (evita overflow do [GridView]).
  Widget _kpiWrap({
    required double maxWidth,
    required int totalPortf,
    required int emExec,
    required ({int total, int concluidas}) agg,
    required double? pctPortfolio,
    required double? mediaExec,
    required int nRisco,
  }) {
    const gap = 12.0;
    final cols = maxWidth > 900 ? 4 : (maxWidth > 520 ? 2 : 1);
    final cardW = cols <= 1 ? maxWidth : (maxWidth - (cols - 1) * gap) / cols;
    Widget cell(Widget child) => SizedBox(width: cardW, child: child);
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        cell(
          _metricCard(
            icon: Icons.folder_special_outlined,
            accent: const Color(0xFF3949AB),
            titulo: 'Projetos no portfólio',
            valor: '$totalPortf',
            subtitulo: 'Ativos (exclui rascunhos) · $emExec em execução',
          ),
        ),
        cell(
          _metricCard(
            icon: Icons.task_alt_outlined,
            accent: const Color(0xFF00838F),
            titulo: 'Tarefas concluídas',
            valor: agg.total == 0 ? '—' : '${pctPortfolio!.toStringAsFixed(0)}%',
            subtitulo: agg.total == 0
                ? 'Cadastre o TAP para acompanhar o progresso'
                : '${agg.concluidas} de ${agg.total} tarefas no portfólio',
            progress: pctPortfolio == null ? null : pctPortfolio / 100.0,
          ),
        ),
        cell(
          _metricCard(
            icon: Icons.speed_outlined,
            accent: const Color(0xFF6A1B9A),
            titulo: 'Média em execução',
            valor: mediaExec == null ? '—' : '${mediaExec.toStringAsFixed(0)}%',
            subtitulo: mediaExec == null
                ? 'Sem tarefas em projetos em execução'
                : 'Progresso médio (tarefas) nos projetos em execução',
          ),
        ),
        cell(
          _metricCard(
            icon: Icons.warning_amber_rounded,
            accent: nRisco > 0 ? SesProjetosTheme.danger : SesProjetosTheme.success,
            titulo: 'Risco de atraso (projeção)',
            valor: '$nRisco',
            subtitulo: nRisco == 0
                ? 'Nenhum projeto em execução com projeção após o prazo'
                : 'Projeto(s) em execução com término projetado após a data fim',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _todos.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final totalPortf = _todos.where((p) => p.status != StatusProjetoPublico.rascunho).length;
    final emExec = _todos.where((p) => p.status == StatusProjetoPublico.emExecucao).length;
    final aprov = _todos.where((p) => p.status == StatusProjetoPublico.aprovado).length;
    final rasc = _todos.where((p) => p.status == StatusProjetoPublico.rascunho).length;
    final agg = agregarTarefasPortfolio(_arvores.values);
    final pctPortfolio = agg.total == 0 ? null : 100.0 * agg.concluidas / agg.total;
    final mediaExec = mediaPercentualEmExecucaoComTarefas(_todos, _arvores);
    final nRisco = contarProjetosProjecaoAposPrazo(_todos, _arvores);
    final statusMap = _contagemPorStatus();

    return LayoutBuilder(
      builder: (context, c) {
        final padH = 20.0;
        final contentW = (c.maxWidth - padH * 2).clamp(0.0, 1100.0);
        final wideInsight = contentW >= 720;
        final kpiStrip = _kpiWrap(
          maxWidth: contentW,
          totalPortf: totalPortf,
          emExec: emExec,
          agg: agg,
          pctPortfolio: pctPortfolio,
          mediaExec: mediaExec,
          nRisco: nRisco,
        );

        return RefreshIndicator(
          onRefresh: _refreshTudo,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dashboard',
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Visão geral do portfólio de projetos SES-MT.',
                                style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          onPressed: _refreshTudo,
                          icon: const Icon(Icons.refresh),
                          tooltip: 'Atualizar painel',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (wideInsight)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 12,
                            child: LayoutBuilder(
                              builder: (ctx, bc) => _kpiWrap(
                                maxWidth: bc.maxWidth,
                                totalPortf: totalPortf,
                                emExec: emExec,
                                agg: agg,
                                pctPortfolio: pctPortfolio,
                                mediaExec: mediaExec,
                                nRisco: nRisco,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 7,
                            child: _distribuicaoStatusCard(
                              context,
                              statusMap,
                              aprov,
                              rasc,
                              sideBySideKpis: true,
                            ),
                          ),
                        ],
                      )
                    else ...[
                      kpiStrip,
                      const SizedBox(height: 12),
                      _distribuicaoStatusCard(
                        context,
                        statusMap,
                        aprov,
                        rasc,
                        sideBySideKpis: false,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _resumoPipeline(context, aprov, rasc),
                    const SizedBox(height: 20),
                    Text(
                      'Projetos',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Filtre por nome, tipo ou status e abra o workspace. '
                      'Projetos em rascunho ou em análise podem ser excluídos (ícone da lixeira).',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (ctx, bc) {
                        final fullW = bc.maxWidth >= 520;
                        final fieldDeco = InputDecoration(
                          filled: true,
                          fillColor: SesProjetosTheme.cardWhite,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                        );
                        final nomeField = TextField(
                          controller: _busca,
                          decoration: fieldDeco.copyWith(
                            labelText: 'Nome',
                            prefixIcon: const Icon(Icons.search, size: 20),
                          ),
                          onSubmitted: (_) => _carregarLista(),
                        );
                        final tipoDd = DropdownButtonFormField<TipoProjetoPublico?>(
                          decoration: fieldDeco.copyWith(labelText: 'Tipo'),
                          initialValue: _filtroTipo,
                          items: [
                            const DropdownMenuItem<TipoProjetoPublico?>(value: null, child: Text('Todos')),
                            ...TipoProjetoPublico.values.map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(TipoProjetoPublico.label(t)),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() => _filtroTipo = v);
                            _carregarLista();
                          },
                        );
                        final statusDd = DropdownButtonFormField<StatusProjetoPublico?>(
                          decoration: fieldDeco.copyWith(labelText: 'Status'),
                          initialValue: _filtroStatus,
                          items: [
                            const DropdownMenuItem<StatusProjetoPublico?>(value: null, child: Text('Todos')),
                            ...StatusProjetoPublico.values.map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(StatusProjetoPublico.labelPt(s)),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() => _filtroStatus = v);
                            _carregarLista();
                          },
                        );
                        final aplicar = FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SesProjetosTheme.sidebarBg,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          ),
                          onPressed: _loadingLista ? null : _carregarLista,
                          icon: const Icon(Icons.filter_alt_outlined, size: 18),
                          label: const Text('Aplicar'),
                        );
                        if (fullW) {
                          return Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(width: 200, child: nomeField),
                              SizedBox(width: 160, child: tipoDd),
                              SizedBox(width: 180, child: statusDd),
                              aplicar,
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            nomeField,
                            const SizedBox(height: 10),
                            tipoDd,
                            const SizedBox(height: 10),
                            statusDd,
                            const SizedBox(height: 10),
                            aplicar,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    if (_erroLista != null)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(_erroLista!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      )
                    else if (_lista.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.folder_off_outlined, size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              Text(
                                'Nenhum projeto encontrado com os filtros atuais.',
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _lista.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _projetoListCard(context, _lista[i]),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _metricCard({
    required IconData icon,
    required Color accent,
    required String titulo,
    required String valor,
    required String subtitulo,
    double? progress,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            SesProjetosTheme.cardWhite,
            const Color(0xFFF8FAFC),
          ],
        ),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.07),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              valor,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.05,
                color: Color(0xFF0F172A),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              titulo,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF334155)),
            ),
            const SizedBox(height: 2),
            Text(
              subtitulo,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, height: 1.3, color: Colors.grey.shade600),
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: accent.withValues(alpha: 0.12),
                  color: accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _distribuicaoStatusCard(
    BuildContext context,
    Map<StatusProjetoPublico, int> map,
    int aprov,
    int rasc, {
    required bool sideBySideKpis,
  }) {
    final entries = map.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    const colors = [
      Color(0xFF3949AB),
      Color(0xFF00897B),
      Color(0xFF6A1B9A),
      Color(0xFFEF6C00),
      Color(0xFF5D4037),
      Color(0xFFC62828),
      Color(0xFF546E7A),
    ];
    final pieSize = sideBySideKpis ? 118.0 : 140.0;
    final pie = SizedBox(
      width: pieSize,
      height: pieSize,
      child: PieChart(
        PieChartData(
          sectionsSpace: 1,
          centerSpaceRadius: sideBySideKpis ? 22 : 26,
          sections: [
            for (var i = 0; i < entries.length; i++)
              PieChartSectionData(
                color: colors[i % colors.length],
                value: entries[i].value.toDouble(),
                title: '${entries[i].value}',
                radius: sideBySideKpis ? 34 : 38,
                titleStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
    final legend = Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (var i = 0; i < entries.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: colors[i % colors.length],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${StatusProjetoPublico.labelPt(entries[i].key)} (${entries[i].value})',
                style: TextStyle(fontSize: 9.5, color: Colors.grey.shade800),
              ),
            ],
          ),
      ],
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Status do portfólio',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
        ),
        const SizedBox(height: 2),
        Text(
          '$aprov aprovados · $rasc rascunhos',
          style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
        ),
      ],
    );
    Widget body;
    if (entries.isEmpty) {
      body = const Center(child: Text('Sem projetos'));
    } else if (sideBySideKpis) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              pie,
              const SizedBox(width: 10),
              Expanded(child: legend),
            ],
          ),
        ],
      );
    } else {
      body = LayoutBuilder(
        builder: (ctx, bc) {
          final useRow = bc.maxWidth >= 400;
          if (useRow) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pie,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      header,
                      const SizedBox(height: 8),
                      legend,
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              header,
              const SizedBox(height: 8),
              Center(child: pie),
              const SizedBox(height: 8),
              legend,
            ],
          );
        },
      );
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: SesProjetosTheme.cardWhite,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: body,
    );
  }

  Widget _resumoPipeline(BuildContext context, int aprov, int rasc) {
    final text = Text(
      'Aprovados aguardando início da execução: $aprov · Rascunhos em elaboração: $rasc. '
      'Percentuais e projeção usam tarefas concluídas vs. total e ritmo linear desde o início do projeto.',
      style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
    );
    return LayoutBuilder(
      builder: (ctx, bc) {
        final row = bc.maxWidth >= 520;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: const Color(0xFFEEF2FF),
            border: Border.all(color: const Color(0xFFC7D2FE)),
          ),
          child: row
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.insights_outlined, color: SesProjetosTheme.sidebarBg, size: 22),
                    const SizedBox(width: 12),
                    Expanded(child: text),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.insights_outlined, color: SesProjetosTheme.sidebarBg, size: 22),
                    const SizedBox(height: 8),
                    text,
                  ],
                ),
        );
      },
    );
  }

  Widget _projetoListCard(BuildContext context, ProjectModel p) {
    final tree = _arvores[p.id];
    final pct = percentualTarefasConcluidas(tree);
    final proj = dataProjecaoFimPorRitmo(p, tree);
    final df = DateFormat('dd/MM/y');
    final fimP = df.format(p.dataFim);
    final atr = projecaoAposPrazoPlanejado(p, tree);
    final iniS = df.format(p.dataInicio);
    String linhaProjecao;
    if (tree == null || tree.totalTarefas == 0) {
      linhaProjecao = 'Progresso: cadastre tarefas no TAP para ver % e projeção de entrega';
    } else if (pct != null && pct >= 100) {
      linhaProjecao = 'Progresso: concluído · Prazo planejado $fimP';
    } else if (proj == null) {
      linhaProjecao =
          'Progresso: ${pct!.toStringAsFixed(0)}% · Conclua tarefas para estimar a projeção de término';
    } else {
      final ps = df.format(proj);
      linhaProjecao = atr
          ? 'Progresso: ${pct!.toStringAsFixed(0)}% · Projeção $ps (após prazo $fimP)'
          : 'Progresso: ${pct!.toStringAsFixed(0)}% · Projeção de término $ps · Prazo $fimP';
    }

    return Material(
      color: SesProjetosTheme.cardWhite,
      elevation: 0,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (ctx) => ProjetoWorkspaceScreen(projetoId: p.id),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (ctx, bc) {
              final narrow = bc.maxWidth < 560;
              final badge = pct != null && tree != null && tree.totalTarefas > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: (atr ? SesProjetosTheme.accentOrange : SesProjetosTheme.sidebarBg)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${pct.round()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: atr ? const Color(0xFFE65100) : SesProjetosTheme.sidebarBg,
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.pie_chart_outline, size: 32, color: Colors.grey.shade400),
                    );
              final acoes = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_podeExcluirNoPainel(p))
                    IconButton(
                      icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                      tooltip: 'Excluir projeto',
                      onPressed: () => _confirmarExcluirProjeto(p),
                    ),
                  Icon(Icons.chevron_right, color: Colors.grey.shade400),
                ],
              );
              final detalhes = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$iniS → $fimP · ${_tipoLabel(p.tipoProjeto)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  if (tree != null && tree.totalTarefas > 0) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ((pct ?? 0) / 100).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: Colors.grey.shade200,
                        color: atr ? SesProjetosTheme.accentOrange : SesProjetosTheme.sidebarBg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tree.tarefasConcluidas}/${tree.totalTarefas} tarefas concluídas',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    linhaProjecao,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: atr ? SesProjetosTheme.danger : const Color(0xFF475569),
                      fontWeight: atr ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              );
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                child: narrow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              badge,
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  p.nome,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                              ),
                              acoes,
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _statusChip(p.status),
                          ),
                          const SizedBox(height: 8),
                          detalhes,
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 12, top: 4),
                            child: badge,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        p.nome,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                      ),
                                    ),
                                    _statusChip(p.status),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                detalhes,
                              ],
                            ),
                          ),
                          acoes,
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _statusChip(StatusProjetoPublico s) {
    Color bg;
    const fg = Colors.white;
    switch (s) {
      case StatusProjetoPublico.emExecucao:
        bg = Color(0xFF1565C0);
        break;
      case StatusProjetoPublico.encerrado:
      case StatusProjetoPublico.aprovado:
        bg = SesProjetosTheme.success;
        break;
      case StatusProjetoPublico.suspenso:
        bg = SesProjetosTheme.accentOrange;
        break;
      case StatusProjetoPublico.emAnalise:
        bg = Color(0xFF5C6BC0);
        break;
      case StatusProjetoPublico.cancelado:
        bg = SesProjetosTheme.danger;
        break;
      default:
        bg = Colors.grey.shade600;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        StatusProjetoPublico.labelPt(s),
        style: const TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
