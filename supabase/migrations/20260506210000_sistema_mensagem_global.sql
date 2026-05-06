-- Comunicado global: todos leem (anon + authenticated); só administradores atualizam.
-- Uma única linha (id = 1). [updated_at] dispara novo aviso no app (comparação local).

CREATE TABLE IF NOT EXISTS public.sistema_mensagem_global (
  id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  titulo TEXT,
  corpo TEXT NOT NULL DEFAULT '',
  ativo BOOLEAN NOT NULL DEFAULT false,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.sistema_mensagem_global IS
  'Mensagem exibida em modal para todos os usuários; updated_at identifica revisão (Ctrl+F5 / deploy, etc.).';

INSERT INTO public.sistema_mensagem_global (id, titulo, corpo, ativo)
VALUES (
  1,
  NULL,
  '',
  false
)
ON CONFLICT (id) DO NOTHING;

CREATE OR REPLACE FUNCTION public.fn_sistema_mensagem_global_touch()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sistema_mensagem_global_touch ON public.sistema_mensagem_global;
CREATE TRIGGER trg_sistema_mensagem_global_touch
  BEFORE UPDATE ON public.sistema_mensagem_global
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_sistema_mensagem_global_touch();

ALTER TABLE public.sistema_mensagem_global ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS sistema_mensagem_global_select_publico ON public.sistema_mensagem_global;
CREATE POLICY sistema_mensagem_global_select_publico
  ON public.sistema_mensagem_global
  FOR SELECT
  TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS sistema_mensagem_global_update_admin ON public.sistema_mensagem_global;
CREATE POLICY sistema_mensagem_global_update_admin
  ON public.sistema_mensagem_global
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = auth.uid()
        AND u.perfil_sistema = 'administrador'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.usuarios u
      WHERE u.id = auth.uid()
        AND u.perfil_sistema = 'administrador'
    )
  );

GRANT SELECT ON public.sistema_mensagem_global TO anon, authenticated;
GRANT UPDATE ON public.sistema_mensagem_global TO authenticated;
