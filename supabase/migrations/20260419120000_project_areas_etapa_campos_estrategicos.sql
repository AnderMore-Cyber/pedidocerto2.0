-- Campos descritivos da etapa (área) do plano: justificativa, objetivos, escopo, alinhamento.
ALTER TABLE public.project_areas
  ADD COLUMN IF NOT EXISTS justificativa text,
  ADD COLUMN IF NOT EXISTS objetivos text,
  ADD COLUMN IF NOT EXISTS escopo_inclui text,
  ADD COLUMN IF NOT EXISTS escopo_exclui text,
  ADD COLUMN IF NOT EXISTS alinhamento_estrategico text;

COMMENT ON COLUMN public.project_areas.justificativa IS 'Por que esta etapa existe no projeto.';
COMMENT ON COLUMN public.project_areas.objetivos IS 'Objetivos da etapa.';
COMMENT ON COLUMN public.project_areas.escopo_inclui IS 'O que está incluído no escopo desta etapa.';
COMMENT ON COLUMN public.project_areas.escopo_exclui IS 'O que está explicitamente fora do escopo desta etapa.';
COMMENT ON COLUMN public.project_areas.alinhamento_estrategico IS 'Alinhamento estratégico da etapa ao portfólio / TAP.';
