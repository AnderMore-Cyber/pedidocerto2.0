-- Fluxos isometricos multiplos, rascunho/salvo, equipe e RLS.
-- Requer public.usuarios (perfil_sistema) para checagem de administrador global.

CREATE OR REPLACE FUNCTION public.is_administrador_global()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(
    (SELECT u.perfil_sistema = 'administrador' FROM public.usuarios u WHERE u.id = auth.uid()),
    false
  );
$$;

REVOKE ALL ON FUNCTION public.is_administrador_global() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_administrador_global() TO authenticated;

-- Acesso leitura (evita RLS em ciclo: fluxo <-> membro)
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

-- Editar diagrama: criador, membro com pode_editar, ou admin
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

CREATE TABLE IF NOT EXISTS public.fluxo_isometrico (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nome text NOT NULL,
  criado_em timestamptz NOT NULL DEFAULT now(),
  atualizado_em timestamptz NOT NULL DEFAULT now(),
  criador_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  diagrama_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  eh_rascunho boolean NOT NULL DEFAULT true,
  CONSTRAINT fluxo_iso_nome_ok CHECK (char_length(trim(nome)) > 0)
);

CREATE TABLE IF NOT EXISTS public.fluxo_isometrico_membro (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  fluxo_id uuid NOT NULL REFERENCES public.fluxo_isometrico (id) ON DELETE CASCADE,
  usuario_id uuid NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  pode_editar boolean NOT NULL DEFAULT true,
  convidado_por uuid REFERENCES auth.users (id) ON DELETE SET NULL,
  convidado_em timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fluxo_membro_unico UNIQUE (fluxo_id, usuario_id)
);

CREATE INDEX IF NOT EXISTS idx_fluxo_iso_criador ON public.fluxo_isometrico (criador_id);
CREATE INDEX IF NOT EXISTS idx_fluxo_iso_rascunho ON public.fluxo_isometrico (criador_id, eh_rascunho);
CREATE INDEX IF NOT EXISTS idx_fluxo_membro_user ON public.fluxo_isometrico_membro (usuario_id);

COMMENT ON TABLE public.fluxo_isometrico IS
  'Diagrama isometrico (JSON): varios por usuario, rascunho ou salvo; criador e equipe.';

-- Migra dado legado 1:1 somente se a tabela antiga existir (ex.: 20260426120000 nao aplicada)
DO $legacy$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_name = 'usuario_fluxo_diagrama'
  ) THEN
    INSERT INTO public.fluxo_isometrico (nome, criado_em, atualizado_em, criador_id, diagrama_json, eh_rascunho)
    SELECT
      'Fluxo anterior',
      ufd.atualizado_em,
      ufd.atualizado_em,
      ufd.usuario_id,
      ufd.diagrama_json,
      false
    FROM public.usuario_fluxo_diagrama ufd
    WHERE NOT EXISTS (
      SELECT 1 FROM public.fluxo_isometrico f
      WHERE f.criador_id = ufd.usuario_id AND f.nome = 'Fluxo anterior'
    );
  END IF;
END
$legacy$;

ALTER TABLE public.fluxo_isometrico ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fluxo_isometrico_membro ENABLE ROW LEVEL SECURITY;

-- fluxo_isometrico: leitura (helpers SECURITY DEFINER evitam recursao com membro)
DROP POLICY IF EXISTS "fluxo_iso_select" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_select"
  ON public.fluxo_isometrico
  FOR SELECT
  TO authenticated
  USING ( public.fluxo_user_pode_acessar(id) );

DROP POLICY IF EXISTS "fluxo_iso_insert" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_insert"
  ON public.fluxo_isometrico
  FOR INSERT
  TO authenticated
  WITH CHECK (criador_id = auth.uid());

DROP POLICY IF EXISTS "fluxo_iso_update" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_update"
  ON public.fluxo_isometrico
  FOR UPDATE
  TO authenticated
  USING ( public.fluxo_user_pode_editar(id) )
  WITH CHECK ( public.fluxo_user_pode_editar(id) );

DROP POLICY IF EXISTS "fluxo_iso_delete" ON public.fluxo_isometrico;
CREATE POLICY "fluxo_iso_delete"
  ON public.fluxo_isometrico
  FOR DELETE
  TO authenticated
  USING (
    public.is_administrador_global()
    OR criador_id = auth.uid()
  );

-- Membros: mesma regra de acesso ao fluxo (funcao, sem reconsultar RLS)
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

GRANT SELECT, INSERT, UPDATE, DELETE ON public.fluxo_isometrico TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.fluxo_isometrico_membro TO authenticated;
