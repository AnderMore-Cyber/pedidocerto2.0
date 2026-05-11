-- SisLiminar: processo inicial (opcional), distinto do processo judicial principal / apenso SES-PRO.

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS processo_inicial TEXT;

COMMENT ON COLUMN public.liminares.processo_inicial IS
  'Processo inicial vinculado (ex.: CNJ em Numeração Única); opcional.';
