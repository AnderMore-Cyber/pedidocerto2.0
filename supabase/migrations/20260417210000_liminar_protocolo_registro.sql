-- Protocolo institucional gerado no cadastro (rastreabilidade; independente de natureza judicial/extrajudicial).
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS protocolo_registro TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS liminares_protocolo_registro_unique
  ON public.liminares (protocolo_registro)
  WHERE protocolo_registro IS NOT NULL AND length(trim(protocolo_registro)) > 0;

COMMENT ON COLUMN public.liminares.protocolo_registro IS
  'Protocolo de registro gerado ao cadastrar a liminar no SisLiminar (distinto do número de protocolo de cumprimento).';
