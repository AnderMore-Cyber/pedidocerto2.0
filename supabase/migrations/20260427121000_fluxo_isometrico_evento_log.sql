-- Registo de ações (edição, gravação) por fluxo isométrico (auditoria básica).
CREATE TABLE IF NOT EXISTS public.fluxo_isometrico_evento (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  fluxo_id uuid NOT NULL REFERENCES public.fluxo_isometrico (id) ON DELETE CASCADE,
  usuario_id uuid NOT NULL,
  tipo text NOT NULL,
  detalhe jsonb,
  criado_em timestamptz NOT NULL DEFAULT (timezone('utc', now()))
);

CREATE INDEX IF NOT EXISTS idx_fluxo_iso_evt_fluxo ON public.fluxo_isometrico_evento (fluxo_id, criado_em DESC);
CREATE INDEX IF NOT EXISTS idx_fluxo_iso_evt_user ON public.fluxo_isometrico_evento (usuario_id, criado_em DESC);

ALTER TABLE public.fluxo_isometrico_evento ENABLE ROW LEVEL SECURITY;

-- SELECT: quem lê o fluxo (dono, membro ou RLS geral; aqui: mesmo acesso a fluxo_isometrico)
CREATE POLICY "fluxo_iso_evt_select"
  ON public.fluxo_isometrico_evento
  FOR SELECT
  TO authenticated
  USING (public.fluxo_user_pode_acessar(fluxo_id));

-- INSERT: quem pode editar o diagrama
CREATE POLICY "fluxo_iso_evt_insert"
  ON public.fluxo_isometrico_evento
  FOR INSERT
  TO authenticated
  WITH CHECK (
    usuario_id = auth.uid()
    AND public.fluxo_user_pode_editar(fluxo_id)
  );

-- Sem UPDATE/DELETE (log append-only)
GRANT SELECT, INSERT ON public.fluxo_isometrico_evento TO authenticated;

COMMENT ON TABLE public.fluxo_isometrico_evento IS
  'Eventos (diagrama_salvo, etc.) no fluxo isométrico; anexa usuario_id.';
