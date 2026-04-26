-- Checklist por tarefa, movimentações Kanban persistidas, arquivamento do plano e auditoria.

ALTER TABLE public.project_areas
  ADD COLUMN IF NOT EXISTS arquivado_at timestamptz;

ALTER TABLE public.project_demands
  ADD COLUMN IF NOT EXISTS arquivado_at timestamptz;

ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS arquivado_at timestamptz;

CREATE TABLE IF NOT EXISTS public.task_checklist_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  task_id uuid NOT NULL REFERENCES public.tasks (id) ON DELETE CASCADE,
  titulo text NOT NULL,
  concluido boolean NOT NULL DEFAULT false,
  ordem int NOT NULL DEFAULT 0,
  arquivado_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_task_checklist_items_task_ordem
  ON public.task_checklist_items (task_id, ordem);

CREATE TABLE IF NOT EXISTS public.task_kanban_movimentacoes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES public.projects (id) ON DELETE CASCADE,
  task_id uuid NOT NULL REFERENCES public.tasks (id) ON DELETE CASCADE,
  usuario_id uuid NOT NULL REFERENCES public.usuarios (id) ON DELETE CASCADE,
  status_de text NOT NULL,
  status_para text NOT NULL,
  observacao text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT task_kanban_mov_status_de_chk
    CHECK (status_de IN ('aberta', 'em_andamento', 'revisao', 'concluida')),
  CONSTRAINT task_kanban_mov_status_para_chk
    CHECK (status_para IN ('aberta', 'em_andamento', 'revisao', 'concluida'))
);

CREATE INDEX IF NOT EXISTS idx_task_kanban_mov_project_created
  ON public.task_kanban_movimentacoes (project_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.project_plano_audit_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES public.projects (id) ON DELETE CASCADE,
  actor_id uuid NOT NULL REFERENCES public.usuarios (id) ON DELETE CASCADE,
  acao text NOT NULL,
  entidade_tipo text NOT NULL,
  entidade_id uuid NOT NULL,
  detalhe jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_project_plano_audit_project_created
  ON public.project_plano_audit_log (project_id, created_at DESC);

ALTER TABLE public.task_checklist_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.task_kanban_movimentacoes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_plano_audit_log ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS public_auth_all_task_checklist_items ON public.task_checklist_items;
CREATE POLICY public_auth_all_task_checklist_items ON public.task_checklist_items
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS public_auth_all_task_kanban_movimentacoes ON public.task_kanban_movimentacoes;
CREATE POLICY public_auth_all_task_kanban_movimentacoes ON public.task_kanban_movimentacoes
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS public_auth_all_project_plano_audit_log ON public.project_plano_audit_log;
CREATE POLICY public_auth_all_project_plano_audit_log ON public.project_plano_audit_log
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

COMMENT ON COLUMN public.project_areas.arquivado_at IS 'Etapa arquivada (oculta do fluxo ativo; pode desarquivar).';
COMMENT ON COLUMN public.project_demands.arquivado_at IS 'Entrega arquivada.';
COMMENT ON COLUMN public.tasks.arquivado_at IS 'Tarefa arquivada.';
COMMENT ON TABLE public.task_checklist_items IS 'Itens de checklist da tarefa (progresso parcial).';
COMMENT ON TABLE public.task_kanban_movimentacoes IS 'Histórico persistido de movimentações no Kanban.';
COMMENT ON TABLE public.project_plano_audit_log IS 'Auditoria: arquivamentos, exclusões e alterações relevantes no plano.';
