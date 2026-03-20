-- Vincula itens de patrimônio importados ao galpão CELAD (quando aplicável).
-- Rode após: supabase_galpoes_centro_logistico.sql

ALTER TABLE unidade_patrimonio_equipamentos
  ADD COLUMN IF NOT EXISTS galpao_id uuid REFERENCES galpoes(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_unidade_patrimonio_galpao
  ON unidade_patrimonio_equipamentos(galpao_id);

COMMENT ON COLUMN unidade_patrimonio_equipamentos.galpao_id IS
  'Galpão do CELAD quando a localização na planilha for CELAD; exibe como CELAD - GALPÃO no app.';
