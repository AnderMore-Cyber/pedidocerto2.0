-- Pastas/setores do criador do fluxo: membros com acesso ao fluxo podem ler e editar
-- como o dono (nomes no canvas, CRUD de pastas nos setores daquele criador).

DROP POLICY IF EXISTS "fluxo_setor_select" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_select"
  ON public.fluxo_setor FOR SELECT TO authenticated
  USING (
    public.is_administrador_global()
    OR criador_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_isometrico f
      WHERE f.criador_id = fluxo_setor.criador_id
        AND public.fluxo_user_pode_acessar(f.id)
    )
  );

DROP POLICY IF EXISTS "fluxo_setor_insert" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_insert"
  ON public.fluxo_setor FOR INSERT TO authenticated
  WITH CHECK (criador_id = auth.uid());

DROP POLICY IF EXISTS "fluxo_setor_update" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_update"
  ON public.fluxo_setor FOR UPDATE TO authenticated
  USING (
    public.is_administrador_global()
    OR criador_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_isometrico f
      WHERE f.criador_id = fluxo_setor.criador_id
        AND public.fluxo_user_pode_editar(f.id)
    )
  )
  WITH CHECK (
    public.is_administrador_global()
    OR criador_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_isometrico f
      WHERE f.criador_id = fluxo_setor.criador_id
        AND public.fluxo_user_pode_editar(f.id)
    )
  );

DROP POLICY IF EXISTS "fluxo_setor_delete" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_delete"
  ON public.fluxo_setor FOR DELETE TO authenticated
  USING (
    public.is_administrador_global()
    OR criador_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_isometrico f
      WHERE f.criador_id = fluxo_setor.criador_id
        AND public.fluxo_user_pode_editar(f.id)
    )
  );

DROP POLICY IF EXISTS "fluxo_pasta_select" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_select"
  ON public.fluxo_pasta FOR SELECT TO authenticated
  USING (
    public.is_administrador_global()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_setor s
      WHERE s.id = fluxo_pasta.setor_id
        AND (
          s.criador_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.fluxo_isometrico f
            WHERE f.criador_id = s.criador_id
              AND public.fluxo_user_pode_acessar(f.id)
          )
        )
    )
  );

DROP POLICY IF EXISTS "fluxo_pasta_insert" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_insert"
  ON public.fluxo_pasta FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.fluxo_setor s
      WHERE s.id = setor_id
        AND (
          s.criador_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.fluxo_isometrico f
            WHERE f.criador_id = s.criador_id
              AND public.fluxo_user_pode_editar(f.id)
          )
        )
    )
  );

DROP POLICY IF EXISTS "fluxo_pasta_update" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_update"
  ON public.fluxo_pasta FOR UPDATE TO authenticated
  USING (
    public.is_administrador_global()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_setor s
      WHERE s.id = fluxo_pasta.setor_id
        AND (
          s.criador_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.fluxo_isometrico f
            WHERE f.criador_id = s.criador_id
              AND public.fluxo_user_pode_editar(f.id)
          )
        )
    )
  )
  WITH CHECK (
    public.is_administrador_global()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_setor s
      WHERE s.id = fluxo_pasta.setor_id
        AND (
          s.criador_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.fluxo_isometrico f
            WHERE f.criador_id = s.criador_id
              AND public.fluxo_user_pode_editar(f.id)
          )
        )
    )
  );

DROP POLICY IF EXISTS "fluxo_pasta_delete" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_delete"
  ON public.fluxo_pasta FOR DELETE TO authenticated
  USING (
    public.is_administrador_global()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_setor s
      WHERE s.id = fluxo_pasta.setor_id
        AND (
          s.criador_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.fluxo_isometrico f
            WHERE f.criador_id = s.criador_id
              AND public.fluxo_user_pode_editar(f.id)
          )
        )
    )
  );
