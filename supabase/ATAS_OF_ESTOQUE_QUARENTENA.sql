-- ============================================================
-- ARP / OF / Recebimento / Lote / Quarentena
-- Base para fluxo:
-- Ata -> Emissão OF -> Recebimento NF -> Lote (Quarentena) -> Atesto
-- ============================================================

-- Requisito: tabelas de atas já existentes (ATAS_CADASTRO_MANUAL.sql)
-- - public.atas
-- - public.ata_credor_itens
-- - public.unidades_medida

-- ------------------------------------------------------------
-- 1) Ordem de Fornecimento (cabeçalho)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.ordens_fornecimento (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_ata_vinculada UUID NOT NULL REFERENCES public.atas(id) ON DELETE CASCADE,
  numero_of TEXT NOT NULL,
  id_empenho TEXT,
  status_of TEXT NOT NULL DEFAULT 'Pendente'
    CHECK (status_of IN ('Pendente', 'Enviada', 'Recebida Parcial', 'Concluída', 'Cancelada')),
  data_emissao TIMESTAMPTZ NOT NULL DEFAULT now(),
  data_limite_entrega TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_of_ata ON public.ordens_fornecimento(id_ata_vinculada);
CREATE INDEX IF NOT EXISTS idx_of_status ON public.ordens_fornecimento(status_of);
CREATE INDEX IF NOT EXISTS idx_of_data_emissao ON public.ordens_fornecimento(data_emissao DESC);
CREATE UNIQUE INDEX IF NOT EXISTS uq_of_numero_por_ata
  ON public.ordens_fornecimento(id_ata_vinculada, numero_of);

-- ------------------------------------------------------------
-- 2) Itens da OF (snapshot de saldo e valor da ata)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.ordens_fornecimento_itens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_ordem_fornecimento UUID NOT NULL REFERENCES public.ordens_fornecimento(id) ON DELETE CASCADE,
  id_produto_ata UUID NOT NULL REFERENCES public.ata_credor_itens(id) ON DELETE RESTRICT,
  quantidade_solicitada NUMERIC(16,4) NOT NULL CHECK (quantidade_solicitada > 0),
  valor_unitario_ata NUMERIC(16,6) NOT NULL CHECK (valor_unitario_ata >= 0),
  saldo_remanescente_ata_snapshot NUMERIC(16,4) NOT NULL CHECK (saldo_remanescente_ata_snapshot >= 0),
  quantidade_recebida NUMERIC(16,4) NOT NULL DEFAULT 0 CHECK (quantidade_recebida >= 0),
  unidade_medida_ata TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT ck_of_item_recebida_lte_solicitada CHECK (quantidade_recebida <= quantidade_solicitada)
);

CREATE INDEX IF NOT EXISTS idx_of_item_of_id
  ON public.ordens_fornecimento_itens(id_ordem_fornecimento);
CREATE INDEX IF NOT EXISTS idx_of_item_produto_ata
  ON public.ordens_fornecimento_itens(id_produto_ata);

-- ------------------------------------------------------------
-- 3) Tabela de conversão de unidade de medida (de-para)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.conversao_unidades_medida (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  unidade_origem TEXT NOT NULL,
  unidade_destino TEXT NOT NULL,
  fator_multiplicador NUMERIC(16,6) NOT NULL CHECK (fator_multiplicador > 0),
  ativo BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_conversao_unidade UNIQUE (unidade_origem, unidade_destino)
);

CREATE INDEX IF NOT EXISTS idx_conversao_origem_destino
  ON public.conversao_unidades_medida(unidade_origem, unidade_destino);

-- ------------------------------------------------------------
-- 4) Lotes de estoque (entrada em quarentena por padrão)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.lotes_estoque (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  id_ordem_fornecimento_item UUID NOT NULL REFERENCES public.ordens_fornecimento_itens(id) ON DELETE CASCADE,
  numero_lote TEXT NOT NULL,
  data_fabricacao DATE,
  data_validade DATE NOT NULL,
  fabricante TEXT,
  quantidade_entrada NUMERIC(16,4) NOT NULL CHECK (quantidade_entrada > 0),
  quantidade_disponivel NUMERIC(16,4) NOT NULL CHECK (quantidade_disponivel >= 0),
  status_lote TEXT NOT NULL DEFAULT 'Quarentena'
    CHECK (status_lote IN ('Quarentena', 'Disponível', 'Reprovado')),
  atestado_em TIMESTAMPTZ,
  atestado_por TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT ck_lote_validade_maior_igual_fabricacao
    CHECK (data_fabricacao IS NULL OR data_validade >= data_fabricacao),
  CONSTRAINT ck_lote_disponivel_lte_entrada
    CHECK (quantidade_disponivel <= quantidade_entrada)
);

