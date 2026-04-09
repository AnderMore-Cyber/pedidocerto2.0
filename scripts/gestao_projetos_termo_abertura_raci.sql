-- =============================================================================
-- Migração: Termo de Abertura (cadastro de projetos setor público) + Equipe RACI
-- Executar no SQL Editor do Supabase após docs/supabase_modulo_gestao_projetos_hibrido.sql
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- -----------------------------------------------------------------------------
-- Colunas adicionais em projects (prazos continuam data_inicio / data_fim)
-- -----------------------------------------------------------------------------
ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS orgao_unidade TEXT,
  ADD COLUMN IF NOT EXISTS justificativa TEXT,
  ADD COLUMN IF NOT EXISTS objetivos TEXT,
  ADD COLUMN IF NOT EXISTS escopo TEXT,
  ADD COLUMN IF NOT EXISTS orcamento_estimado NUMERIC(15, 2),
  ADD COLUMN IF NOT EXISTS patrocinador_id UUID REFERENCES public.usuarios (id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS gerente_projeto_id UUID REFERENCES public.usuarios (id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS alinhamento_estrategico TEXT,
  ADD COLUMN IF NOT EXISTS riscos_iniciais JSONB NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'rascunho',
  ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS sei_numero_processo TEXT,
  ADD COLUMN IF NOT EXISTS pncp_identificador TEXT;

COMMENT ON COLUMN public.projects.orgao_unidade IS 'Órgão / unidade demandante';
COMMENT ON COLUMN public.projects.riscos_iniciais IS 'Lista JSON: [{ "descricao": "...", "tipo": "..." }]';
COMMENT ON COLUMN public.projects.status IS 'rascunho | em_analise | aprovado | em_execucao | suspenso | encerrado | cancelado';
COMMENT ON COLUMN public.projects.sei_numero_processo IS 'Reserva para integração SEI';
COMMENT ON COLUMN public.projects.pncp_identificador IS 'Reserva para integração PNCP';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'chk_projects_status'
  ) THEN
    ALTER TABLE public.projects
      ADD CONSTRAINT chk_projects_status CHECK (
        status IN (
          'rascunho',
          'em_analise',
          'aprovado',
          'em_execucao',
          'suspenso',
          'encerrado',
          'cancelado'
        )
      );
  END IF;
END $$;

-- tipo_projeto: validação preferencial no app (obra | ti | hibrido | outros); legado livre no banco

CREATE INDEX IF NOT EXISTS idx_projects_gerente ON public.projects (gerente_projeto_id);
CREATE INDEX IF NOT EXISTS idx_projects_patrocinador ON public.projects (patrocinador_id);
CREATE INDEX IF NOT EXISTS idx_projects_status ON public.projects (status);
CREATE INDEX IF NOT EXISTS idx_projects_deleted_at ON public.projects (deleted_at);

-- -----------------------------------------------------------------------------
-- Equipe do projeto + RACI (pivot com metadados)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.project_team_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid (),
  project_id UUID NOT NULL REFERENCES public.projects (id) ON DELETE CASCADE,
  usuario_id UUID NOT NULL REFERENCES public.usuarios (id) ON DELETE CASCADE,
  papel TEXT NOT NULL DEFAULT 'Membro',
  raci_codigo TEXT NOT NULL DEFAULT 'I' CHECK (raci_codigo IN ('R', 'A', 'C', 'I')),
  responsabilidades_raci JSONB NOT NULL DEFAULT '{}'::jsonb,
  data_designacao DATE,
  portaria_designacao TEXT,
  observacoes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_project_team_member UNIQUE (project_id, usuario_id)
);

CREATE INDEX IF NOT EXISTS idx_project_team_members_project ON public.project_team_members (project_id);
CREATE INDEX IF NOT EXISTS idx_project_team_members_usuario ON public.project_team_members (usuario_id);

COMMENT ON TABLE public.project_team_members IS 'Equipe responsável do projeto (matriz RACI por membro)';

DROP TRIGGER IF EXISTS trg_project_team_members_updated ON public.project_team_members;
CREATE TRIGGER trg_project_team_members_updated
  BEFORE UPDATE ON public.project_team_members
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_gp_set_updated_at ();

-- -----------------------------------------------------------------------------
-- RLS
-- -----------------------------------------------------------------------------
ALTER TABLE public.project_team_members ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS gp_project_team_members_all ON public.project_team_members;
CREATE POLICY gp_project_team_members_all ON public.project_team_members FOR ALL TO authenticated
  USING (true) WITH CHECK (true);
