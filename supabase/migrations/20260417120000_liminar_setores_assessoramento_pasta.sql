-- SisLiminar: vínculo opcional setor ↔ pasta de assessoramento (1–5).
-- Um setor ativo por pasta (índice único parcial). Usado em alertas e exibição do setor de referência.

ALTER TABLE public.liminar_setores
  ADD COLUMN IF NOT EXISTS assessoramento_pasta SMALLINT
  CHECK (assessoramento_pasta IS NULL OR (assessoramento_pasta >= 1 AND assessoramento_pasta <= 5));

COMMENT ON COLUMN public.liminar_setores.assessoramento_pasta IS
  'Opcional: pasta SisLiminar (1=Medicamentos/Insumos, 2=Procedimento, 3=Home Care, 4=Acolhimento, 5=Especialidade). Um setor por pasta.';

DROP INDEX IF EXISTS liminar_setores_assessoramento_pasta_unique;
CREATE UNIQUE INDEX liminar_setores_assessoramento_pasta_unique
  ON public.liminar_setores (assessoramento_pasta)
  WHERE assessoramento_pasta IS NOT NULL;
