import 'dart:math' as math;

import '../models/gestao_projetos_models.dart';

double? percentualTarefasConcluidas(ProjectTree? tree) {
  if (tree == null) return null;
  final t = tree.totalTarefas;
  if (t == 0) return null;
  return 100.0 * tree.tarefasConcluidas / t;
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
