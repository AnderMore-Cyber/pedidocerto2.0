-- Corrige publicação da mensagem global:
-- 1) INSERT para upsert quando a linha id=1 ainda não existir.
-- 2) RLS: administrador por auth.uid() OU pelo e-mail do JWT (quando id em usuarios ≠ auth).

DROP POLICY IF EXISTS sistema_mensagem_global_insert_admin ON public.sistema_mensagem_global;
CREATE POLICY sistema_mensagem_global_insert_admin
  ON public.sistema_mensagem_global
  FOR INSERT
  TO authenticated
  WITH CHECK (
    id = 1
    AND EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.perfil_sistema = 'administrador'
        AND (
          u.id = auth.uid()
          OR (
            u.email IS NOT NULL
            AND auth.jwt() ->> 'email' IS NOT NULL
            AND lower(trim(u.email)) = lower(trim(auth.jwt() ->> 'email'))
          )
        )
    )
  );

DROP POLICY IF EXISTS sistema_mensagem_global_update_admin ON public.sistema_mensagem_global;
CREATE POLICY sistema_mensagem_global_update_admin
  ON public.sistema_mensagem_global
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.perfil_sistema = 'administrador'
        AND (
          u.id = auth.uid()
          OR (
            u.email IS NOT NULL
            AND auth.jwt() ->> 'email' IS NOT NULL
            AND lower(trim(u.email)) = lower(trim(auth.jwt() ->> 'email'))
          )
        )
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.perfil_sistema = 'administrador'
        AND (
          u.id = auth.uid()
          OR (
            u.email IS NOT NULL
            AND auth.jwt() ->> 'email' IS NOT NULL
            AND lower(trim(u.email)) = lower(trim(auth.jwt() ->> 'email'))
          )
        )
    )
  );

GRANT INSERT ON public.sistema_mensagem_global TO authenticated;

INSERT INTO public.sistema_mensagem_global (id, titulo, corpo, ativo)
     VALUES (1, NULL, '', false)
ON CONFLICT (id) DO NOTHING;
