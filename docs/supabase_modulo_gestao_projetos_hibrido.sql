-- =============================================================================
-- Módulo: Gestão de Projetos Híbrido (TI, Obras, Aquisições)
-- Supabase / PostgreSQL — tabelas, FKs, triggers de datas e RLS básico.
-- Pré-requisito: public.usuarios com coluna id do MESMO tipo que esta FK.
-- Se usuarios.id for UUID (comum no Supabase), use UUID abaixo. Se for TEXT, troque
-- usuario_id / created_by / responsavel_id para TEXT.
-- =============================================================================

-- Extensão para UUID (geralmente já habilitada no Supabase)
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- -----------------------------------------------------------------------------
-- Times e membros (usuários podem estar em vários times)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.teams (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL,
  descricao TEXT,
  categoria TEXT, -- ex.: TI, Obras, Aquisições (livre)
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.team_members (
  team_id UUID NOT NULL REFERENCES public.teams(id) ON DELETE CASCADE,
  usuario_id UUID NOT NULL REFERENCES public.usuarios(id) ON DELETE CASCADE,
  papel TEXT NOT NULL DEFAULT 'membro',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (team_id, usuario_id)
);

CREATE INDEX IF NOT EXISTS idx_team_members_usuario ON public.team_members(usuario_id);

-- -----------------------------------------------------------------------------
-- Projeto mãe > Áreas > Demandas > Tarefas
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.projects (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL,
  descricao TEXT,
  tipo_projeto TEXT, -- hibrido | ti | obras | aquisicoes (livre / app)
  data_inicio DATE NOT NULL,
  data_fim DATE NOT NULL,
  created_by UUID REFERENCES public.usuarios(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_projects_dates CHECK (data_inicio <= data_fim)
);

CREATE TABLE IF NOT EXISTS public.project_areas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  team_id UUID NOT NULL REFERENCES public.teams(id),
  nome TEXT NOT NULL,
  data_inicio DATE NOT NULL,
  data_fim DATE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_project_areas_dates CHECK (data_inicio <= data_fim)
);

CREATE INDEX IF NOT EXISTS idx_project_areas_project ON public.project_areas(project_id);
CREATE INDEX IF NOT EXISTS idx_project_areas_team ON public.project_areas(team_id);

-- tipo_rito: agile (Scrum/sprint) | waterfall (obra/cascata)
CREATE TABLE IF NOT EXISTS public.project_demands (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  area_id UUID NOT NULL REFERENCES public.project_areas(id) ON DELETE CASCADE,
  nome TEXT NOT NULL,
  descricao TEXT,
  tipo_rito TEXT NOT NULL CHECK (tipo_rito IN ('agile', 'waterfall')),
  data_inicio DATE NOT NULL,
  data_fim DATE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_project_demands_dates CHECK (data_inicio <= data_fim)
);

CREATE INDEX IF NOT EXISTS idx_project_demands_area ON public.project_demands(area_id);

CREATE TABLE IF NOT EXISTS public.tasks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  demand_id UUID NOT NULL REFERENCES public.project_demands(id) ON DELETE CASCADE,
  titulo TEXT NOT NULL,
  descricao TEXT,
  por_que TEXT,
  onde TEXT,
  como TEXT,
  quanto NUMERIC(15,2),
  status TEXT NOT NULL DEFAULT 'aberta' CHECK (status IN ('aberta', 'em_andamento', 'revisao', 'concluida')),
  data_inicio DATE NOT NULL,
  data_fim DATE NOT NULL,
  responsavel_id UUID REFERENCES public.usuarios(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_tasks_dates CHECK (data_inicio <= data_fim)
);

CREATE INDEX IF NOT EXISTS idx_tasks_demand ON public.tasks(demand_id);

-- -----------------------------------------------------------------------------
-- Triggers: filhos não podem extrapolar datas do pai (regra de ouro)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_gp_area_dentro_projeto()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  p_ini DATE;
  p_fim DATE;
BEGIN
  SELECT data_inicio, data_fim INTO p_ini, p_fim
  FROM public.projects WHERE id = NEW.project_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Projeto não encontrado';
  END IF;
  IF NEW.data_inicio < p_ini OR NEW.data_fim > p_fim THEN
    RAISE EXCEPTION 'project_areas: período (%)–(%) fora do projeto (%)–(%)',
      NEW.data_inicio, NEW.data_fim, p_ini, p_fim;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gp_area_dentro_projeto ON public.project_areas;
CREATE TRIGGER trg_gp_area_dentro_projeto
  BEFORE INSERT OR UPDATE ON public.project_areas
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_area_dentro_projeto();

CREATE OR REPLACE FUNCTION public.fn_gp_projeto_nao_encolhe_sobre_areas()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND (
    NEW.data_inicio IS DISTINCT FROM OLD.data_inicio OR
    NEW.data_fim IS DISTINCT FROM OLD.data_fim
  ) THEN
    IF EXISTS (
      SELECT 1 FROM public.project_areas pa
      WHERE pa.project_id = NEW.id
        AND (pa.data_inicio < NEW.data_inicio OR pa.data_fim > NEW.data_fim)
    ) THEN
      RAISE EXCEPTION 'projects: ajuste ou remova áreas que ficariam fora do novo período';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gp_projeto_encolhimento ON public.projects;
CREATE TRIGGER trg_gp_projeto_encolhimento
  BEFORE UPDATE ON public.projects
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_projeto_nao_encolhe_sobre_areas();

CREATE OR REPLACE FUNCTION public.fn_gp_demanda_dentro_area()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  a_ini DATE;
  a_fim DATE;
BEGIN
  SELECT data_inicio, data_fim INTO a_ini, a_fim
  FROM public.project_areas WHERE id = NEW.area_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Área não encontrada';
  END IF;
  IF NEW.data_inicio < a_ini OR NEW.data_fim > a_fim THEN
    RAISE EXCEPTION 'project_demands: período fora da área (%)–(%)', a_ini, a_fim;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gp_demanda_dentro_area ON public.project_demands;
CREATE TRIGGER trg_gp_demanda_dentro_area
  BEFORE INSERT OR UPDATE ON public.project_demands
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_demanda_dentro_area();

CREATE OR REPLACE FUNCTION public.fn_gp_area_nao_encolhe_sobre_demandas()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND (
    NEW.data_inicio IS DISTINCT FROM OLD.data_inicio OR
    NEW.data_fim IS DISTINCT FROM OLD.data_fim
  ) THEN
    IF EXISTS (
      SELECT 1 FROM public.project_demands d
      WHERE d.area_id = NEW.id
        AND (d.data_inicio < NEW.data_inicio OR d.data_fim > NEW.data_fim)
    ) THEN
      RAISE EXCEPTION 'project_areas: existem demandas fora do novo período da área';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gp_area_encolhimento ON public.project_areas;
CREATE TRIGGER trg_gp_area_encolhimento
  BEFORE UPDATE ON public.project_areas
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_area_nao_encolhe_sobre_demandas();

CREATE OR REPLACE FUNCTION public.fn_gp_tarefa_dentro_demanda()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  d_ini DATE;
  d_fim DATE;
BEGIN
  SELECT data_inicio, data_fim INTO d_ini, d_fim
  FROM public.project_demands WHERE id = NEW.demand_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Demanda não encontrada';
  END IF;
  IF NEW.data_inicio < d_ini OR NEW.data_fim > d_fim THEN
    RAISE EXCEPTION 'tasks: período fora da demanda (%)–(%)', d_ini, d_fim;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gp_tarefa_dentro_demanda ON public.tasks;
CREATE TRIGGER trg_gp_tarefa_dentro_demanda
  BEFORE INSERT OR UPDATE ON public.tasks
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_tarefa_dentro_demanda();

CREATE OR REPLACE FUNCTION public.fn_gp_demanda_nao_encolhe_sobre_tarefas()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND (
    NEW.data_inicio IS DISTINCT FROM OLD.data_inicio OR
    NEW.data_fim IS DISTINCT FROM OLD.data_fim
  ) THEN
    IF EXISTS (
      SELECT 1 FROM public.tasks t
      WHERE t.demand_id = NEW.id
        AND (t.data_inicio < NEW.data_inicio OR t.data_fim > NEW.data_fim)
    ) THEN
      RAISE EXCEPTION 'project_demands: existem tarefas fora do novo período da demanda';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gp_demanda_encolhimento ON public.project_demands;
CREATE TRIGGER trg_gp_demanda_encolhimento
  BEFORE UPDATE ON public.project_demands
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_demanda_nao_encolhe_sobre_tarefas();

-- -----------------------------------------------------------------------------
-- updated_at automático
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_gp_set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_teams_updated ON public.teams;
CREATE TRIGGER trg_teams_updated BEFORE UPDATE ON public.teams
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_set_updated_at();

DROP TRIGGER IF EXISTS trg_projects_updated ON public.projects;
CREATE TRIGGER trg_projects_updated BEFORE UPDATE ON public.projects
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_set_updated_at();

DROP TRIGGER IF EXISTS trg_project_areas_updated ON public.project_areas;
CREATE TRIGGER trg_project_areas_updated BEFORE UPDATE ON public.project_areas
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_set_updated_at();

DROP TRIGGER IF EXISTS trg_project_demands_updated ON public.project_demands;
CREATE TRIGGER trg_project_demands_updated BEFORE UPDATE ON public.project_demands
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_set_updated_at();

DROP TRIGGER IF EXISTS trg_tasks_updated ON public.tasks;
CREATE TRIGGER trg_tasks_updated BEFORE UPDATE ON public.tasks
  FOR EACH ROW EXECUTE FUNCTION public.fn_gp_set_updated_at();

-- -----------------------------------------------------------------------------
-- RLS (ajuste políticas ao seu modelo de permissão)
-- -----------------------------------------------------------------------------
ALTER TABLE public.teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_areas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_demands ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;

-- Usuário autenticado: leitura/escrita (restrinja depois por time/projeto)
-- DROP antes do CREATE permite reexecutar o script sem erro 42710.
DROP POLICY IF EXISTS gp_teams_all ON public.teams;
CREATE POLICY gp_teams_all ON public.teams FOR ALL TO authenticated
  USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS gp_team_members_all ON public.team_members;
CREATE POLICY gp_team_members_all ON public.team_members FOR ALL TO authenticated
  USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS gp_projects_all ON public.projects;
CREATE POLICY gp_projects_all ON public.projects FOR ALL TO authenticated
  USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS gp_project_areas_all ON public.project_areas;
CREATE POLICY gp_project_areas_all ON public.project_areas FOR ALL TO authenticated
  USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS gp_project_demands_all ON public.project_demands;
CREATE POLICY gp_project_demands_all ON public.project_demands FOR ALL TO authenticated
  USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS gp_tasks_all ON public.tasks;
CREATE POLICY gp_tasks_all ON public.tasks FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

COMMENT ON TABLE public.projects IS 'Projeto mãe (macro prazo)';
COMMENT ON TABLE public.project_areas IS 'Área do projeto vinculada a um time responsável';
COMMENT ON TABLE public.project_demands IS 'Demanda/sprint/etapa; tipo_rito agile|waterfall';
COMMENT ON TABLE public.tasks IS 'Tarefa vinculada à demanda; datas contidas na demanda';
