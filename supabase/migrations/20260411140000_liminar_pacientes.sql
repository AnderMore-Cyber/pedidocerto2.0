-- Cadastro de pacientes do SisLiminar (nome + documento + sexo) e vínculo com liminares.

CREATE TABLE IF NOT EXISTS public.liminar_pacientes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome_completo TEXT NOT NULL,
  cpf_cns TEXT,
  documento_digitos TEXT,
  sexo TEXT NOT NULL CHECK (sexo IN ('M', 'F')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_liminar_pacientes_documento_digitos
  ON public.liminar_pacientes (documento_digitos)
  WHERE documento_digitos IS NOT NULL AND length(documento_digitos) >= 11;

CREATE INDEX IF NOT EXISTS idx_liminar_pacientes_nome ON public.liminar_pacientes (nome_completo);

CREATE OR REPLACE FUNCTION public.fn_liminar_pacientes_set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_liminar_pacientes_updated ON public.liminar_pacientes;
CREATE TRIGGER trg_liminar_pacientes_updated
  BEFORE UPDATE ON public.liminar_pacientes
  FOR EACH ROW EXECUTE FUNCTION public.fn_liminar_pacientes_set_updated_at();

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS paciente_id UUID REFERENCES public.liminar_pacientes(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS sexo_paciente TEXT;

ALTER TABLE public.liminares
  DROP CONSTRAINT IF EXISTS liminares_sexo_paciente_check;

ALTER TABLE public.liminares
  ADD CONSTRAINT liminares_sexo_paciente_check
 CHECK (sexo_paciente IS NULL OR sexo_paciente IN ('M', 'F'));

ALTER TABLE public.liminar_pacientes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS liminar_pacientes_all_authenticated ON public.liminar_pacientes;
CREATE POLICY liminar_pacientes_all_authenticated ON public.liminar_pacientes
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

COMMENT ON TABLE public.liminar_pacientes IS 'SisLiminar: pacientes (nome, CPF/CNS, sexo); deduplicação por documento_digitos quando informado';
COMMENT ON COLUMN public.liminares.paciente_id IS 'FK opcional para liminar_pacientes';
COMMENT ON COLUMN public.liminares.sexo_paciente IS 'M ou F — espelho do cadastro do paciente para listagens';
