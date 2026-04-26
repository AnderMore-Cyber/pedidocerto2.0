-- Corrige "infinite recursion" nas policies (fluxo <-> membro).
-- Aplicar se a 20260427120000 ja tiver rodado com politicas antigas.

CREATE OR REPLACE FUNCTION public.fluxo_user_pode_acessar(p_fluxo_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    (SELECT public.is_administrador_global())
    OR EXISTS (SELECT 1 FROM public.fluxo_isometrico f WHERE f.id = p_fluxo_id AND f.criador_id = auth.uid())
    OR EXISTS (SELECT 1 FROM public.fluxo_isometrico_membro m WHERE m.fluxo_id = p_fluxo_id AND m.usuario_id = auth.uid());
$$;

CREATE OR REPLACE FUNCTION public.fluxo_user_pode_editar(p_fluxo_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    (SELECT public.is_administrador_global())
    OR EXISTS (SELECT 1 FROM public.fluxo_isometrico f WHERE f.id = p_fluxo_id AND f.criador_id = auth.uid())
    OR EXISTS (
      SELECT 1 FROM public.fluxo_isometrico_membro m
      WHERE m.fluxo_id = p_fluxo_id
        AND m.usuario_id = auth.uid()
        AND m.pode_editar = true
    );
$$;

CREATE OR REPLACE FUNCTION public.fluxo_user_e_criador(p_fluxo_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (SELECT 1 FROM public.fluxo_isometrico f WHERE f.id = p_fluxo_id AND f.criador_id = auth.uid());
$$;

REVOKE ALL ON FUNCTION public.fluxo_user_pode_acessar(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.fluxo_user_pode_editar(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.fluxo_user_e_criador(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fluxo_user_pode_acessar(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fluxo_user_pode_editar(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fluxo_user_e_criador(uuid) TO authenticated;

DROP POLICY IF EXISTS "fluxo_iso_select" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_select"
  ON public.fluxo_isometrico
  FOR SELECT
  TO authenticated
  USING ( public.fluxo_user_pode_acessar(id) );

DROP POLICY IF EXISTS "fluxo_iso_update" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_update"
  ON public.fluxo_isometrico
  FOR UPDATE
  TO authenticated
  USING ( public.fluxo_user_pode_editar(id) )
  WITH CHECK ( public.fluxo_user_pode_editar(id) );

-- INSERT/DELETE: incluidos aqui (fix parcial antigo nao recriava; sem INSERT policy = 42501 ao criar fluxo)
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

DROP POLICY IF EXISTS "fluxo_membro_select" ON public.fluxo_isometrico_membro;
CREATE POLICY "fluxo_membro_select"
  ON public.fluxo_isometrico_membro
  FOR SELECT
  TO authenticated
  USING ( public.fluxo_user_pode_acessar(fluxo_id) );

DROP POLICY IF EXISTS "fluxo_membro_insert" ON public.fluxo_isometrico_membro;
CREATE POLICY "fluxo_membro_insert"
  ON public.fluxo_isometrico_membro
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.is_administrador_global() OR public.fluxo_user_e_criador(fluxo_id)
  );

DROP POLICY IF EXISTS "fluxo_membro_update" ON public.fluxo_isometrico_membro;
CREATE POLICY "fluxo_membro_update"
  ON public.fluxo_isometrico_membro
  FOR UPDATE
  TO authenticated
  USING ( public.is_administrador_global() OR public.fluxo_user_e_criador(fluxo_id) )
  WITH CHECK ( public.is_administrador_global() OR public.fluxo_user_e_criador(fluxo_id) );

DROP POLICY IF EXISTS "fluxo_membro_delete" ON public.fluxo_isometrico_membro;
CREATE POLICY "fluxo_membro_delete"
  ON public.fluxo_isometrico_membro
  FOR DELETE
  TO authenticated
  USING ( public.is_administrador_global() OR public.fluxo_user_e_criador(fluxo_id) );
