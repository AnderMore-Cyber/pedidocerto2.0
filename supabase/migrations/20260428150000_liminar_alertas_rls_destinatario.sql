-- SisLiminar: RLS em liminar_alertas — cada usuário lê/atualiza só alertas sem destinatário (broadcast)
-- ou em que usuario_destino_id = auth.uid(); perfis amplos do módulo e admin global veem todos.
-- INSERT permanece amplo (cadastro gera alertas para terceiros).
-- DELETE permanece amplo para não bloquear ON DELETE CASCADE a partir de public.liminares.

CREATE OR REPLACE FUNCTION public.liminar_user_pode_ver_todos_alertas_sisliminar()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND (
      public.is_administrador_global()
      OR EXISTS (
        SELECT 1
        FROM public.usuarios u
        WHERE u.id = auth.uid()
          AND (
            COALESCE(u.admin_modulo_juridica, false)
            OR COALESCE(u.sis_liminar_gerente_modulo, false)
            OR COALESCE(u.sis_liminar_alta_gestao_modulo, false)
          )
      )
    );
$$;

REVOKE ALL ON FUNCTION public.liminar_user_pode_ver_todos_alertas_sisliminar() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.liminar_user_pode_ver_todos_alertas_sisliminar() TO authenticated;

CREATE OR REPLACE FUNCTION public.liminar_alertas_session_pode_ler_ou_atualizar(p_usuario_destino_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    auth.uid() IS NOT NULL
    AND (
      public.liminar_user_pode_ver_todos_alertas_sisliminar()
      OR p_usuario_destino_id IS NULL
      OR p_usuario_destino_id = auth.uid()
    );
$$;

REVOKE ALL ON FUNCTION public.liminar_alertas_session_pode_ler_ou_atualizar(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.liminar_alertas_session_pode_ler_ou_atualizar(uuid) TO authenticated;

DROP POLICY IF EXISTS liminar_alertas_all_authenticated ON public.liminar_alertas;
DROP POLICY IF EXISTS liminar_alertas_select_destinatario ON public.liminar_alertas;
DROP POLICY IF EXISTS liminar_alertas_insert_authenticated ON public.liminar_alertas;
DROP POLICY IF EXISTS liminar_alertas_update_destinatario ON public.liminar_alertas;
DROP POLICY IF EXISTS liminar_alertas_delete_authenticated ON public.liminar_alertas;

CREATE POLICY liminar_alertas_select_destinatario ON public.liminar_alertas
  FOR SELECT TO authenticated
  USING (public.liminar_alertas_session_pode_ler_ou_atualizar(usuario_destino_id));

CREATE POLICY liminar_alertas_insert_authenticated ON public.liminar_alertas
  FOR INSERT TO authenticated
  WITH CHECK (true);

CREATE POLICY liminar_alertas_update_destinatario ON public.liminar_alertas
  FOR UPDATE TO authenticated
  USING (public.liminar_alertas_session_pode_ler_ou_atualizar(usuario_destino_id))
  WITH CHECK (public.liminar_alertas_session_pode_ler_ou_atualizar(usuario_destino_id));

-- Liminar excluída em cascata: qualquer sessão autenticada precisa conseguir apagar filhos,
-- alinhado à política aberta atual de public.liminares.
CREATE POLICY liminar_alertas_delete_authenticated ON public.liminar_alertas
  FOR DELETE TO authenticated
  USING (true);

COMMENT ON FUNCTION public.liminar_user_pode_ver_todos_alertas_sisliminar() IS
  'SisLiminar: perfil com visão ampla de alertas (admin global ou papéis jurídicos elevados).';

COMMENT ON FUNCTION public.liminar_alertas_session_pode_ler_ou_atualizar(uuid) IS
  'SisLiminar: pode SELECT/UPDATE na linha de liminar_alertas conforme usuario_destino_id e perfil.';
