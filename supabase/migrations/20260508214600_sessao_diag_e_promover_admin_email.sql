-- Diagnóstico da sessão para is_administrador_global (JWT vs public.usuarios).
-- Promoção por e-mail só se a sessão for reconhecida como «admin pelo portal»
-- (global RLS OU linha usuarios com perfil administrador correlacionável por JWT).
--
-- Incluído aqui também jwt_sessao_matricula_normalizada (idempotente) para quando
-- 20260508210000 ainda não foi aplicada ao projeto — sessao_diag a usa na raiz da função.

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

CREATE OR REPLACE FUNCTION public.sessao_eh_admin_hub_portal()
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  emails text[];
BEGIN
  IF COALESCE(public.is_administrador_global(), false) THEN
    RETURN true;
  END IF;
  emails := public.jwt_sessao_emails_claims_normalizados();
  RETURN EXISTS (
    SELECT 1
    FROM public.usuarios u
    WHERE lower(trim(COALESCE(u.perfil_sistema, ''))) = 'administrador'
      AND (
        (
          u.email IS NOT NULL
          AND trim(u.email) <> ''
          AND array_length(emails, 1) IS NOT NULL
          AND lower(trim(u.email)) = ANY (emails)
        )
        OR (
          public.jwt_sessao_matricula_normalizada() IS NOT NULL
          AND u.matricula IS NOT NULL
          AND trim(u.matricula) = trim(public.jwt_sessao_matricula_normalizada())
        )
      )
  );
END;
$$;

COMMENT ON FUNCTION public.sessao_eh_admin_hub_portal() IS
  'True se RLS já reconhece admin global OU se existe linha administrador correlacionável por e-mail JWT/matrícula (hub portal).';

REVOKE ALL ON FUNCTION public.sessao_eh_admin_hub_portal() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sessao_eh_admin_hub_portal() TO authenticated;

CREATE OR REPLACE FUNCTION public.sessao_diag_administrador_global()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  emails text[];
  mat text := public.jwt_sessao_matricula_normalizada();
  jsub text := trim(COALESCE(auth.jwt() ->> 'sub', ''));
  row_uid jsonb;
  match_admin jsonb;
BEGIN
  emails := coalesce(public.jwt_sessao_emails_claims_normalizados(), '{}');

  SELECT to_jsonb(s)
    INTO row_uid
  FROM (
    SELECT u.id AS usuario_id,
      u.perfil_sistema AS perfil_sistema,
      u.email AS email,
      u.matricula AS matricula,
      COALESCE(trim(u.nome), '') <> '' AS tem_nome
    FROM public.usuarios u
    WHERE v_uid IS NOT NULL AND u.id = v_uid
    LIMIT 1
  ) s;

  IF row_uid IS NULL THEN
    row_uid := 'null'::jsonb;
  END IF;

  SELECT to_jsonb(x)
    INTO match_admin
  FROM (
    SELECT u.id AS usuario_id,
      u.perfil_sistema AS perfil_sistema,
      u.email AS email,
      u.matricula AS matricula
    FROM public.usuarios u
    WHERE lower(trim(COALESCE(u.perfil_sistema, ''))) = 'administrador'
      AND u.email IS NOT NULL
      AND trim(u.email) <> ''
      AND array_length(emails, 1) IS NOT NULL
      AND lower(trim(u.email)) = ANY (emails)
    LIMIT 1
  ) x;

  IF match_admin IS NULL THEN
    match_admin := 'null'::jsonb;
  END IF;

  RETURN jsonb_build_object(
    'explicacao_curta',
    'O DELETE e outras políticas no PostgREST usam o JWT enviado na API.'
      ' «is_administrador_global» precisa vincular a sessão a uma linha em public.usuarios'
      ' com perfil_sistema administrador via auth.uid()/sub JWT, e-mails extraídos do token ou matrícula nos metadados.',
    'is_administrador_global', COALESCE(public.is_administrador_global(), false),
    'sessao_eh_admin_hub_portal', COALESCE(public.sessao_eh_admin_hub_portal(), false),
    'auth_uid', v_uid::text,
    'jwt_sub', CASE WHEN length(jsub) > 0 THEN jsub ELSE null END,
    'jwt_emails_normalizados', to_jsonb(coalesce(emails, '{}'::text[])),
    'jwt_matricula', mat,
    'tem_linha_usuarios_para_auth_uid',
    CASE WHEN jsonb_typeof(row_uid) = 'object' AND row_uid ? 'usuario_id' THEN true ELSE false END,
    'dados_linha_usuario_auth_uid', row_uid,
    'usuario_admin_com_email_claims_match', match_admin
  );
END;
$$;

COMMENT ON FUNCTION public.sessao_diag_administrador_global() IS
  'JSON com diagnóstico da sessão atual para RLS/admin global (somente próprios claims/limites).';

REVOKE ALL ON FUNCTION public.sessao_diag_administrador_global() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.sessao_diag_administrador_global() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_promover_admin_global_email(p_email text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  norm text := lower(trim(coalesce(p_email, '')));
  cnt int := 0;
BEGIN
  IF norm IS NULL OR length(norm) < 3 OR POSITION('@' IN norm) < 2 THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'E-mail inválido.');
  END IF;

  IF NOT COALESCE(public.sessao_eh_admin_hub_portal(), false) THEN
    RETURN jsonb_build_object(
      'ok', false,
      'erro',
      'Sem permissão nesta sessão. Exija vínculo Auth ↔ usuários (id ou claims JWT) conforme diagnóstico.'
    );
  END IF;

  UPDATE public.usuarios u
    SET perfil_sistema = 'administrador'
  WHERE lower(trim(COALESCE(u.email, ''))) = norm;

  GET DIAGNOSTICS cnt = ROW_COUNT;

  RETURN jsonb_build_object(
    'ok', cnt > 0,
    'linhas_atualizadas', cnt,
    'email', norm
  );
END;
$$;

COMMENT ON FUNCTION public.admin_promover_admin_global_email(text) IS
  'Define perfil_sistema administrador para usuarios.email = p_email (chamador deve ser sessao_eh_admin_hub_portal).';

REVOKE ALL ON FUNCTION public.admin_promover_admin_global_email(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_promover_admin_global_email(text) TO authenticated;
