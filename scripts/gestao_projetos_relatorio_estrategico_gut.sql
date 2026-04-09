-- Classificação estratégica e matriz GUT (Gravidade x Urgência x Tendência) para portfólio e relatórios.
-- Escalas 1-5 (quanto maior, maior prioridade / impacto).

ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS projeto_estrategico BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS gut_gravidade INTEGER,
  ADD COLUMN IF NOT EXISTS gut_urgencia INTEGER,
  ADD COLUMN IF NOT EXISTS gut_tendencia INTEGER;

COMMENT ON COLUMN public.projects.projeto_estrategico IS 'Projeto prioritário no portfólio (visão estratégica)';
COMMENT ON COLUMN public.projects.gut_gravidade IS 'GUT: Gravidade (1-5)';
COMMENT ON COLUMN public.projects.gut_urgencia IS 'GUT: Urgência (1-5)';
COMMENT ON COLUMN public.projects.gut_tendencia IS 'GUT: Tendência (1-5)';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'chk_projects_gut_range'
  ) THEN
    ALTER TABLE public.projects
      ADD CONSTRAINT chk_projects_gut_range CHECK (
        (gut_gravidade IS NULL OR (gut_gravidade BETWEEN 1 AND 5))
        AND (gut_urgencia IS NULL OR (gut_urgencia BETWEEN 1 AND 5))
        AND (gut_tendencia IS NULL OR (gut_tendencia BETWEEN 1 AND 5))
      );
  END IF;
END $$;

-- Atualiza o cache de schema do PostgREST (Supabase) após ALTER.
NOTIFY pgrst, 'reload schema';
