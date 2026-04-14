-- Kanban: coluna "Impedido" — novo status de tarefa.

ALTER TABLE public.tasks DROP CONSTRAINT IF EXISTS tasks_status_check;

ALTER TABLE public.tasks
  ADD CONSTRAINT tasks_status_check
  CHECK (status IN ('aberta', 'em_andamento', 'impedida', 'revisao', 'concluida'));

ALTER TABLE public.task_kanban_movimentacoes
  DROP CONSTRAINT IF EXISTS task_kanban_mov_status_de_chk;

ALTER TABLE public.task_kanban_movimentacoes
  DROP CONSTRAINT IF EXISTS task_kanban_mov_status_para_chk;

ALTER TABLE public.task_kanban_movimentacoes
  ADD CONSTRAINT task_kanban_mov_status_de_chk
    CHECK (status_de IN ('aberta', 'em_andamento', 'impedida', 'revisao', 'concluida'));

ALTER TABLE public.task_kanban_movimentacoes
  ADD CONSTRAINT task_kanban_mov_status_para_chk
    CHECK (status_para IN ('aberta', 'em_andamento', 'impedida', 'revisao', 'concluida'));

COMMENT ON COLUMN public.tasks.status IS 'Fluxo Kanban: aberta | em_andamento | impedida | revisao | concluida';
