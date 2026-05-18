-- Arquivamento operacional de projetos pela Alta Gestão (time homônimo em `teams`).
-- Projetos arquivados ficam fora do painel principal; metadados permitem auditoria e desarquivamento.

ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS archived_at timestamptz NULL,
  ADD COLUMN IF NOT EXISTS archived_by_user_id uuid NULL REFERENCES public.usuarios (id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS archived_by_nome text NULL;

COMMENT ON COLUMN public.projects.archived_at IS 'Quando não nulo, projeto arquivado — oculto do portfólio ativo.';
COMMENT ON COLUMN public.projects.archived_by_user_id IS 'Usuário que arquivou (referência).';
COMMENT ON COLUMN public.projects.archived_by_nome IS 'Nome exibido no momento do arquivamento (snapshot).';

CREATE INDEX IF NOT EXISTS idx_projects_archived_at ON public.projects (archived_at)
  WHERE archived_at IS NOT NULL;
