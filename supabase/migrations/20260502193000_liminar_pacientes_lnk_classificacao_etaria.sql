-- Classificação adulto/criança por vínculo liminar ↔ paciente (lista na liminar).

ALTER TABLE public.liminar_pacientes_lnk
  ADD COLUMN IF NOT EXISTS classificacao_etaria TEXT NOT NULL DEFAULT 'ADULTO';

ALTER TABLE public.liminar_pacientes_lnk
  DROP CONSTRAINT IF EXISTS liminar_pacientes_lnk_classificacao_etaria_chk;

ALTER TABLE public.liminar_pacientes_lnk
  ADD CONSTRAINT liminar_pacientes_lnk_classificacao_etaria_chk
  CHECK (classificacao_etaria IN ('ADULTO','CRIANCA'));

COMMENT ON COLUMN public.liminar_pacientes_lnk.classificacao_etaria IS
  'SisLiminar: na lista desta liminar, o paciente é tratado como adulto ou criança (exibição e organização).';
