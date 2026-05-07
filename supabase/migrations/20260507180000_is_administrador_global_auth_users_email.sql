-- Reforça is_administrador_global para exclusão de liminares (e demais RLS que usam a função):
-- 1) perfil_sistema comparado com lower(trim) — evita divergência de caixa no banco.
-- 2) Terceiro caminho: e-mail do auth.users (auth.uid()) = e-mail em public.usuarios,
--    quando JWT não traz 'email' ou há divergência de claims em alguns clientes.

CREATE OR REPLACE FUNCTION public.is_administrador_global()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE lower(trim(COALESCE(u.perfil_sistema, ''))) = 'administrador'
        AND (
          u.id = auth.uid()
          OR (
            u.email IS NOT NULL
            AND length(trim(u.email)) > 0
            AND length(trim(COALESCE(auth.jwt() ->> 'email', ''))) > 0
            AND lower(trim(u.email)) = lower(trim(auth.jwt() ->> 'email'))
          )
          OR EXISTS (
            SELECT 1
            FROM auth.users au
            WHERE au.id = auth.uid()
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
$$;

COMMENT ON FUNCTION public.is_administrador_global() IS
  'True se existe usuarios com perfil administrador e (id = auth.uid() OU e-mail = JWT OU e-mail = auth.users da sessão).';
