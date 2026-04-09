-- Kanban: coluna "Revisão" — novo status de tarefa.
ALTER TABLE public.tasks DROP CONSTRAINT IF EXISTS tasks_status_check;

ALTER TABLE public.tasks
  ADD CONSTRAINT tasks_status_check
  CHECK (status IN ('aberta', 'em_andamento', 'revisao', 'concluida'));
