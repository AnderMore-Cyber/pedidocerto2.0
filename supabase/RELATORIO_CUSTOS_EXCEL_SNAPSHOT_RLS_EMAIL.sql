-- Corrige RLS do snapshot «Custos hospitalares (Excel)» quando public.usuarios.id
-- NÃO é igual a auth.uid() (ex.: id gerado com gen_random_uuid() no cadastro).
-- Políticas passam a permitir acesso pela correspondência e-mail (JWT) ↔ usuarios.email.
--
-- Execute no SQL Editor do Supabase após a tabela relatorio_custos_excel_snapshot existir.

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
