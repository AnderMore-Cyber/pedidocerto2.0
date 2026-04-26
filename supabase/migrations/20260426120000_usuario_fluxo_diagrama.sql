-- Diagrama isométrico do módulo de fluxos (siglas, arestas Sim/Não) por usuário.
CREATE TABLE IF NOT EXISTS public.usuario_fluxo_diagrama (
  usuario_id uuid NOT NULL PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
  diagrama_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  atualizado_em timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.usuario_fluxo_diagrama IS
  'Módulo Macro Sigma-H: fluxo isométrico (nós, ligações) salvo no JSON pelo app.';

CREATE INDEX IF NOT EXISTS idx_usuario_fluxo_atualizado
  ON public.usuario_fluxo_diagrama (atualizado_em DESC);

ALTER TABLE public.usuario_fluxo_diagrama ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "fluxo_select_own" ON public.usuario_fluxo_diagrama;
CREATE POLICY "fluxo_select_own"
  ON public.usuario_fluxo_diagrama
  FOR SELECT
  TO authenticated
  USING (auth.uid() = usuario_id);

DROP POLICY IF EXISTS "fluxo_insert_own" ON public.usuario_fluxo_diagrama;
CREATE POLICY "fluxo_insert_own"
  ON public.usuario_fluxo_diagrama
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = usuario_id);

DROP POLICY IF EXISTS "fluxo_update_own" ON public.usuario_fluxo_diagrama;
CREATE POLICY "fluxo_update_own"
  ON public.usuario_fluxo_diagrama
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = usuario_id)
  WITH CHECK (auth.uid() = usuario_id);

DROP POLICY IF EXISTS "fluxo_delete_own" ON public.usuario_fluxo_diagrama;
CREATE POLICY "fluxo_delete_own"
  ON public.usuario_fluxo_diagrama
  FOR DELETE
  TO authenticated
  USING (auth.uid() = usuario_id);
