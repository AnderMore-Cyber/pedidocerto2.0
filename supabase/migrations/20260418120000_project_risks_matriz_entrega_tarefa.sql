-- Matriz de riscos persistida por projeto; campos de etapa, entrega e tarefa (SES Projetos).

CREATE TABLE IF NOT EXISTS public.project_risks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES public.projects (id) ON DELETE CASCADE,
  descricao_do_risco text NOT NULL,
  probabilidade int NOT NULL,
  impacto int NOT NULL,
  pontuacao_risco int GENERATED ALWAYS AS (probabilidade * impacto) STORED,
  plano_de_mitigacao text,
  status_do_risco text NOT NULL DEFAULT 'monitorado',
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT project_risks_prob_chk CHECK (probabilidade >= 1 AND probabilidade <= 5),
  CONSTRAINT project_risks_imp_chk CHECK (impacto >= 1 AND impacto <= 5),
  CONSTRAINT project_risks_status_chk CHECK (
    status_do_risco IN ('monitorado', 'ocorrido', 'mitigado')
  )
);

CREATE INDEX IF NOT EXISTS idx_project_risks_project_id
  ON public.project_risks (project_id);

COMMENT ON TABLE public.project_risks IS 'Riscos da matriz P×I vinculados ao projeto (execução).';
COMMENT ON COLUMN public.project_risks.plano_de_mitigacao IS 'Ações para reduzir probabilidade ou impacto.';
COMMENT ON COLUMN public.project_risks.status_do_risco IS 'monitorado | ocorrido | mitigado';

ALTER TABLE public.project_areas
  ADD COLUMN IF NOT EXISTS marco_de_conclusao boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.project_areas.marco_de_conclusao IS 'Indica marco (milestone) ao concluir esta etapa.';

ALTER TABLE public.project_demands
  ADD COLUMN IF NOT EXISTS criterios_de_aceite text,
  ADD COLUMN IF NOT EXISTS responsavel_aprovacao_id uuid REFERENCES public.usuarios (id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS data_limite date,
  ADD COLUMN IF NOT EXISTS risco_vinculado_id uuid REFERENCES public.project_risks (id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_project_demands_risco_vinculado
  ON public.project_demands (risco_vinculado_id);

COMMENT ON COLUMN public.project_demands.criterios_de_aceite IS 'Critérios objetivos de prontidão da entrega.';
COMMENT ON COLUMN public.project_demands.responsavel_aprovacao_id IS 'Quem homologa / assina a entrega.';
COMMENT ON COLUMN public.project_demands.data_limite IS 'Prazo crítico da entrega (sem data de início adicional).';
COMMENT ON COLUMN public.project_demands.risco_vinculado_id IS 'Risco macro do projeto associado a esta entrega.';

ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS estimativa_esforco text,
  ADD COLUMN IF NOT EXISTS tem_impedimento boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS impedimento_texto text;

COMMENT ON COLUMN public.tasks.estimativa_esforco IS 'Horas ou story points (texto livre).';
COMMENT ON COLUMN public.tasks.tem_impedimento IS 'Se true, bloqueia a entrega até resolução.';
COMMENT ON COLUMN public.tasks.impedimento_texto IS 'Descrição do impedimento operacional.';

ALTER TABLE public.project_risks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS public_auth_all_project_risks ON public.project_risks;
CREATE POLICY public_auth_all_project_risks ON public.project_risks
  FOR ALL TO authenticated USING (true) WITH CHECK (true);
