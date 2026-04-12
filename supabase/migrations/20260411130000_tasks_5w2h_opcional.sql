-- 5W2H simplificado (opcional) nas tarefas: por quê, onde, como, quanto.
-- O quê / quem / quando já existem em titulo, descrição, responsável e datas.

ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS por_que TEXT,
  ADD COLUMN IF NOT EXISTS onde TEXT,
  ADD COLUMN IF NOT EXISTS como TEXT,
  ADD COLUMN IF NOT EXISTS quanto NUMERIC(15,2);

COMMENT ON COLUMN public.tasks.por_que IS '5W2H: motivo (por quê fazer esta tarefa)';
COMMENT ON COLUMN public.tasks.onde IS '5W2H: local, sistema ou canal';
COMMENT ON COLUMN public.tasks.como IS '5W2H: método ou passos';
COMMENT ON COLUMN public.tasks.quanto IS '5W2H: valor em R$ (opcional); somado no total do projeto';
