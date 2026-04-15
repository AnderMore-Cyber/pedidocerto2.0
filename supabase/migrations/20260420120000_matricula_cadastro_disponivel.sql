-- Permite checar se uma matrícula já está em uso ANTES do signUp (cliente anon não lê usuarios via RLS).
-- Retorna true se a matrícula pode ser usada no cadastro (não existe outro registro com o mesmo valor, após trim).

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
  );
$$;

REVOKE ALL ON FUNCTION public.matricula_cadastro_disponivel(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.matricula_cadastro_disponivel(text) TO anon, authenticated;

COMMENT ON FUNCTION public.matricula_cadastro_disponivel(text) IS
  'Usado na tela de cadastro: true se nenhuma linha em public.usuarios usa esta matrícula (trim).';
