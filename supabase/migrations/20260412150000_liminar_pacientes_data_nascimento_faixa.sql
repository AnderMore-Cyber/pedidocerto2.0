-- SisLiminar: data de nascimento e faixa etária de apoio (sem DN) no cadastro do paciente.
ALTER TABLE public.liminar_pacientes
  ADD COLUMN IF NOT EXISTS data_nascimento DATE,
  ADD COLUMN IF NOT EXISTS faixa_etaria_cadastro TEXT;

COMMENT ON COLUMN public.liminar_pacientes.data_nascimento IS
  'Se preenchida, a faixa etária em liminares novas é calculada pela idade na data de recebimento.';
COMMENT ON COLUMN public.liminar_pacientes.faixa_etaria_cadastro IS
  'CRIANCA|ADOLESCENTE|ADULTO|IDOSO — usado quando data_nascimento é nula; gravado na 1ª liminar ou manualmente.';
