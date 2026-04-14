import '../models/gestao_projetos_models.dart';

/// Progresso 0–1 de uma tarefa ativa: concluída = 1; com checklist ativo = itens feitos / total;
/// senão, rampa pelo status do Kanban.
double progressoUnitarioTarefa(TaskProjetoModel task) {
  if (task.arquivadoAt != null) return 0;
  if (task.status == TaskStatusProjeto.concluida) return 1;
  final itens = task.checklistItems.where((c) => c.arquivadoAt == null).toList();
  if (itens.isNotEmpty) {
    final ok = itens.where((c) => c.concluido).length;
    return ok / itens.length;
  }
  switch (task.status) {
    case TaskStatusProjeto.aberta:
      return 0;
    case TaskStatusProjeto.emAndamento:
      return 1 / 3;
    case TaskStatusProjeto.impedida:
      return 1 / 6;
    case TaskStatusProjeto.revisao:
      return 2 / 3;
    case TaskStatusProjeto.concluida:
      return 1;
  }
}

/// Percentual agregado do plano (etapas → entregas → tarefas → checklist / status), 0–100.
double? percentualPlanoProjeto(ProjectTree? tree) {
  if (tree == null || tree.areas.isEmpty) return null;
  final nivelEtapas = <double>[];
  for (final at in tree.areas) {
    if (at.area.arquivadoAt != null) continue;
    final nivelEntregas = <double>[];
    for (final dt in at.demands) {
      if (dt.demand.arquivadoAt != null) continue;
      final pts = <double>[];
      for (final task in dt.tasks) {
        if (task.arquivadoAt != null) continue;
        pts.add(progressoUnitarioTarefa(task));
      }
      if (pts.isEmpty) continue;
      nivelEntregas.add(pts.reduce((a, b) => a + b) / pts.length);
    }
    if (nivelEntregas.isEmpty) continue;
    nivelEtapas
        .add(nivelEntregas.reduce((a, b) => a + b) / nivelEntregas.length);
  }
  if (nivelEtapas.isEmpty) return null;
  final m = nivelEtapas.reduce((a, b) => a + b) / nivelEtapas.length;
  return (100.0 * m).clamp(0.0, 100.0);
}

/// Progresso médio 0–1 das tarefas **ativas** da entrega (mesma base do cartão do Kanban).
double progressoAgregadoEntregaSwimlane(ProjectDemandTree dt) {
  final active = dt.tasks.where((t) => t.arquivadoAt == null).toList();
  if (active.isEmpty) return 0;
  var sum = 0.0;
  for (final t in active) {
    sum += progressoUnitarioTarefa(t);
  }
  return sum / active.length;
}

/// Percentual 0–100 para exibir na swimlane (entrega).
int percentualEntregaSwimlaneArredondado(ProjectDemandTree dt) =>
    (100 * progressoAgregadoEntregaSwimlane(dt)).round().clamp(0, 100);
