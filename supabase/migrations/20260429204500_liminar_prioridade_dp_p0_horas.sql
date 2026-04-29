-- P0 (DP estadual): prazo em horas desde data/hora de recebimento (2 / 6 / 12 / 24).

ALTER TABLE public.liminares
  DROP CONSTRAINT IF EXISTS liminares_prioridade_dp_p0_horas_chk;

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS prioridade_dp_p0_horas INTEGER NULL;

ALTER TABLE public.liminares
  ADD CONSTRAINT liminares_prioridade_dp_p0_horas_chk
  CHECK (
    prioridade_dp_p0_horas IS NULL
    OR prioridade_dp_p0_horas IN (2, 6, 12, 24)
  );

COMMENT ON COLUMN public.liminares.prioridade_dp_p0_horas IS
  'Quando prioridade_dp_estadual = P0: prazo em horas corridas desde data_recebimento. NULL com P0 = 24 h (compatível). Fora de P0 deve ser NULL.';
