-- =============================================================================
-- Módulo: SisLiminar — liminares judiciais (Gestão Jurídica SES)
-- Ordem: 1) Garantir public.usuarios (id UUID) já existente no projeto.
--        2) Aplicar: SQL Editor no Dashboard OU, na raiz do repo (CLI):
--           supabase login
--           supabase link --project-ref SEU_PROJECT_REF
--           supabase db push
--           (migration espelhada: supabase/migrations/20260408120000_modulo_liminares.sql)
-- Tabelas: liminares, liminar_alertas
--
-- Anti-duplicata do processo judicial (CNJ, 20 dígitos): coluna processo_judicial_norm
-- e índice único parcial — ver migration supabase/migrations/20260412160000_liminar_processo_judicial_norm.sql
-- Registro do cadastro: registrado_em, registrante_nome, registrante_matricula —
--   supabase/migrations/20260412170000_liminar_registro_cadastro.sql
-- Imutabilidade desses campos após gravar: 20260412180000_liminar_registro_cadastro_imutavel.sql
-- Comarcas/varas TJMT (dropdown cadastro): 20260412210000_liminar_comarcas_varas_tjmt.sql
-- Leitura anon dessas tabelas (opcional): 20260412220000_liminar_comarcas_varas_tjmt_anon_read.sql
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- -----------------------------------------------------------------------------
-- Liminares (campos alinhados ao modelo Dart / app)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.liminares (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  processo_sigadoc TEXT NOT NULL,
  processo_apenso TEXT,
  valor_causa NUMERIC,
  nome_paciente TEXT NOT NULL,
  cpf_cns TEXT,
  representante TEXT,
  componente TEXT,
  especialidade TEXT NOT NULL,
  procedimento TEXT NOT NULL,
  prioridade TEXT NOT NULL,
  faixa_etaria TEXT,
  processo_judicial TEXT NOT NULL,
  natureza TEXT NOT NULL,
  patrono TEXT,
  vara TEXT NOT NULL,
  comarca TEXT NOT NULL,
  assessor_juridico_id UUID REFERENCES public.usuarios(id) ON DELETE SET NULL,
  assessor_juridico_nome TEXT NOT NULL DEFAULT '—',
  tecnico_responsavel_id UUID REFERENCES public.usuarios(id) ON DELETE SET NULL,
  tecnico_responsavel_nome TEXT,
  setor_competente TEXT,
  data_recebimento TIMESTAMPTZ NOT NULL,
  meio_recebimento TEXT NOT NULL,
  data_recebimento_assessor TIMESTAMPTZ,
  prazo_final TIMESTAMPTZ,
  documento_elaborado TEXT,
  data_encaminhamento_setor TIMESTAMPTZ,
  prazo_dado_setor_dias INTEGER,
  data_retorno_setor TIMESTAMPTZ,
  manifestacao_setor TEXT,
  status TEXT NOT NULL,
  andamento TEXT NOT NULL DEFAULT '',
  situacao_atual TEXT NOT NULL DEFAULT '',
  data_protocolo_cumprimento TIMESTAMPTZ,
  tipo_cumprimento TEXT,
  numero_protocolo TEXT,
  observacoes_cumprimento TEXT,
  data_manifestacao_autos TIMESTAMPTZ,
  urgencia BOOLEAN NOT NULL DEFAULT false,
  anexos_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  historico_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by UUID REFERENCES public.usuarios(id) ON DELETE SET NULL,
  updated_by UUID REFERENCES public.usuarios(id) ON DELETE SET NULL,
  CONSTRAINT liminares_processo_sigadoc_unique UNIQUE (processo_sigadoc)
);

CREATE INDEX IF NOT EXISTS idx_liminares_comarca ON public.liminares(comarca);
CREATE INDEX IF NOT EXISTS idx_liminares_status ON public.liminares(status);
CREATE INDEX IF NOT EXISTS idx_liminares_prazo_final ON public.liminares(prazo_final);
CREATE INDEX IF NOT EXISTS idx_liminares_assessor ON public.liminares(assessor_juridico_id);
CREATE INDEX IF NOT EXISTS idx_liminares_data_recebimento ON public.liminares(data_recebimento DESC);

-- -----------------------------------------------------------------------------
-- Alertas in-app (opcional; pode popular via job ou app)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.liminar_alertas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  liminar_id UUID REFERENCES public.liminares(id) ON DELETE CASCADE,
  tipo_badge TEXT NOT NULL,
  titulo TEXT NOT NULL,
  mensagem TEXT NOT NULL,
  lido BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_liminar_alertas_liminar ON public.liminar_alertas(liminar_id);
CREATE INDEX IF NOT EXISTS idx_liminar_alertas_created ON public.liminar_alertas(created_at DESC);

-- -----------------------------------------------------------------------------
-- updated_at
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_liminares_set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_liminares_updated ON public.liminares;
CREATE TRIGGER trg_liminares_updated
  BEFORE UPDATE ON public.liminares
  FOR EACH ROW EXECUTE FUNCTION public.fn_liminares_set_updated_at();

-- -----------------------------------------------------------------------------
-- RLS (ajuste por perfil quando necessário)
-- -----------------------------------------------------------------------------
ALTER TABLE public.liminares ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.liminar_alertas ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS liminares_all_authenticated ON public.liminares;
CREATE POLICY liminares_all_authenticated ON public.liminares
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS liminar_alertas_all_authenticated ON public.liminar_alertas;
CREATE POLICY liminar_alertas_all_authenticated ON public.liminar_alertas
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

COMMENT ON TABLE public.liminares IS 'SisLiminar: processos SIGADOC / liminares; historico_json e anexos_json no formato do app';
COMMENT ON TABLE public.liminar_alertas IS 'Alertas do módulo liminares';

-- -----------------------------------------------------------------------------
-- Pacientes (cadastro SisLiminar)
--   20260411140000_liminar_pacientes.sql — tabela inicial
--   20260412103000_liminar_pacientes_cpf_cns_cols.sql — cpf_digitos (11, único), cns_digitos (15, único)
-- Colunas em liminares: paciente_id, sexo_paciente

-- -----------------------------------------------------------------------------
-- Itens de atendimento + especialidades + procedimentos fora do SIGTAP
--   Migração: supabase/migrations/20260412140000_liminar_atendimento_especialidades_sigtap_custom.sql
--   - public.especialidades_medicas (nome único, foco adulto|pediatrica|neonatal|todas, seed CFM/AMB)
--   - public.sigtap_procedimentos_custom (nome único por lower(trim), created_by → usuarios)
--   - public.liminares.atendimento_itens_json JSONB default '[]' (lista: SIGTAP, consulta, cirurgia, custom)
-- As colunas especialidade e procedimento em liminares permanecem como resumo para listagens legadas.

-- -----------------------------------------------------------------------------
-- Prioridade DP estadual (P0–P3), distinta da prioridade clínica SUS
--   Migração: supabase/migrations/20260411120000_liminar_prioridade_dp_estadual.sql
--   - public.liminares.prioridade_dp_estadual TEXT NOT NULL DEFAULT 'P3'

-- -----------------------------------------------------------------------------
-- Demografia do paciente (faixa etária automática)
--   Migração: supabase/migrations/20260412150000_liminar_pacientes_data_nascimento_faixa.sql
--   - public.liminar_pacientes.data_nascimento DATE
--   - public.liminar_pacientes.faixa_etaria_cadastro TEXT (CRIANCA|ADOLESCENTE|ADULTO|IDOSO quando sem DN)