CREATE INDEX IF NOT EXISTS idx_lote_of_item
  ON public.lotes_estoque(id_ordem_fornecimento_item);
CREATE INDEX IF NOT EXISTS idx_lote_status
  ON public.lotes_estoque(status_lote);
CREATE INDEX IF NOT EXISTS idx_lote_validade
  ON public.lotes_estoque(data_validade);

-- ------------------------------------------------------------
-- 5) Trigger genérico de updated_at
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_of_set_updated_at ON public.ordens_fornecimento;
CREATE TRIGGER trg_of_set_updated_at
BEFORE UPDATE ON public.ordens_fornecimento
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_of_itens_set_updated_at ON public.ordens_fornecimento_itens;
CREATE TRIGGER trg_of_itens_set_updated_at
BEFORE UPDATE ON public.ordens_fornecimento_itens
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_conversao_um_set_updated_at ON public.conversao_unidades_medida;
CREATE TRIGGER trg_conversao_um_set_updated_at
BEFORE UPDATE ON public.conversao_unidades_medida
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_lotes_set_updated_at ON public.lotes_estoque;
CREATE TRIGGER trg_lotes_set_updated_at
BEFORE UPDATE ON public.lotes_estoque
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

-- ------------------------------------------------------------
-- 6) Função de apoio para painel "Aproveitamento de Ata"
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW public.vw_aproveitamento_ata AS
SELECT
  a.id AS ata_id,
  a.numero_ata,
  COALESCE(SUM(aci.quantidade), 0)::NUMERIC(16,4) AS qtd_total_ata,
  COALESCE(SUM(ofi.quantidade_recebida), 0)::NUMERIC(16,4) AS qtd_entregue_ata,
  CASE
    WHEN COALESCE(SUM(aci.quantidade), 0) > 0
      THEN ROUND((COALESCE(SUM(ofi.quantidade_recebida), 0) / SUM(aci.quantidade)) * 100, 2)
    ELSE 0
  END AS pct_aproveitamento
FROM public.atas a
LEFT JOIN public.ata_credores ac ON ac.ata_id = a.id
LEFT JOIN public.ata_credor_itens aci ON aci.ata_credor_id = ac.id
LEFT JOIN public.ordens_fornecimento_itens ofi ON ofi.id_produto_ata = aci.id
GROUP BY a.id, a.numero_ata;

COMMENT ON TABLE public.ordens_fornecimento IS
'Cabeçalho da Ordem de Fornecimento vinculada à ata.';
COMMENT ON TABLE public.ordens_fornecimento_itens IS
'Itens da OF com snapshot de saldo remanescente e valor unitário da ata.';
COMMENT ON TABLE public.conversao_unidades_medida IS
'Tabela de de-para de unidade de medida para conversão NF -> unidade operacional.';
COMMENT ON TABLE public.lotes_estoque IS
'Controle de lote no recebimento, com entrada padrão em quarentena.';
COMMENT ON VIEW public.vw_aproveitamento_ata IS
'Percentual de aproveitamento da ata com base em quantidade total pactuada e entregue.';

-- ============================================================
-- 7) RLS + permissões (padrão do projeto: ver supabase/migrations/cnes_tabelas.sql)
-- - Habilita RLS nas novas tabelas.
-- - Política "FOR ALL USING (true) WITH CHECK (true)" para authenticated.
-- - anon não recebe política: sem acesso via REST com chave anônima (ajuste se necessário).
-- - service_role ignora RLS no Supabase (Edge Functions / admin).
-- ============================================================

ALTER TABLE public.ordens_fornecimento ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ordens_fornecimento_itens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversao_unidades_medida ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lotes_estoque ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "ordens_fornecimento_authenticated_all" ON public.ordens_fornecimento;
CREATE POLICY "ordens_fornecimento_authenticated_all"
  ON public.ordens_fornecimento
  FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

DROP POLICY IF EXISTS "ordens_fornecimento_itens_authenticated_all" ON public.ordens_fornecimento_itens;
CREATE POLICY "ordens_fornecimento_itens_authenticated_all"
  ON public.ordens_fornecimento_itens
  FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

DROP POLICY IF EXISTS "conversao_unidades_medida_authenticated_all" ON public.conversao_unidades_medida;
CREATE POLICY "conversao_unidades_medida_authenticated_all"
  ON public.conversao_unidades_medida
  FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

DROP POLICY IF EXISTS "lotes_estoque_authenticated_all" ON public.lotes_estoque;
CREATE POLICY "lotes_estoque_authenticated_all"
  ON public.lotes_estoque
  FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ordens_fornecimento TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ordens_fornecimento_itens TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.conversao_unidades_medida TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.lotes_estoque TO authenticated;
GRANT SELECT ON public.vw_aproveitamento_ata TO authenticated;

