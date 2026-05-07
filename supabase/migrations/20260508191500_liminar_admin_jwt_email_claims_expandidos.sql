-- Expande os caminhos de e-mail/upn lidos no JWT para is_administrador_global().
-- SSO/OIDC costuma usar preferred_username/upn/emails[] em vez de claim "email" plano.
-- SEM consulta a auth.users (42501 em role authenticated).

CREATE OR REPLACE FUNCTION public.jwt_sessao_emails_claims_normalizados()
RETURNS text[]
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  j jsonb;
  arr jsonb;
  el jsonb;
  i int;
  out text[] := '{}';
  v text;
BEGIN
  j := coalesce(auth.jwt()::jsonb, '{}'::jsonb);
  IF j = '{}'::jsonb THEN
    RETURN out;
  END IF;

  -- Claims comuns (string simples), só valores com @ (evita subs opacos).
  FOR v IN
    SELECT x
    FROM unnest(
      ARRAY[
        j ->> 'email',
        j ->> 'preferred_username',
        j ->> 'upn',
        j ->> 'unique_name',
        j #>> '{user_metadata,email}',
        j #>> '{app_metadata,email}',
        j #>> '{user_metadata,preferred_username}',
        j #>> '{app_metadata,provider_email}'
      ]
    ) AS t(x)
  LOOP
    IF v IS NULL OR length(trim(v)) < 3 THEN
      CONTINUE;
    END IF;
    IF position('@' IN trim(v)) = 0 THEN
      CONTINUE;
    END IF;
    out := array_append(out, lower(trim(v)));
  END LOOP;

  -- emails: array de strings (ex.: alguns IdPs)
  arr := j -> 'emails';
  IF arr IS NOT NULL
     AND jsonb_typeof(arr) = 'array'
     AND jsonb_array_length(arr) > 0 THEN
    FOR i IN 0..jsonb_array_length(arr) - 1 LOOP
      el := arr -> i;
      IF el IS NULL OR jsonb_typeof(el) <> 'string' THEN
        CONTINUE;
      END IF;
      v := el #>> '{}';
      IF v IS NOT NULL AND position('@' IN trim(v)) > 0 THEN
        out := array_append(out, lower(trim(v)));
      END IF;
    END LOOP;
  END IF;

  IF out IS NULL OR coalesce(array_length(out, 1), 0) = 0 THEN
    RETURN '{}';
  END IF;
  RETURN array(SELECT DISTINCT e FROM unnest(out) AS t(e));
END;
$$;

COMMENT ON FUNCTION public.jwt_sessao_emails_claims_normalizados() IS
  'E-mails normalizados extraídos do JWT da sessão (claims OIDC/Supabase), sem auth.users.';

REVOKE ALL ON FUNCTION public.jwt_sessao_emails_claims_normalizados() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.jwt_sessao_emails_claims_normalizados() TO authenticated;

CREATE OR REPLACE FUNCTION public.is_administrador_global()
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  jwt_sub text;
  emails text[];
BEGIN
  jwt_sub := trim(COALESCE(auth.jwt() ->> 'sub', ''));
  emails := public.jwt_sessao_emails_claims_normalizados();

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
            u.email IS NOT NULL
            AND length(trim(u.email)) > 0
            AND array_length(emails, 1) IS NOT NULL
            AND lower(trim(u.email)) = ANY (emails)
          )
        )
    ),
    false
  );
END;
$$;

COMMENT ON FUNCTION public.is_administrador_global() IS
  'Administrador global: perfil em usuarios + auth.uid()/sub JWT ou e-mail em qualquer claim OIDC comum.';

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
          AND array_length(public.jwt_sessao_emails_claims_normalizados(), 1) IS NOT NULL
          AND lower(trim(u_creator.email)) = ANY (public.jwt_sessao_emails_claims_normalizados())
      )
    )
  );

COMMENT ON POLICY liminares_delete_extrajudicial_criador ON public.liminares IS
  'Extrajudicial: criador por auth.uid() ou e-mail em claims JWT (jwt_sessao_emails_claims_normalizados).';
