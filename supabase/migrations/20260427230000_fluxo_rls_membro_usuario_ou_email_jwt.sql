-- Membros podem ter `usuario_id` = public.usuarios.id (diferente de auth.uid()).
-- Libera acesso quando o JWT traz o mesmo e-mail que o cadastro ligado à linha de membro.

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
    OR EXISTS (
      SELECT 1 FROM public.fluxo_isometrico_membro m
      WHERE m.fluxo_id = p_fluxo_id
        AND (
          m.usuario_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.usuarios u
            WHERE u.id = m.usuario_id
              AND u.email IS NOT NULL
              AND length(trim(u.email)) > 0
              AND length(trim(COALESCE(auth.jwt() ->> 'email', ''))) > 0
              AND lower(trim(u.email)) = lower(trim(auth.jwt() ->> 'email'))
          )
        )
    );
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
        AND m.pode_editar = true
        AND (
          m.usuario_id = auth.uid()
          OR EXISTS (
            SELECT 1 FROM public.usuarios u
            WHERE u.id = m.usuario_id
              AND u.email IS NOT NULL
              AND length(trim(u.email)) > 0
              AND length(trim(COALESCE(auth.jwt() ->> 'email', ''))) > 0
              AND lower(trim(u.email)) = lower(trim(auth.jwt() ->> 'email'))
          )
        )
    );
$$;
