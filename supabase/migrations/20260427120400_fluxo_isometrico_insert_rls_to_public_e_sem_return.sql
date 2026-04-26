-- INSERT ainda 42501 em alguns clientes: PostgREST usa sessao de API; a politica
-- "TO authenticated" as vezes nao bate com o papel efetivo. TO PUBLIC aplica a
-- todos os papeis; o WITH CHECK exige ainda auth.uid() = criador_id.
--
-- Insercao com .select() (RETURNING) tambem aplica a politica de SELECT: o app
-- passa a enviar o id (UUID) no insert e a nao depender de RETURNING.

DROP POLICY IF EXISTS "fluxo_iso_insert" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_insert"
  ON public.fluxo_isometrico
  AS PERMISSIVE
  FOR INSERT
  TO PUBLIC
  WITH CHECK (
    auth.uid() IS NOT NULL
    AND criador_id = auth.uid()
  );

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.fluxo_isometrico TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.fluxo_isometrico_membro TO authenticated;
