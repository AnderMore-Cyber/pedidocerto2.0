-- Corrige DELETE em liminares: consultas a auth.users em RLS/policy retornavam
-- permission denied for table users (PostgreSQL 42501) sob role authenticated API.
--
-- Idempotente: alinha usuários já migrados pela versão antiga de 20260508120000
-- (antes de remover auth.users) e garante mesmo estado quando aplicado após patch.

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
        )
    ),
    false
  );
END;
$$;

COMMENT ON FUNCTION public.is_administrador_global() IS
  'Administrador global: perfil nas usuarios e (auth.uid()/sub JWT/email em JWT). Sem auth.users (RLS 42501).';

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
    )
  );

COMMENT ON POLICY liminares_delete_extrajudicial_criador ON public.liminares IS
  'Extrajudicial: criador por auth.uid() ou e-mail em JWT (raiz/user_metadata/app_metadata). Sem auth.users.';
