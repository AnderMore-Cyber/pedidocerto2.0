-- Snapshot do cadastro: data/hora de confirmação e quem preencheu (nome + matrícula).
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS registrado_em TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS registrante_nome TEXT,
  ADD COLUMN IF NOT EXISTS registrante_matricula TEXT;

COMMENT ON COLUMN public.liminares.registrado_em IS
  'Data e hora em que o cadastro foi confirmado no SisLiminar.';
COMMENT ON COLUMN public.liminares.registrante_nome IS
  'Nome de quem preencheu o cadastro (snapshot).';
COMMENT ON COLUMN public.liminares.registrante_matricula IS
  'Matrícula de quem preencheu o cadastro (snapshot).';
