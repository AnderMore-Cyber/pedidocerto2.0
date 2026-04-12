-- CPF (11 dígitos) e CNS (15 dígitos) em colunas separadas, cada um único quando informado.

ALTER TABLE public.liminar_pacientes
  ADD COLUMN IF NOT EXISTS cpf_digitos TEXT,
  ADD COLUMN IF NOT EXISTS cns_digitos TEXT;

UPDATE public.liminar_pacientes
SET cpf_digitos = documento_digitos
WHERE documento_digitos IS NOT NULL
  AND length(documento_digitos) = 11
  AND (cpf_digitos IS NULL OR cpf_digitos = '');

UPDATE public.liminar_pacientes
SET cns_digitos = documento_digitos
WHERE documento_digitos IS NOT NULL
  AND length(documento_digitos) = 15
  AND (cns_digitos IS NULL OR cns_digitos = '');

DROP INDEX IF EXISTS idx_liminar_pacientes_documento_digitos;

CREATE UNIQUE INDEX IF NOT EXISTS idx_liminar_pacientes_cpf_digitos
  ON public.liminar_pacientes (cpf_digitos)
  WHERE cpf_digitos IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_liminar_pacientes_cns_digitos
  ON public.liminar_pacientes (cns_digitos)
  WHERE cns_digitos IS NOT NULL;

COMMENT ON COLUMN public.liminar_pacientes.cpf_digitos IS 'CPF: exatamente 11 dígitos; único no cadastro';
COMMENT ON COLUMN public.liminar_pacientes.cns_digitos IS 'Cartão SUS (CNS): exatamente 15 dígitos; único no cadastro';
COMMENT ON COLUMN public.liminar_pacientes.documento_digitos IS 'Legado; preferir cpf_digitos e cns_digitos';
