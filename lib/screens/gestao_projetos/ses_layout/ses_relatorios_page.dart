import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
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

  bool get _portifolioLiberado => _projetos.any((p) => tapVirouProjeto(p.status));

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
                  Icon(Icons.lock_clock_outlined, size: 48, color: Colors.grey.shade600),
                  const SizedBox(height: 16),
                  Text(
                    'Relatórios executivos',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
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

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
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
                        'Relatórios do portfólio',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Visões estratégica, tática e operacional · KPIs, projeção de prazos e matriz GUT',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Exportação Excel em evolução (dados já filtrados na tela).')),
                    );
                  },
                  icon: const Icon(Icons.table_chart_outlined),
                  label: const Text('Exportar Excel'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: SesProjetosTheme.sidebarBg),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Exportação PDF consolidado em evolução.')),
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Exportar PDF'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 20, color: SesProjetosTheme.sidebarBg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Indicadores de entregas usam tarefas cadastradas no plano. '
                      'Projeção de prazo combina data fim do projeto, tempo decorrido e tarefas com data fim vencida.',
                      style: TextStyle(fontSize: 12.5, height: 1.35, color: Colors.grey.shade800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _filtros(),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, c) {
                final row = c.maxWidth > 720;
                final cards = [
                  _nivelCard(0, Icons.public, 'Estratégico', 'Portfólio, GUT, prioridades'),
                  _nivelCard(1, Icons.hub_outlined, 'Tático', 'Tipos, orçamento, ritmo'),
                  _nivelCard(2, Icons.precision_manufacturing_outlined, 'Operacional', 'Entregas e prazos'),
                ];
                if (row) {
                  return Row(children: [for (final w in cards) Expanded(child: w)]);
                }
                return Column(children: [for (final w in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: w)]);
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
    );
  }

  Widget _filtros() {
    final anos = {
      for (final p in _projetos) p.dataInicio.year,
      for (final p in _projetos) p.dataFim.year,
    }.toList()
      ..sort();
    if (anos.isEmpty) anos.add(DateTime.now().year);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.filter_list, size: 22),
            DropdownButton<int>(
              value: _ano,
              items: anos.map((y) => DropdownMenuItem(value: y, child: Text('Ano $y'))).toList(),
              onChanged: (v) => setState(() => _ano = v ?? _ano),
            ),
            DropdownButton<String?>(
              value: _filtroProjetoId,
              hint: const Text('Todos os projetos'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Todos os projetos')),
                ..._projetos.map(
                  (p) => DropdownMenuItem(value: p.id, child: Text(p.nome, overflow: TextOverflow.ellipsis)),
                ),
              ],
              onChanged: (v) => setState(() => _filtroProjetoId = v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nivelCard(int i, IconData icon, String t, String sub) {
    final sel = _nivel == i;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: sel ? SesProjetosTheme.sidebarBg.withValues(alpha: 0.08) : Colors.white,
        elevation: sel ? 2 : 1,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _nivel = i),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: sel ? SesProjetosTheme.sidebarBg : Colors.grey.shade300, width: sel ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(icon, color: SesProjetosTheme.sidebarBg),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(sub, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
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
        : comGut.map((p) => p.gutProduto!).reduce((a, b) => a + b) / comGut.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiRow4(
          [
            _KpiData(
              'Projetos (filtro)',
              '${base.length}',
              'No recorte de ano${_filtroProjetoId != null ? ' / projeto' : ''}',
            ),
            _KpiData('Em execução / suspenso / encerrado', '${exec.length}', 'Com TAP virado projeto'),
            _KpiData('Projetos estratégicos', '$estr', 'Prioridade no portfólio'),
            _KpiData(
              'Média GUT (produto)',
              comGut.isEmpty ? '—' : mediaGut.toStringAsFixed(1),
              'Só projetos com G×U×T preenchidos',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: _card(
                title: 'Distribuição por status',
                child: SizedBox(height: 300, child: _pieStatusComLegenda(base)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 6,
              child: _card(
                title: 'Projetos por tipo',
                child: SizedBox(height: 260, child: _barTipos(base)),
              ),
            ),
          ],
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
    final somaOrc = orcamentos.fold<double>(0, (s, p) => s + p.orcamentoEstimado!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiRow4(
          [
            _KpiData('Projetos em curso (filtro)', '${base.length}', 'Execução / suspenso / encerrado'),
            _KpiData('Com orçamento estimado', '${orcamentos.length}', 'De ${base.length} no recorte'),
            _KpiData('Soma orçamentos', somaOrc <= 0 ? '—' : 'R\$ ${somaOrc.toStringAsFixed(0)}', 'Valores cadastrados no TAP'),
            _KpiData('Estratégicos no recorte', '${base.where((p) => p.projetoEstrategico).length}', 'Demanda maior de governança'),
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
          subtitle: 'Média dos projetos em curso no filtro (hoje vs início–fim do projeto).',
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          title: 'Painel de desempenho e projeção de entregas',
          subtitle: 'Tarefas com data fim antes de hoje são contadas como “fim vencido” (indicador de atraso potencial).',
          child: Column(
            children: [
              _kpiRow4(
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
                      final f = DateTime(p.dataFim.year, p.dataFim.month, p.dataFim.day);
                      return f.isBefore(DateTime(h.year, h.month, h.day));
                    }).length}',
                    'Data fim do projeto',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Projeção por projeto',
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(Colors.grey.shade200),
              columns: const [
                DataColumn(label: Text('Projeto')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Fim')),
                DataColumn(label: Text('Dias p/ fim')),
                DataColumn(label: Text('Tarefas')),
                DataColumn(label: Text('Fim venc.')),
                DataColumn(label: Text('% tempo')),
                DataColumn(label: Text('Projeção')),
                DataColumn(label: Text('Est.')),
                DataColumn(label: Text('GUT')),
              ],
              rows: [
                for (final p in base)
                  () {
                    final tree = _arvores[p.id];
                    final (tot, atr) = _contarTarefas(tree);
                    final h = DateTime.now();
                    final f = DateTime(p.dataFim.year, p.dataFim.month, p.dataFim.day);
                    final dias = f.difference(DateTime(h.year, h.month, h.day)).inDays;
                    final pctT = (_pctTempoDecorrido(p) * 100).clamp(0, 100).toStringAsFixed(0);
                    return DataRow(
                      cells: [
                        DataCell(SizedBox(width: 200, child: Text(p.nome, overflow: TextOverflow.ellipsis))),
                        DataCell(Text(StatusProjetoPublico.labelPt(p.status))),
                        DataCell(Text('${p.dataFim.day.toString().padLeft(2, '0')}/${p.dataFim.month.toString().padLeft(2, '0')}/${p.dataFim.year}')),
                        DataCell(Text(dias < 0 ? '$dias' : '$dias')),
                        DataCell(Text('$tot')),
                        DataCell(Text('$atr')),
                        DataCell(Text('$pctT%')),
                        DataCell(SizedBox(width: 280, child: Text(_projecaoPrazo(p, tree), style: const TextStyle(fontSize: 12)))),
                        DataCell(Text(p.projetoEstrategico ? 'Sim' : '—')),
                        DataCell(Text(p.gutProduto?.toString() ?? '—')),
                      ],
                    );
                  }(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Riscos iniciais (cadastro do TAP)',
          child: _listaRiscosFiltrada(base),
        ),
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              title: Text(p.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in p.riscosIniciais)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('• ${r.descricao} (${r.tipo ?? '—'}) · score ${r.score}'),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 44,
              sections: [
                for (var i = 0; i < entries.length; i++)
                  PieChartSectionData(
                    color: colors[i % colors.length],
                    value: entries[i].value.toDouble(),
                    title: '${entries[i].value}',
                    radius: 58,
                    titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 6,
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
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${StatusProjetoPublico.labelPt(entries[i].key)}: ${entries[i].value}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  Widget _barTipos(List<ProjectModel> base) {
    if (base.isEmpty) return const Center(child: Text('Sem dados'));
    final tipos = <String, int>{};
    for (final p in base) {
      final t = (p.tipoProjeto == null || p.tipoProjeto!.isEmpty) ? 'Não informado' : p.tipoProjeto!;
      tipos[t] = (tipos[t] ?? 0) + 1;
    }
    final keys = tipos.keys.toList()..sort();
    final vals = tipos.values.toList();
    final maxY = vals.isEmpty ? 1.0 : vals.reduce(math.max).toDouble();
    final maxYAxis = math.max(1.0, maxY) + 1.0;
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxYAxis,
        gridData: const FlGridData(show: true),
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
              reservedSize: 28,
              getTitlesWidget: (v, m) => Text('${v.toInt()}', style: const TextStyle(fontSize: 10)),
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
    if (base.isEmpty) return const Center(child: Text('Nenhum projeto em curso no filtro'));
    final maxY = base.fold<double>(
      1,
      (s, p) => math.max(s, p.orcamentoEstimado ?? 0),
    );
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY * 1.15,
        gridData: const FlGridData(show: true),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, m) {
                final i = v.toInt();
                if (i < 0 || i >= base.length) return const SizedBox.shrink();
                final n = base[i].nome;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    n.length > 12 ? '${n.substring(0, 10)}…' : n,
                    style: const TextStyle(fontSize: 8),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (v, m) => Text(
                v >= 1e6 ? '${(v / 1e6).toStringAsFixed(1)}M' : '${(v / 1000).toStringAsFixed(0)}k',
                style: const TextStyle(fontSize: 9),
              ),
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        barGroups: [
          for (var i = 0; i < base.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: base[i].orcamentoEstimado ?? 0,
                  width: 14,
                  color: base[i].projetoEstrategico ? Colors.deepOrange : SesProjetosTheme.sidebarBg,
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
      pts.add(FlSpot(i.toDouble(), (_pctTempoDecorrido(base[i]) * 100).clamp(0, 100)));
    }
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 100,
        gridData: const FlGridData(show: true),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, m) {
                final i = v.toInt();
                if (i < 0 || i >= base.length) return const SizedBox.shrink();
                final n = base[i].nome;
                return Text(n.length > 6 ? '${n.substring(0, 5)}…' : n, style: const TextStyle(fontSize: 8));
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (v, m) => Text('${v.toInt()}%', style: const TextStyle(fontSize: 10)),
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          LineChartBarData(
            spots: pts,
            isCurved: true,
            color: SesProjetosTheme.sidebarBg,
            barWidth: 3,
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Projeto')),
          DataColumn(label: Text('Estratégico')),
          DataColumn(label: Text('G')),
          DataColumn(label: Text('U')),
          DataColumn(label: Text('T')),
          DataColumn(label: Text('G×U×T')),
          DataColumn(label: Text('Status')),
        ],
        rows: [
          for (final p in sorted.take(40))
            DataRow(
              color: WidgetStateProperty.all(
                p.projetoEstrategico ? Colors.orange.shade50 : null,
              ),
              cells: [
                DataCell(Text(p.nome, overflow: TextOverflow.ellipsis)),
                DataCell(Text(p.projetoEstrategico ? 'Sim' : 'Não')),
                DataCell(Text(p.gutGravidade?.toString() ?? '—')),
                DataCell(Text(p.gutUrgencia?.toString() ?? '—')),
                DataCell(Text(p.gutTendencia?.toString() ?? '—')),
                DataCell(Text(p.gutProduto?.toString() ?? '—')),
                DataCell(Text(StatusProjetoPublico.labelPt(p.status))),
              ],
            ),
        ],
      ),
    );
  }

  Widget _card({required String title, String? subtitle, required Widget child}) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _kpiRow4(List<_KpiData> items) {
    return LayoutBuilder(
      builder: (context, c) {
        final row = c.maxWidth > 900;
        if (row) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _kpiTile(items[i])),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (final k in items) ...[
              _kpiTile(k),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }

  Widget _kpiTile(_KpiData d) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
        color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(d.valor, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(d.titulo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
          Text(d.sub, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}

class _KpiData {
  _KpiData(this.titulo, this.valor, this.sub);
  final String titulo;
  final String valor;
  final String sub;
}
