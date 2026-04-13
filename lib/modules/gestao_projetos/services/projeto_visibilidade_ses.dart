import '../models/gestao_projetos_models.dart';

/// Quem pode ver o projeto no painel / portfólio SES (exceto Alta Gestão, que vê tudo).
bool projetoVisivelParaUsuarioSes({
  required ProjectModel projeto,
  required String? usuarioId,
  required bool membroAltaGestao,
  required Set<String> idsProjetosComVinculo,
}) {
  if (membroAltaGestao) return true;
  if (usuarioId == null || usuarioId.isEmpty) return false;
  if (projeto.createdBy == usuarioId) return true;
  if (projeto.gerenteProjetoId == usuarioId) return true;
  if (projeto.patrocinadorId == usuarioId) return true;
  return idsProjetosComVinculo.contains(projeto.id);
}

/// Usuário é responsável por alguma tarefa no plano (acesso ao workspace / edição alinhada ao painel).
bool usuarioEhResponsavelEmAlgumaTarefa(ProjectTree tree, String usuarioId) {
  if (usuarioId.isEmpty) return false;
  for (final a in tree.areas) {
    for (final d in a.demands) {
      for (final t in d.tasks) {
        if (t.responsavelId == usuarioId) return true;
      }
    }
  }
  return false;
}
