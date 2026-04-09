-- Rode no Supabase SQL Editor se ainda não aplicou a migration.
-- Se o nome da constraint for outro, ajuste após: SELECT conname FROM pg_constraint WHERE conrelid = 'public.tasks'::regclass;

ALTER TABLE public.tasks DROP CONSTRAINT IF EXISTS tasks_status_check;

ALTER TABLE public.tasks
  ADD CONSTRAINT tasks_status_check
  CHECK (status IN ('aberta', 'em_andamento', 'revisao', 'concluida'));
