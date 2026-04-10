-- Nomes de patrocinador / gerente quando não há vínculo a public.usuarios (cadastro manual no TAP).
ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS patrocinador_nome_manual TEXT,
  ADD COLUMN IF NOT EXISTS gerente_projeto_nome_manual TEXT;

COMMENT ON COLUMN public.projects.patrocinador_nome_manual IS
  'Nome informado manualmente no TAP quando patrocinador_id é nulo.';
COMMENT ON COLUMN public.projects.gerente_projeto_nome_manual IS
  'Nome informado manualmente no TAP quando gerente_projeto_id é nulo.';
