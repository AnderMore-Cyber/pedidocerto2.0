-- Setores e pastas reutilizáveis para nós "pasta" nos fluxos isométricos.

CREATE TABLE IF NOT EXISTS public.fluxo_setor (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  criador_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  nome text NOT NULL,
  criado_em timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fluxo_setor_nome_ok CHECK (char_length(trim(nome)) > 0)
);

CREATE TABLE IF NOT EXISTS public.fluxo_pasta (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  setor_id uuid NOT NULL REFERENCES public.fluxo_setor (id) ON DELETE CASCADE,
  nome text NOT NULL,
  criado_em timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fluxo_pasta_nome_ok CHECK (char_length(trim(nome)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_fluxo_setor_criador ON public.fluxo_setor (criador_id);
CREATE INDEX IF NOT EXISTS idx_fluxo_pasta_setor ON public.fluxo_pasta (setor_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_fluxo_pasta_setor_nome_lower
  ON public.fluxo_pasta (setor_id, lower(nome));

ALTER TABLE public.fluxo_setor ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fluxo_pasta ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "fluxo_setor_select" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_select"
  ON public.fluxo_setor FOR SELECT TO authenticated
  USING (
    public.is_administrador_global()
    OR criador_id = auth.uid()
  );

DROP POLICY IF EXISTS "fluxo_setor_insert" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_insert"
  ON public.fluxo_setor FOR INSERT TO authenticated
  WITH CHECK (criador_id = auth.uid());

DROP POLICY IF EXISTS "fluxo_setor_update" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_update"
  ON public.fluxo_setor FOR UPDATE TO authenticated
  USING (public.is_administrador_global() OR criador_id = auth.uid())
  WITH CHECK (public.is_administrador_global() OR criador_id = auth.uid());

DROP POLICY IF EXISTS "fluxo_setor_delete" ON public.fluxo_setor;
CREATE POLICY "fluxo_setor_delete"
  ON public.fluxo_setor FOR DELETE TO authenticated
  USING (public.is_administrador_global() OR criador_id = auth.uid());

DROP POLICY IF EXISTS "fluxo_pasta_select" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_select"
  ON public.fluxo_pasta FOR SELECT TO authenticated
  USING (
    public.is_administrador_global()
    OR EXISTS (
      SELECT 1 FROM public.fluxo_setor s
      WHERE s.id = setor_id AND s.criador_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "fluxo_pasta_insert" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_insert"
  ON public.fluxo_pasta FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.fluxo_setor s
      WHERE s.id = setor_id AND s.criador_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "fluxo_pasta_update" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_update"
  ON public.fluxo_pasta FOR UPDATE TO authenticated
  USING (
    public.is_administrador_global()
    OR EXISTS (SELECT 1 FROM public.fluxo_setor s WHERE s.id = setor_id AND s.criador_id = auth.uid())
  )
  WITH CHECK (
    public.is_administrador_global()
    OR EXISTS (SELECT 1 FROM public.fluxo_setor s WHERE s.id = setor_id AND s.criador_id = auth.uid())
  );

DROP POLICY IF EXISTS "fluxo_pasta_delete" ON public.fluxo_pasta;
CREATE POLICY "fluxo_pasta_delete"
  ON public.fluxo_pasta FOR DELETE TO authenticated
  USING (
    public.is_administrador_global()
    OR EXISTS (SELECT 1 FROM public.fluxo_setor s WHERE s.id = setor_id AND s.criador_id = auth.uid())
  );

GRANT SELECT, INSERT, UPDATE, DELETE ON public.fluxo_setor TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.fluxo_pasta TO authenticated;

COMMENT ON TABLE public.fluxo_setor IS 'Setores cadastrados pelo utilizador (fluxos isométricos).';
COMMENT ON TABLE public.fluxo_pasta IS 'Pastas associadas a um setor, referenciáveis por nós do diagrama.';
