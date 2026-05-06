-- Mensagem global: escopo (todos vs destinatários) + histórico de publicações (auditoria).

ALTER TABLE public.sistema_mensagem_global
  ADD COLUMN IF NOT EXISTS escopo TEXT NOT NULL DEFAULT 'todos';

ALTER TABLE public.sistema_mensagem_global
  DROP CONSTRAINT IF EXISTS sistema_mensagem_global_escopo_check;

ALTER TABLE public.sistema_mensagem_global
  ADD CONSTRAINT sistema_mensagem_global_escopo_check
  CHECK (escopo IN ('todos', 'selecionados'));

ALTER TABLE public.sistema_mensagem_global
  ADD COLUMN IF NOT EXISTS destinatarios_ids UUID[] NOT NULL DEFAULT '{}';

COMMENT ON COLUMN public.sistema_mensagem_global.escopo IS
  'todos = modal para qualquer usuário autenticado; selecionados = apenas ids em destinatarios_ids.';

COMMENT ON COLUMN public.sistema_mensagem_global.destinatarios_ids IS
  'Quando escopo = selecionados, lista de public.usuarios.id que devem ver o aviso.';

DROP TRIGGER IF EXISTS trg_sistema_mensagem_global_touch ON public.sistema_mensagem_global;
CREATE TRIGGER trg_sistema_mensagem_global_touch
  BEFORE INSERT OR UPDATE ON public.sistema_mensagem_global
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_sistema_mensagem_global_touch();

-- ---------------------------------------------------------------------------
-- Histórico (append-only): quem publicou, snapshot do texto e do público-alvo.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.sistema_mensagem_global_historico (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  titulo TEXT,
  corpo TEXT NOT NULL,
  ativo BOOLEAN NOT NULL,
  escopo TEXT NOT NULL
    CHECK (escopo IN ('todos', 'selecionados')),
  destinatarios_ids UUID[] NOT NULL DEFAULT '{}',
  autor_id UUID REFERENCES public.usuarios(id) ON DELETE SET NULL,
  autor_nome TEXT NOT NULL,
  autor_matricula TEXT,
  criado_em TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_sistema_mensagem_global_historico_criado_em
  ON public.sistema_mensagem_global_historico (criado_em DESC);

COMMENT ON TABLE public.sistema_mensagem_global_historico IS
  'Registro de cada publicação da mensagem global (administradores).';

ALTER TABLE public.sistema_mensagem_global_historico ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS sistema_mensagem_global_historico_select_admin
  ON public.sistema_mensagem_global_historico;
CREATE POLICY sistema_mensagem_global_historico_select_admin
  ON public.sistema_mensagem_global_historico
  FOR SELECT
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

DROP POLICY IF EXISTS sistema_mensagem_global_historico_insert_admin
  ON public.sistema_mensagem_global_historico;
CREATE POLICY sistema_mensagem_global_historico_insert_admin
  ON public.sistema_mensagem_global_historico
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

GRANT SELECT, INSERT ON public.sistema_mensagem_global_historico TO authenticated;
