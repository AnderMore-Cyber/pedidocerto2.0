-- Parcelamento da OF (até 5x) + quantidades por parcela por item
-- Execute no Supabase após ATAS_OF_ESTOQUE_QUARENTENA.sql

ALTER TABLE public.ordens_fornecimento
  ADD COLUMN IF NOT EXISTS parcelada BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE public.ordens_fornecimento
  ADD COLUMN IF NOT EXISTS num_parcelas INTEGER NOT NULL DEFAULT 1;

ALTER TABLE public.ordens_fornecimento
  ADD COLUMN IF NOT EXISTS datas_entrega_parcelas JSONB;

ALTER TABLE public.ordens_fornecimento
  DROP CONSTRAINT IF EXISTS ordens_fornecimento_num_parcelas_chk;

ALTER TABLE public.ordens_fornecimento
  ADD CONSTRAINT ordens_fornecimento_num_parcelas_chk
  CHECK (num_parcelas >= 1 AND num_parcelas <= 5);

ALTER TABLE public.ordens_fornecimento_itens
  ADD COLUMN IF NOT EXISTS num_parcelas INTEGER NOT NULL DEFAULT 1;

ALTER TABLE public.ordens_fornecimento_itens
  ADD COLUMN IF NOT EXISTS quantidades_por_parcela JSONB;

ALTER TABLE public.ordens_fornecimento_itens
  DROP CONSTRAINT IF EXISTS ordens_fornecimento_itens_num_parcelas_chk;

ALTER TABLE public.ordens_fornecimento_itens
  ADD CONSTRAINT ordens_fornecimento_itens_num_parcelas_chk
  CHECK (num_parcelas >= 1 AND num_parcelas <= 5);
