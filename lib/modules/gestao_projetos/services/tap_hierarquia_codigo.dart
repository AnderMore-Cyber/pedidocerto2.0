/// Numeração do plano TAP: etapa [n].0, entregas [n].1, [n].2…, tarefas [n].[m].1, [n].[m].2…
abstract final class TapHierarquiaCodigo {
  TapHierarquiaCodigo._();

  /// Etapa (área) — ex.: 1.0, 2.0
  static String etapa(int indiceEtapa1) => '$indiceEtapa1.0';

  /// Entrega (demanda) sob a etapa [indiceEtapa1] — ex.: 1.1, 1.2
  static String entrega(int indiceEtapa1, int indiceEntrega1) =>
      '$indiceEtapa1.$indiceEntrega1';

  /// Tarefa sob a entrega — ex.: 1.1.1, 1.2.3
  static String tarefa(
    int indiceEtapa1,
    int indiceEntrega1,
    int indiceTarefa1,
  ) =>
      '$indiceEtapa1.$indiceEntrega1.$indiceTarefa1';
}
