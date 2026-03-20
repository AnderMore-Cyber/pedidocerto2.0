-- Número de patrimônio (plano de contagem / tombamento), além de número de série já existente.
-- Rode no SQL Editor do Supabase após a tabela unidade_patrimonio_equipamentos existir.

ALTER TABLE unidade_patrimonio_equipamentos
  ADD COLUMN IF NOT EXISTS numero_patrimonio text;

COMMENT ON COLUMN unidade_patrimonio_equipamentos.numero_patrimonio IS
  'Número de patrimônio (tombamento); importação ou cadastro manual.';
