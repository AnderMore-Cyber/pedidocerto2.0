-- Dedup do processo judicial (Numeração Única CNJ — 20 dígitos, sem pontuação).
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS processo_judicial_norm TEXT;

COMMENT ON COLUMN public.liminares.processo_judicial_norm IS
  'Somente os 20 dígitos do nº CNJ; usado para impedir cadastro duplicado do mesmo processo.';

UPDATE public.liminares
SET processo_judicial_norm = regexp_replace(coalesce(processo_judicial, ''), '[^0-9]', '', 'g')
WHERE processo_judicial IS NOT NULL
  AND (processo_judicial_norm IS NULL OR processo_judicial_norm = '')
  AND length(regexp_replace(coalesce(processo_judicial, ''), '[^0-9]', '', 'g')) = 20;

CREATE UNIQUE INDEX IF NOT EXISTS liminares_processo_judicial_norm_unique
  ON public.liminares (processo_judicial_norm)
  WHERE processo_judicial_norm IS NOT NULL AND length(processo_judicial_norm) = 20;
