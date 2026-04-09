-- TAP: etapa, entrega ou tarefa pode depender da conclusão de outra entrega (project_demands).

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
