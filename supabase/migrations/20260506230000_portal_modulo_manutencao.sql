-- Indisponibilidade de módulos do portal (manutenção). Leitura pública; escrita só admin global.

CREATE TABLE IF NOT EXISTS public.portal_modulo_manutencao (
  modulo_id TEXT PRIMARY KEY CHECK (
    modulo_id IN (
      'sigma_h',
      'projetos_ses',
      'juridica_ses',
      'pessoas_ses',
      'fluxo_isometrico'
    )
  ),
  indisponivel BOOLEAN NOT NULL DEFAULT false,
  previsao_online_em TIMESTAMPTZ,
  mensagem_opcional TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.portal_modulo_manutencao IS
  'Quando indisponivel=true, usuários não administradores globais não acessam o módulo no portal; admins seguem liberados.';

CREATE OR REPLACE FUNCTION public.fn_portal_modulo_manutencao_touch()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_portal_modulo_manutencao_touch ON public.portal_modulo_manutencao;
CREATE TRIGGER trg_portal_modulo_manutencao_touch
  BEFORE INSERT OR UPDATE ON public.portal_modulo_manutencao
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_portal_modulo_manutencao_touch();

ALTER TABLE public.portal_modulo_manutencao ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS portal_modulo_manutencao_select_publico ON public.portal_modulo_manutencao;
CREATE POLICY portal_modulo_manutencao_select_publico
  ON public.portal_modulo_manutencao
  FOR SELECT
  TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS portal_modulo_manutencao_insert_admin ON public.portal_modulo_manutencao;
CREATE POLICY portal_modulo_manutencao_insert_admin
  ON public.portal_modulo_manutencao
  FOR INSERT
  TO authenticated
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

DROP POLICY IF EXISTS portal_modulo_manutencao_update_admin ON public.portal_modulo_manutencao;
CREATE POLICY portal_modulo_manutencao_update_admin
  ON public.portal_modulo_manutencao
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

DROP POLICY IF EXISTS portal_modulo_manutencao_delete_admin ON public.portal_modulo_manutencao;
CREATE POLICY portal_modulo_manutencao_delete_admin
  ON public.portal_modulo_manutencao
  FOR DELETE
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
  );

GRANT SELECT ON public.portal_modulo_manutencao TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.portal_modulo_manutencao TO authenticated;
