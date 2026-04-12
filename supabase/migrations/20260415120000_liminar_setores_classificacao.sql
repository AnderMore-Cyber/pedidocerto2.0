-- SisLiminar: setores competentes (sigla + descrição + competências) e classificação (fase / natureza).

CREATE TABLE IF NOT EXISTS public.liminar_setores (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sigla TEXT NOT NULL,
  descricao TEXT NOT NULL DEFAULT '',
  competencias TEXT NOT NULL DEFAULT '',
  categoria TEXT,
  ativo BOOLEAN NOT NULL DEFAULT true,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT liminar_setores_sigla_unique UNIQUE (sigla)
);

DROP TRIGGER IF EXISTS trg_liminar_setores_updated ON public.liminar_setores;
CREATE TRIGGER trg_liminar_setores_updated
  BEFORE UPDATE ON public.liminar_setores
  FOR EACH ROW EXECUTE FUNCTION public.fn_liminares_set_updated_at();

COMMENT ON TABLE public.liminar_setores IS 'SisLiminar: setores/órgãos competentes (sigla, descrição, competências editáveis)';
COMMENT ON COLUMN public.liminar_setores.competencias IS 'Texto livre: atribuições e competências do setor';

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS setor_competente_id UUID REFERENCES public.liminar_setores(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS classificacao_status TEXT,
  ADD COLUMN IF NOT EXISTS classificacao_situacao TEXT,
  ADD COLUMN IF NOT EXISTS classificacao_situacao_complemento TEXT;

COMMENT ON COLUMN public.liminares.setor_competente_id IS 'FK opcional para liminar_setores; setor_competente texto pode espelhar sigla/descrição';
COMMENT ON COLUMN public.liminares.classificacao_status IS 'Fase administrativa: SOBRESTADO, ANALISADO, BLOQUEIO, AGUARDANDO_INFORMACOES, ARQUIVADO, AGUARDANDO_DECISAO, ATENDIMENTO_INICIAL_PRESTADO';
COMMENT ON COLUMN public.liminares.classificacao_situacao IS 'Natureza: CONVENIO, SUS, DEPOSITO_JUDICIAL, OBITO, TERMO, PRIVADO, DESISTENCIA, CEJUSC';
COMMENT ON COLUMN public.liminares.classificacao_situacao_complemento IS 'Detalhe obrigatório na UI quando classificacao_situacao preenchida';

UPDATE public.liminares
SET classificacao_status = 'ATENDIMENTO_INICIAL_PRESTADO'
WHERE classificacao_status IS NULL;

ALTER TABLE public.liminares
  ALTER COLUMN classificacao_status SET DEFAULT 'ATENDIMENTO_INICIAL_PRESTADO',
  ALTER COLUMN classificacao_status SET NOT NULL;

ALTER TABLE public.liminar_setores ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS liminar_setores_all_authenticated ON public.liminar_setores;
CREATE POLICY liminar_setores_all_authenticated ON public.liminar_setores
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Seed (idempotente por sigla)
INSERT INTO public.liminar_setores (sigla, descricao, competencias, categoria, sort_order)
VALUES
  (
    'CEJUSC',
    'Centro Judiciário de Solução de Conflitos e Cidadania',
    'Mediação e conciliação de conflitos; audiências e tentativas de acordo em sede judicial.',
    'juridico',
    10
  ),
  (
    'CT',
    'Conselho Tutelar',
    'Zelar pelos direitos da criança e do adolescente; medidas de proteção e encaminhamentos.',
    'juridico',
    20
  ),
  (
    'DPE',
    'Defensoria Pública do Estado',
    'Patrocínio da parte necessitada em processos e atendimentos de natureza estadual (genérico).',
    'juridico',
    30
  ),
  (
    'DPMT',
    'Defensoria Pública do Estado de Mato Grosso',
    'Defesa e patrocínio em demandas estaduais em MT; atendimento à população em vulnerabilidade.',
    'juridico',
    40
  ),
  (
    'DPU',
    'Defensoria Pública da União',
    'Atuação em matérias de competência federal e processos perante a Justiça Federal.',
    'juridico',
    50
  ),
  (
    'MPMT',
    'Ministério Público do Estado de Mato Grosso',
    'Controle externo da atividade policial; ação civil pública; fiscalização de direitos e interesses sociais.',
    'juridico',
    60
  ),
  (
    'PGE',
    'Procuradoria-Geral do Estado',
    'Representação judicial e extrajudicial do Estado; defesa dos interesses do ente público.',
    'juridico',
    70
  ),
  (
    'UNIJUR',
    'Unidade / núcleo de prática jurídica universitária',
    'Estágio supervisionado e prática jurídica acadêmica em parceria com a instituição de ensino.',
    'juridico',
    80
  ),
  (
    'CRIDAC',
    'Centro de Reabilitação Integral Dom Aquino Corrêa',
    'Referência em reabilitação em Mato Grosso; continuidade de cuidados e terapias especializadas.',
    'saude_mt',
    90
  ),
  (
    'HC-TFD',
    'Hospital de Clínicas — Tratamento Fora de Domicílio (TFD)',
    'Organização de deslocamento e tratamento fora do município de residência quando indicado.',
    'saude_mt',
    100
  ),
  (
    'LACEN',
    'Laboratório Central de Saúde Pública',
    'Vigilância epidemiológica; análises laboratoriais de referência para a saúde pública.',
    'saude_mt',
    110
  ),
  (
    'SAF',
    'Secretaria Adjunta de Fazenda / setor de apoio financeiro',
    'Apoio a questões orçamentárias, financeiras e de execução de despesas vinculadas ao caso.',
    'administrativo',
    120
  ),
  (
    'CONTAS',
    'Prestação de contas / faturamento',
    'Conferência de documentação, faturamento e prestação de contas de recursos aplicados.',
    'interno',
    130
  ),
  (
    'DPVG',
    'Defensoria Pública de Várzea Grande',
    'Atendimento e defesa técnica na comarca de Várzea Grande (MT).',
    'juridico',
    140
  ),
  (
    'ATCRUE',
    'Sigla interna de controle (ATCRUE)',
    'Fluxo interno da instituição — ajuste descrição e competências conforme portaria local.',
    'interno',
    150
  ),
  (
    'CATCR',
    'Sigla interna de controle (CATCR)',
    'Fluxo interno da instituição — ajuste descrição e competências conforme portaria local.',
    'interno',
    160
  ),
  (
    'DMPT',
    'Sigla interna de controle (DMPT)',
    'Fluxo interno da instituição — ajuste descrição e competências conforme portaria local.',
    'interno',
    170
  ),
  (
    'GBSAOF',
    'Gabinete / gerência de orçamento e finanças (referência interna)',
    'Apoio a orçamento, finanças e alçadas internas relacionadas ao processo.',
    'interno',
    180
  )
ON CONFLICT (sigla) DO NOTHING;
