-- Classificações externas CATMED (RENEM medicamentos): domínios reutilizáveis + vínculo no medicamento.
-- Executar no Supabase SQL Editor após backup.
-- Duplicidade: nome_normalizado = lower(trim(nome)) único por tabela.

CREATE TABLE IF NOT EXISTS public.catmed_opcoes_conservacao (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL CHECK (length(trim(nome)) > 0),
  nome_normalizado TEXT GENERATED ALWAYS AS (lower(trim(nome))) STORED,
  created_at TIMESTAMPTZ DEFAULT now(),
  CONSTRAINT uq_catmed_opcoes_conservacao_norm UNIQUE (nome_normalizado)
);

CREATE TABLE IF NOT EXISTS public.catmed_opcoes_atencao_especial (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL CHECK (length(trim(nome)) > 0),
  nome_normalizado TEXT GENERATED ALWAYS AS (lower(trim(nome))) STORED,
  created_at TIMESTAMPTZ DEFAULT now(),
  CONSTRAINT uq_catmed_opcoes_atencao_norm UNIQUE (nome_normalizado)
);

CREATE TABLE IF NOT EXISTS public.catmed_opcoes_classe_terapeutica (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL CHECK (length(trim(nome)) > 0),
  nome_normalizado TEXT GENERATED ALWAYS AS (lower(trim(nome))) STORED,
  created_at TIMESTAMPTZ DEFAULT now(),
  CONSTRAINT uq_catmed_opcoes_classe_terap_norm UNIQUE (nome_normalizado)
);

ALTER TABLE public.catmed_medicamentos
  ADD COLUMN IF NOT EXISTS conservacao_id UUID REFERENCES public.catmed_opcoes_conservacao(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS atencao_especial_id UUID REFERENCES public.catmed_opcoes_atencao_especial(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS classe_terapeutica_id UUID REFERENCES public.catmed_opcoes_classe_terapeutica(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_catmed_medicamentos_conservacao ON public.catmed_medicamentos(conservacao_id);
CREATE INDEX IF NOT EXISTS idx_catmed_medicamentos_atencao ON public.catmed_medicamentos(atencao_especial_id);
CREATE INDEX IF NOT EXISTS idx_catmed_medicamentos_classe ON public.catmed_medicamentos(classe_terapeutica_id);

-- Snapshot nas atas (propagação no momento da inclusão do item)
ALTER TABLE public.ata_credor_itens
  ADD COLUMN IF NOT EXISTS catmed_conservacao_label TEXT,
  ADD COLUMN IF NOT EXISTS catmed_atencao_especial_label TEXT,
  ADD COLUMN IF NOT EXISTS catmed_classe_terapeutica_label TEXT;

COMMENT ON COLUMN public.ata_credor_itens.catmed_conservacao_label IS 'Rótulo de conservação CATMED copiado na inclusão do item';
COMMENT ON COLUMN public.ata_credor_itens.catmed_atencao_especial_label IS 'Rótulo de atenção especial CATMED copiado na inclusão do item';
COMMENT ON COLUMN public.ata_credor_itens.catmed_classe_terapeutica_label IS 'Rótulo de classe terapêutica CATMED copiado na inclusão do item';

-- RLS (alinhado ao catmed_medicamentos)
ALTER TABLE public.catmed_opcoes_conservacao ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.catmed_opcoes_atencao_especial ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.catmed_opcoes_classe_terapeutica ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "catmed_opcoes_conservacao_select_auth" ON public.catmed_opcoes_conservacao;
DROP POLICY IF EXISTS "catmed_opcoes_conservacao_insert_auth" ON public.catmed_opcoes_conservacao;
DROP POLICY IF EXISTS "catmed_opcoes_conservacao_update_auth" ON public.catmed_opcoes_conservacao;
CREATE POLICY "catmed_opcoes_conservacao_select_auth" ON public.catmed_opcoes_conservacao FOR SELECT TO authenticated USING (true);
CREATE POLICY "catmed_opcoes_conservacao_insert_auth" ON public.catmed_opcoes_conservacao FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "catmed_opcoes_conservacao_update_auth" ON public.catmed_opcoes_conservacao FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "catmed_opcoes_atencao_select_auth" ON public.catmed_opcoes_atencao_especial;
DROP POLICY IF EXISTS "catmed_opcoes_atencao_insert_auth" ON public.catmed_opcoes_atencao_especial;
DROP POLICY IF EXISTS "catmed_opcoes_atencao_update_auth" ON public.catmed_opcoes_atencao_especial;
CREATE POLICY "catmed_opcoes_atencao_select_auth" ON public.catmed_opcoes_atencao_especial FOR SELECT TO authenticated USING (true);
CREATE POLICY "catmed_opcoes_atencao_insert_auth" ON public.catmed_opcoes_atencao_especial FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "catmed_opcoes_atencao_update_auth" ON public.catmed_opcoes_atencao_especial FOR UPDATE TO authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "catmed_opcoes_classe_select_auth" ON public.catmed_opcoes_classe_terapeutica;
DROP POLICY IF EXISTS "catmed_opcoes_classe_insert_auth" ON public.catmed_opcoes_classe_terapeutica;
DROP POLICY IF EXISTS "catmed_opcoes_classe_update_auth" ON public.catmed_opcoes_classe_terapeutica;
CREATE POLICY "catmed_opcoes_classe_select_auth" ON public.catmed_opcoes_classe_terapeutica FOR SELECT TO authenticated USING (true);
CREATE POLICY "catmed_opcoes_classe_insert_auth" ON public.catmed_opcoes_classe_terapeutica FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "catmed_opcoes_classe_update_auth" ON public.catmed_opcoes_classe_terapeutica FOR UPDATE TO authenticated USING (true) WITH CHECK (true);
