-- Instalação completa: tabela + RLS por e-mail (JWT ↔ usuarios.email).
-- Execute UMA vez no SQL Editor do Supabase (exige public.usuarios existir).

-- 1) Tabela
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

-- 2) Políticas (substitui versões antigas auth.uid() se existirem)
DROP POLICY IF EXISTS "rel_custos_excel_select_own" ON public.relatorio_custos_excel_snapshot;
DROP POLICY IF EXISTS "rel_custos_excel_insert_own" ON public.relatorio_custos_excel_snapshot;
DROP POLICY IF EXISTS "rel_custos_excel_update_own" ON public.relatorio_custos_excel_snapshot;
DROP POLICY IF EXISTS "rel_custos_excel_delete_own" ON public.relatorio_custos_excel_snapshot;

CREATE POLICY "rel_custos_excel_select_own"
  ON public.relatorio_custos_excel_snapshot FOR SELECT
  USING (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = relatorio_custos_excel_snapshot.usuario_id
        AND lower(trim(u.email)) = lower(trim((auth.jwt() ->> 'email')))
    )
  );

CREATE POLICY "rel_custos_excel_insert_own"
  ON public.relatorio_custos_excel_snapshot FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = relatorio_custos_excel_snapshot.usuario_id
        AND lower(trim(u.email)) = lower(trim((auth.jwt() ->> 'email')))
    )
  );

CREATE POLICY "rel_custos_excel_update_own"
  ON public.relatorio_custos_excel_snapshot FOR UPDATE
  USING (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = relatorio_custos_excel_snapshot.usuario_id
        AND lower(trim(u.email)) = lower(trim((auth.jwt() ->> 'email')))
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = relatorio_custos_excel_snapshot.usuario_id
        AND lower(trim(u.email)) = lower(trim((auth.jwt() ->> 'email')))
    )
  );

CREATE POLICY "rel_custos_excel_delete_own"
  ON public.relatorio_custos_excel_snapshot FOR DELETE
  USING (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = relatorio_custos_excel_snapshot.usuario_id
        AND lower(trim(u.email)) = lower(trim((auth.jwt() ->> 'email')))
    )
  );
