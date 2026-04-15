-- Amplia a checagem: matrícula pode existir só em auth.users (user_metadata do signUp)
-- se o insert em public.usuarios falhar (RLS etc.), e a RPC antiga só lia usuarios.

CREATE OR REPLACE FUNCTION public.matricula_cadastro_disponivel(p_matricula text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NOT EXISTS (
    SELECT 1
    FROM public.usuarios u
    WHERE u.matricula IS NOT NULL
      AND btrim(u.matricula) <> ''
      AND btrim(u.matricula) = btrim(p_matricula)
  )
  AND NOT EXISTS (
    SELECT 1
    FROM auth.users au
    WHERE au.raw_user_meta_data ? 'matricula'
      AND btrim(au.raw_user_meta_data->>'matricula') <> ''
      AND btrim(au.raw_user_meta_data->>'matricula') = btrim(p_matricula)
  );
$$;

REVOKE ALL ON FUNCTION public.matricula_cadastro_disponivel(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.matricula_cadastro_disponivel(text) TO anon, authenticated;

COMMENT ON FUNCTION public.matricula_cadastro_disponivel(text) IS
  'Cadastro: true se matrícula livre em public.usuarios e em auth.users (raw_user_meta_data.matricula).';
