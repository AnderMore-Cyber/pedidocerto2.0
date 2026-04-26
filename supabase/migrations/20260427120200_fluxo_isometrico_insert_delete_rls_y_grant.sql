-- Quem ja aplicou so a 20260427120100 antiga: faltavam politicas INSERT/DELETE em fluxo_isometrico.
-- (RLS ativo + sem policy de INSERT => Postgrest 42501 ao criar fluxo)

DROP POLICY IF EXISTS "fluxo_iso_insert" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_insert"
  ON public.fluxo_isometrico
  FOR INSERT
  TO authenticated
  WITH CHECK (criador_id = auth.uid());

DROP POLICY IF EXISTS "fluxo_iso_delete" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_delete"
  ON public.fluxo_isometrico
  FOR DELETE
  TO authenticated
  USING (
    public.is_administrador_global()
    OR criador_id = auth.uid()
  );

GRANT SELECT, INSERT, UPDATE, DELETE ON public.fluxo_isometrico TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.fluxo_isometrico_membro TO authenticated;
