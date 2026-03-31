-- Snapshot do relatório «Custos hospitalares (Excel)» por usuário.
-- Execute no SQL Editor do Supabase após a tabela public.usuarios existir.

CREATE TABLE IF NOT EXISTS public.relatorio_custos_excel_snapshot (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  usuario_id UUID NOT NULL REFERENCES public.usuarios(id) ON DELETE CASCADE,
  titulo TEXT NOT NULL DEFAULT '',
  nome_arquivo TEXT,
  aba_selecionada TEXT,
  linha_resumo_index INTEGER,
  arquivo_base64 TEXT NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_rel_custos_excel_usuario UNIQUE (usuario_id)
);

CREATE INDEX IF NOT EXISTS idx_rel_custos_excel_usuario
  ON public.relatorio_custos_excel_snapshot(usuario_id);

COMMENT ON TABLE public.relatorio_custos_excel_snapshot IS
  'Última planilha de custos hospitalares (Excel) salva por usuário; arquivo em Base64.';

ALTER TABLE public.relatorio_custos_excel_snapshot ENABLE ROW LEVEL SECURITY;

-- Ajuste se no seu projeto o id de usuarios = auth.uid(); caso contrário, refine a política.
CREATE POLICY "rel_custos_excel_select_own"
  ON public.relatorio_custos_excel_snapshot FOR SELECT
  USING (usuario_id = auth.uid());

CREATE POLICY "rel_custos_excel_insert_own"
  ON public.relatorio_custos_excel_snapshot FOR INSERT
  WITH CHECK (usuario_id = auth.uid());

CREATE POLICY "rel_custos_excel_update_own"
  ON public.relatorio_custos_excel_snapshot FOR UPDATE
  USING (usuario_id = auth.uid())
  WITH CHECK (usuario_id = auth.uid());

CREATE POLICY "rel_custos_excel_delete_own"
  ON public.relatorio_custos_excel_snapshot FOR DELETE
  USING (usuario_id = auth.uid());
