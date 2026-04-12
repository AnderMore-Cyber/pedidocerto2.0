-- Situação geral de cumprimento (campo próprio; distinto do status operacional em `status`).

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS situacao_geral TEXT;

UPDATE public.liminares
SET situacao_geral = CASE
  WHEN status = 'CUMPRIDA' THEN 'CUMPRIDO'
  WHEN status = 'EM_CUMPRIMENTO' THEN 'EM_CUMPRIMENTO'
  ELSE 'NAO_CUMPRIDO'
END
WHERE situacao_geral IS NULL OR trim(situacao_geral) = '';

ALTER TABLE public.liminares
  ALTER COLUMN situacao_geral SET DEFAULT 'NAO_CUMPRIDO',
  ALTER COLUMN situacao_geral SET NOT NULL;

COMMENT ON COLUMN public.liminares.situacao_geral IS 'Situação geral: NAO_CUMPRIDO | EM_CUMPRIMENTO | CUMPRIDO';
