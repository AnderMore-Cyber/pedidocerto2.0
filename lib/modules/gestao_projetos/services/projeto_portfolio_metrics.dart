import 'dart:math' as math;

import '../models/gestao_projetos_models.dart';
import 'projeto_plano_progresso.dart';

double? percentualTarefasConcluidas(ProjectTree? tree) {
  return percentualPlanoProjeto(tree);
}

/// Projeção linear do término: `diasDecorridos / (tarefasConcluídas / total)`.
/// Retorna null se não houver tarefas ou ritmo nulo (nenhuma concluída).
DateTime? dataProjecaoFimPorRitmo(ProjectModel projeto, ProjectTree? tree) {
  if (tree == null) return null;
  final total = tree.totalTarefas;
  if (total == 0) return null;
  final done = tree.tarefasConcluidas;
  if (done >= total) {
    return DateTime(projeto.dataFim.year, projeto.dataFim.month, projeto.dataFim.day);
  }
  final frac = done / total;
  if (frac <= 0) return null;
  final ini = DateTime(projeto.dataInicio.year, projeto.dataInicio.month, projeto.dataInicio.day);
  final hoje = DateTime.now();
  final h = DateTime(hoje.year, hoje.month, hoje.day);
  final elapsed = math.max(1, h.difference(ini).inDays);
  final diasTotalEst = (elapsed / frac).ceil();
  return ini.add(Duration(days: diasTotalEst));
}

bool projecaoAposPrazoPlanejado(ProjectModel projeto, ProjectTree? tree) {
  final proj = dataProjecaoFimPorRitmo(projeto, tree);
  if (proj == null) return false;
  final fim = DateTime(projeto.dataFim.year, projeto.dataFim.month, projeto.dataFim.day);
  return proj.isAfter(fim);
}

({int total, int concluidas}) agregarTarefasPortfolio(Iterable<ProjectTree> trees) {
  var t = 0;
  var c = 0;
  for (final tree in trees) {
    t += tree.totalTarefas;
    c += tree.tarefasConcluidas;
  }
  return (total: t, concluidas: c);
}

double? mediaPercentualEmExecucaoComTarefas(
  Iterable<ProjectModel> projetos,
  Map<String, ProjectTree> arvores,
) {
  final vals = <double>[];
  for (final p in projetos) {
    if (p.status != StatusProjetoPublico.emExecucao) continue;
    final pct = percentualTarefasConcluidas(arvores[p.id]);
    if (pct != null) vals.add(pct);
  }
  if (vals.isEmpty) return null;
  return vals.reduce((a, b) => a + b) / vals.length;
}

int contarProjetosProjecaoAposPrazo(
  Iterable<ProjectModel> projetos,
  Map<String, ProjectTree> arvores,
) {
  var n = 0;
  for (final p in projetos) {
    if (p.status != StatusProjetoPublico.emExecucao) continue;
    if (projecaoAposPrazoPlanejado(p, arvores[p.id])) n++;
  }
  return n;
}

/// Rótulo da coluna do Kanban (mesma nomenclatura do workspace).
String labelColunaKanbanPt(TaskStatusProjeto s) {
  switch (s) {
    case TaskStatusProjeto.aberta:
      return 'A fazer';
    case TaskStatusProjeto.emAndamento:
      return 'Em progresso';
    case TaskStatusProjeto.impedida:
      return 'Impedido';
    case TaskStatusProjeto.revisao:
      return 'Revisão';
    case TaskStatusProjeto.concluida:
      return 'Concluído';
  }
}

/// Tarefas por status de Kanban, somando todas as árvores carregadas do portfólio.
Map<TaskStatusProjeto, int> contarTarefasKanbanConsolidado(Iterable<ProjectTree> trees) {
  final m = <TaskStatusProjeto, int>{
    for (final k in TaskStatusProjeto.values) k: 0,
  };
  for (final tree in trees) {
    for (final a in tree.areas) {
      if (a.area.arquivadoAt != null) continue;
      for (final d in a.demands) {
        if (d.demand.arquivadoAt != null) continue;
        for (final t in d.tasks) {
          if (t.arquivadoAt != null) continue;
          m[t.status] = (m[t.status] ?? 0) + 1;
        }
      }
    }
  }
  return m;
}
