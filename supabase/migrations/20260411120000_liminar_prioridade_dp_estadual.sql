-- SisLiminar: prioridade operacional DP estadual (P0–P3), além da prioridade clínica SUS.
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS prioridade_dp_estadual TEXT NOT NULL DEFAULT 'P3';

COMMENT ON COLUMN public.liminares.prioridade_dp_estadual IS
  'Escala DP estadual: P0 imediata (<24h / risco de vida), P1 alta (48–72h), P2 média (até 7 dias), P3 baixa.';
