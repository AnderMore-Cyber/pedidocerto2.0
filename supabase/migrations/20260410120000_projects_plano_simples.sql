-- Plano simples: apenas entregas e tarefas (uma área técnica na base; UI oculta etapas).
ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS plano_simples BOOLEAN NOT NULL DEFAULT false;

COMMENT ON COLUMN public.projects.plano_simples IS
  'true: cronograma simplificado (só entregas/tarefas na UI); false: etapas completas no TAP.';
