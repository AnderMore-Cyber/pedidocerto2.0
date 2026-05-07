-- liminar_excluir_se_permitido: garante SELECT/DELETE em liminares sem depender da RLS no
-- contexto intermediário em algumas configurações (evita EXISTS falso ≠ excluído).
-- A segurança continua: só executa DELETE após is_administrador_global() ou regra extrajudicial.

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

  PERFORM set_config('row_security', 'off', true);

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
  'Remove liminar após checagens; desliga RLS localmente para leitura/delete confiáveis.';
