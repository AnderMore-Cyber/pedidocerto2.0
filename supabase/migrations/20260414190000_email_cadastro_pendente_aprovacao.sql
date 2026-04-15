-- Permite ao app (anon) saber se um e-mail tem cadastro pendente de aprovação,
-- para exibir aviso amigável no login quando GoTrue retorna «Invalid login credentials».
CREATE OR REPLACE FUNCTION public.email_cadastro_pendente_aprovacao(p_email text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.usuarios u
    WHERE lower(trim(u.email)) = lower(trim(p_email))
      AND u.perfil_sistema = 'pendente_aprovacao'
  );
$$;

REVOKE ALL ON FUNCTION public.email_cadastro_pendente_aprovacao(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.email_cadastro_pendente_aprovacao(text) TO anon;
GRANT EXECUTE ON FUNCTION public.email_cadastro_pendente_aprovacao(text) TO authenticated;

COMMENT ON FUNCTION public.email_cadastro_pendente_aprovacao(text) IS
  'Login: true se existe linha em usuarios com este e-mail e perfil_sistema = pendente_aprovacao.';
