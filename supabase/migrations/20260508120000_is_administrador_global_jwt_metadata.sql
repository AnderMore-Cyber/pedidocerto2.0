-- Amplia novamente is_administrador_global: alguns JWT do Supabase/Flutter só trazem
-- e-mail em user_metadata, ou há quebra de vínculo sutil entre sub e usuarios.id.
-- Usa PL/pgSQL para extrair claims de forma estável.

CREATE OR REPLACE FUNCTION public.is_administrador_global()
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  jwt_email text;
  jwt_sub text;
BEGIN
  jwt_email := trim(COALESCE(
    auth.jwt() ->> 'email',
    auth.jwt() #>> '{user_metadata,email}',
    auth.jwt() #>> '{app_metadata,email}',
    ''
  ));
  jwt_sub := trim(COALESCE(auth.jwt() ->> 'sub', ''));

  RETURN COALESCE(
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE lower(trim(COALESCE(u.perfil_sistema, ''))) = 'administrador'
        AND (
          (v_uid IS NOT NULL AND u.id = v_uid)
          OR (
            jwt_sub <> ''
            AND u.id::text = jwt_sub
          )
          OR (
            jwt_email <> ''
            AND u.email IS NOT NULL
            AND length(trim(u.email)) > 0
            AND lower(trim(u.email)) = lower(jwt_email)
          )
          OR EXISTS (
            SELECT 1
            FROM auth.users au
            WHERE au.id = v_uid
              AND au.email IS NOT NULL
              AND length(trim(au.email)) > 0
              AND u.email IS NOT NULL
              AND length(trim(u.email)) > 0
              AND lower(trim(u.email)) = lower(trim(au.email))
          )
        )
    ),
    false
  );
END;
$$;

COMMENT ON FUNCTION public.is_administrador_global() IS
  'Administrador global: perfil nas usuarios e (id=auth.uid() OU id=texto=sub JWT OU email top-level/metadata OU email auth.users).';

-- Cadastrante extrajudicial: mesmo problema de email só em user_metadata.
DROP POLICY IF EXISTS liminares_delete_extrajudicial_criador ON public.liminares;

CREATE POLICY liminares_delete_extrajudicial_criador ON public.liminares
  FOR DELETE TO authenticated
  USING (
    created_by IS NOT NULL
    AND upper(trim(COALESCE(natureza, ''))) LIKE '%EXTRA%'
    AND (
      created_by = auth.uid()
      OR EXISTS (
        SELECT 1
        FROM public.usuarios u_creator
        WHERE u_creator.id = liminares.created_by
          AND u_creator.email IS NOT NULL
          AND length(trim(u_creator.email)) > 0
          AND length(trim(COALESCE(
            auth.jwt() ->> 'email',
            auth.jwt() #>> '{user_metadata,email}',
            auth.jwt() #>> '{app_metadata,email}',
            ''
          ))) > 0
          AND lower(trim(u_creator.email)) = lower(trim(COALESCE(
            auth.jwt() ->> 'email',
            auth.jwt() #>> '{user_metadata,email}',
            auth.jwt() #>> '{app_metadata,email}',
            ''
          )))
      )
      OR EXISTS (
        SELECT 1
        FROM public.usuarios u_creator
        INNER JOIN auth.users au ON au.id = auth.uid()
        WHERE u_creator.id = liminares.created_by
          AND au.email IS NOT NULL
          AND length(trim(au.email)) > 0
          AND u_creator.email IS NOT NULL
          AND length(trim(u_creator.email)) > 0
          AND lower(trim(u_creator.email)) = lower(trim(au.email))
      )
    )
  );

COMMENT ON POLICY liminares_delete_extrajudicial_criador ON public.liminares IS
  'Extrajudicial: criador (created_by) por auth.uid() ou e-mail em JWT/email user_metadata ou e-mail auth.users.';
