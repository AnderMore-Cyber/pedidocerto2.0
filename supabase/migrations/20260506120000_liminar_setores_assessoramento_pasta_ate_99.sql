-- Permite pasta de assessoramento 6–99 (pastas adicionais cadastradas no app).
-- Mantém coerência com LiminarPastasCatalog / itens de atendimento.

ALTER TABLE public.liminar_setores
  DROP CONSTRAINT IF EXISTS liminar_setores_assessoramento_pasta_check;

ALTER TABLE public.liminar_setores
  ADD CONSTRAINT liminar_setores_assessoramento_pasta_check
  CHECK (
    assessoramento_pasta IS NULL
    OR (assessoramento_pasta >= 1 AND assessoramento_pasta <= 99)
  );

COMMENT ON COLUMN public.liminar_setores.assessoramento_pasta IS
  'Opcional: pasta SisLiminar (1–5 fixas; 6+ extras no app). Um setor ativo por pasta (índice único parcial).';
