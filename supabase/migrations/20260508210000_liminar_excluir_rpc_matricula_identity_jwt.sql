-- 1) E-mails também em JWT.identities[].identity_data (comum em Supabase federado).
-- 2) Matrícula em user_metadata/app_metadata casa com public.usuarios.matricula
--    (somente já filtrados por perfil administrador ou linha criador extrajudicial).
-- 3) RPC liminar_excluir_se_permitido: SECURITY DEFINER remove a linha após checagens
--    (Evita cenários onde DELETE via PostgREST + RLS retorna 0 linhas mesmo com política válida.)

CREATE OR REPLACE FUNCTION public.jwt_sessao_matricula_normalizada()
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  j jsonb;
  m text;
BEGIN
  j := coalesce(auth.jwt()::jsonb, '{}'::jsonb);
  IF j = '{}'::jsonb THEN
    RETURN NULL;
  END IF;
  m :=
    COALESCE(NULLIF(trim(j #>> '{user_metadata,matricula}'), ''),
    NULLIF(trim(j #>> '{app_metadata,matricula}'), ''));
  IF m IS NULL OR length(m) = 0 THEN
    RETURN NULL;
  END IF;
  RETURN trim(m);
END;
$$;

COMMENT ON FUNCTION public.jwt_sessao_matricula_normalizada() IS
  'Matrícula normalizada dos metadados do JWT da sessão.';

REVOKE ALL ON FUNCTION public.jwt_sessao_matricula_normalizada() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.jwt_sessao_matricula_normalizada() TO authenticated;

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
  ident jsonb;
  i int;
  out text[] := '{}';
  v text;
BEGIN
  j := coalesce(auth.jwt()::jsonb, '{}'::jsonb);
  IF j = '{}'::jsonb THEN
    RETURN out;
  END IF;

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

  FOR ident IN
    SELECT elem
    FROM jsonb_array_elements(coalesce(j -> 'identities', '[]'::jsonb)) AS jae(elem)
  LOOP
    v := ident #>> '{identity_data,email}';
    IF v IS NOT NULL AND length(trim(v)) > 2 AND position('@' IN trim(v)) > 0 THEN
      out := array_append(out, lower(trim(v)));
    END IF;
    v := ident #>> '{identity_data,email_address}';
    IF v IS NOT NULL AND length(trim(v)) > 2 AND position('@' IN trim(v)) > 0 THEN
      out := array_append(out, lower(trim(v)));
    END IF;
  END LOOP;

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
  v_matricula_jwt text := public.jwt_sessao_matricula_normalizada();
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
            v_matricula_jwt IS NOT NULL
            AND u.matricula IS NOT NULL
            AND trim(u.matricula) = trim(v_matricula_jwt)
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
  'Administrador global em usuarios: uuid/sub JWT, matrícula nos metadados JWT, ou e-mail (claims + identities).';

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
      OR EXISTS (
        SELECT 1
        FROM public.usuarios u_creator
        WHERE u_creator.id = liminares.created_by
          AND public.jwt_sessao_matricula_normalizada() IS NOT NULL
          AND u_creator.matricula IS NOT NULL
          AND trim(u_creator.matricula) = trim(public.jwt_sessao_matricula_normalizada())
      )
    )
  );

COMMENT ON POLICY liminares_delete_extrajudicial_criador ON public.liminares IS
  'Extrajudicial: criador por auth.uid(), e-mail nos claims JWT ou matrícula no JWT igual à do criador.';

CREATE OR REPLACE FUNCTION public.liminar_excluir_se_permitido(p_id uuid)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  n int;
BEGIN
  IF p_id IS NULL THEN
    RETURN false;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.liminares WHERE id = p_id) THEN
    RETURN false;
  END IF;

  IF public.is_administrador_global() THEN
    DELETE FROM public.liminares WHERE id = p_id;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN n > 0;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.liminares l
    WHERE l.id = p_id
      AND l.created_by IS NOT NULL
      AND upper(trim(COALESCE(l.natureza, ''))) LIKE '%EXTRA%'
      AND (
        l.created_by = auth.uid()
        OR EXISTS (
          SELECT 1
          FROM public.usuarios u_creator
          WHERE u_creator.id = l.created_by
            AND u_creator.email IS NOT NULL
            AND length(trim(u_creator.email)) > 0
            AND array_length(public.jwt_sessao_emails_claims_normalizados(), 1) IS NOT NULL
            AND lower(trim(u_creator.email)) = ANY (public.jwt_sessao_emails_claims_normalizados())
        )
        OR EXISTS (
          SELECT 1
          FROM public.usuarios u_creator
          WHERE u_creator.id = l.created_by
            AND public.jwt_sessao_matricula_normalizada() IS NOT NULL
            AND u_creator.matricula IS NOT NULL
            AND trim(u_creator.matricula) = trim(public.jwt_sessao_matricula_normalizada())
        )
      )
  ) THEN
    DELETE FROM public.liminares WHERE id = p_id;
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN n > 0;
  END IF;

  RETURN false;
END;
$$;

COMMENT ON FUNCTION public.liminar_excluir_se_permitido(uuid) IS
  'Remove liminar se administrador global (is_administrador_global) ou cadastrante extrajudicial.';

REVOKE ALL ON FUNCTION public.liminar_excluir_se_permitido(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.liminar_excluir_se_permitido(uuid) TO authenticated;
