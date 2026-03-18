-- Equipamentos adicionados apenas a uma instância de sala (ex.: Isolamento UTI 01).
-- Não altera o banco de padronização (sala_equipamento_padrao).
-- Execute no Supabase: SQL Editor > New query > Cole e Run.

CREATE TABLE IF NOT EXISTS public.unidade_bloco_sala_equipamento (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  unidade_bloco_sala_id UUID NOT NULL REFERENCES public.unidade_bloco_salas(id) ON DELETE CASCADE,
  cod_item_renem TEXT NOT NULL,
  tipo_quantidade TEXT NOT NULL DEFAULT 'fixo' CHECK (tipo_quantidade IN ('fixo', 'por_leito')),
  quantidade DOUBLE PRECISION NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_unidade_bloco_sala_equipamento_sala_id
  ON public.unidade_bloco_sala_equipamento(unidade_bloco_sala_id);

COMMENT ON TABLE public.unidade_bloco_sala_equipamento IS 'Equipamentos adicionados apenas a esta instância de sala (não altera padronização global)';
