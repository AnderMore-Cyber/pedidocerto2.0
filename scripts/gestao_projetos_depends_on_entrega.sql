-- Executar no SQL Editor se a migration ainda não foi aplicada.
-- Ver supabase/migrations/20260407150000_plan_depends_on_delivery.sql

ALTER TABLE public.project_areas
  ADD COLUMN IF NOT EXISTS depends_on_demand_id UUID REFERENCES public.project_demands(id) ON DELETE SET NULL;

ALTER TABLE public.project_demands
  ADD COLUMN IF NOT EXISTS depends_on_demand_id UUID REFERENCES public.project_demands(id) ON DELETE SET NULL;

ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS depends_on_demand_id UUID REFERENCES public.project_demands(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_project_areas_depends_on_demand ON public.project_areas(depends_on_demand_id);
CREATE INDEX IF NOT EXISTS idx_project_demands_depends_on_demand ON public.project_demands(depends_on_demand_id);
CREATE INDEX IF NOT EXISTS idx_tasks_depends_on_demand ON public.tasks(depends_on_demand_id);

NOTIFY pgrst, 'reload schema';
