-- Quando public.usuarios.id ≠ auth.users.id (cadastro legado / UUID próprio), checagens só com
-- u.id = auth.uid() falham mesmo com perfil_sistema = administrador. Alinha com RLS que usa
-- auth.jwt() ->> 'email' ↔ usuarios.email (ex.: fluxo_isometrico_membro, relatório custos).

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
      WHERE u.perfil_sistema = 'administrador'
        AND (
          u.id = auth.uid()
          OR (
            u.email IS NOT NULL
            AND length(trim(u.email)) > 0
            AND length(trim(COALESCE(auth.jwt() ->> 'email', ''))) > 0
            AND lower(trim(u.email)) = lower(trim(auth.jwt() ->> 'email'))
          )
        )
    ),
    false
  );
$$;

COMMENT ON FUNCTION public.is_administrador_global() IS
  'True se existe linha em public.usuarios com perfil_sistema = administrador e (id = auth.uid() OU e-mail igual ao JWT).';

-- DELETE liminar como administrador: mesma regra, via função (evita duplicar lógica).
DROP POLICY IF EXISTS liminares_delete_administrador_sistema ON public.liminares;

CREATE POLICY liminares_delete_administrador_sistema ON public.liminares
  FOR DELETE TO authenticated
  USING (public.is_administrador_global());

COMMENT ON POLICY liminares_delete_administrador_sistema ON public.liminares IS
  'Exclusão por administrador global (is_administrador_global: auth.uid() ou e-mail JWT ↔ usuarios).';

-- Cadastrante extrajudicial: created_by referencia public.usuarios.id; alinhar com sessão por e-mail.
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
          AND length(trim(COALESCE(auth.jwt() ->> 'email', ''))) > 0
          AND lower(trim(u_creator.email)) = lower(trim(auth.jwt() ->> 'email'))
      )
    )
  );

COMMENT ON POLICY liminares_delete_extrajudicial_criador ON public.liminares IS
  'Exclusão pelo cadastrante (created_by): natureza extrajudicial; created_by = auth.uid() OU mesmo e-mail que o JWT.';
