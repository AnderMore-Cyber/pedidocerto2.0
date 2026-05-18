-- PostgreSQL 42702: «column reference "matricula" is ambiguous»
-- Em is_administrador_global (20260508210000), a variável PL/pgSQL «matricula»
-- tinha o mesmo nome que a coluna public.usuarios.matricula dentro do EXISTS —
-- o planner não sabe se «matricula IS NOT NULL» é variável ou coluna.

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
  'Administrador global em usuarios: uuid/sub JWT, matrícula nos metadados JWT (variável sem ambiguidade), ou e-mail (claims + identities).';
