-- =============================================================================
-- TAP: snapshot de quem cadastrou, trilha de envio/aprovação, responsáveis por
-- etapa (área) e entrega (demanda). Executar após gestao_projetos_termo_abertura_raci.sql
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Registro imutável do preenchimento inicial + trilha de aprovação do TAP
ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS tap_registro_nome TEXT,
  ADD COLUMN IF NOT EXISTS tap_registro_cargo TEXT,
  ADD COLUMN IF NOT EXISTS tap_registro_matricula TEXT,
  ADD COLUMN IF NOT EXISTS tap_registro_unidade TEXT,
  ADD COLUMN IF NOT EXISTS tap_registro_em TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS tap_enviado_em TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS tap_aprovado_em TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS tap_aprovado_por UUID REFERENCES public.usuarios (id) ON DELETE SET NULL;

COMMENT ON COLUMN public.projects.tap_registro_nome IS 'Snapshot: nome de quem cadastrou o TAP';
COMMENT ON COLUMN public.projects.tap_registro_cargo IS 'Snapshot: cargo no ato do cadastro';
COMMENT ON COLUMN public.projects.tap_registro_matricula IS 'Snapshot: matrícula funcional';
COMMENT ON COLUMN public.projects.tap_registro_unidade IS 'Snapshot: unidade de lotação';
COMMENT ON COLUMN public.projects.tap_registro_em IS 'Data/hora UTC do primeiro registro gravado';
COMMENT ON COLUMN public.projects.tap_enviado_em IS 'Quando o TAP foi enviado para análise (status em_analise)';
COMMENT ON COLUMN public.projects.tap_aprovado_em IS 'Quando o patrocinador aprovou e o projeto entrou em execução';
COMMENT ON COLUMN public.projects.tap_aprovado_por IS 'Usuário que homologou o TAP';

-- Responsável pela etapa (área) e pela entrega (demanda); tarefas já possuem responsavel_id
ALTER TABLE public.project_areas
  ADD COLUMN IF NOT EXISTS responsavel_id UUID REFERENCES public.usuarios (id) ON DELETE SET NULL;

ALTER TABLE public.project_demands
  ADD COLUMN IF NOT EXISTS responsavel_id UUID REFERENCES public.usuarios (id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_project_areas_responsavel ON public.project_areas (responsavel_id);
CREATE INDEX IF NOT EXISTS idx_project_demands_responsavel ON public.project_demands (responsavel_id);

COMMENT ON COLUMN public.project_areas.responsavel_id IS 'Servidor responsável pela etapa/fase';
COMMENT ON COLUMN public.project_demands.responsavel_id IS 'Servidor responsável pela entrega (demanda)';
