-- SisLiminar: mantém leitura/escrita para authenticated; DELETE apenas perfil_sistema = administrador.
-- Substitui política única FOR ALL por políticas por comando (DELETE restrito).
-- DROP IF EXISTS: permite rodar o script de novo no SQL Editor (evita ERROR 42710 policy already exists).

DROP POLICY IF EXISTS liminares_select_authenticated ON public.liminares;
DROP POLICY IF EXISTS liminares_insert_authenticated ON public.liminares;
DROP POLICY IF EXISTS liminares_update_authenticated ON public.liminares;
DROP POLICY IF EXISTS liminares_delete_administrador_sistema ON public.liminares;
DROP POLICY IF EXISTS liminares_all_authenticated ON public.liminares;

CREATE POLICY liminares_select_authenticated ON public.liminares
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY liminares_insert_authenticated ON public.liminares
  FOR INSERT TO authenticated
  WITH CHECK (true);

CREATE POLICY liminares_update_authenticated ON public.liminares
  FOR UPDATE TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY liminares_delete_administrador_sistema ON public.liminares
  FOR DELETE TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = auth.uid()
        AND u.perfil_sistema = 'administrador'
    )
  );

COMMENT ON POLICY liminares_delete_administrador_sistema ON public.liminares IS
  'Exclusão de liminar apenas para usuário autenticado com perfil_sistema = administrador em public.usuarios (auth.uid() = id).';
