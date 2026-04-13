-- Comentários persistentes no workspace do projeto + menções (@) com leitura.

CREATE TABLE IF NOT EXISTS public.project_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES public.projects (id) ON DELETE CASCADE,
  author_id uuid NOT NULL REFERENCES public.usuarios (id) ON DELETE CASCADE,
  body text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_project_comments_project_created
  ON public.project_comments (project_id, created_at);

CREATE TABLE IF NOT EXISTS public.project_comment_mentions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  comment_id uuid NOT NULL REFERENCES public.project_comments (id) ON DELETE CASCADE,
  mentioned_user_id uuid NOT NULL REFERENCES public.usuarios (id) ON DELETE CASCADE,
  read_at timestamptz,
  CONSTRAINT uq_project_comment_mentions_comment_user UNIQUE (comment_id, mentioned_user_id)
);

CREATE INDEX IF NOT EXISTS idx_project_comment_mentions_user_unread
  ON public.project_comment_mentions (mentioned_user_id)
  WHERE read_at IS NULL;

ALTER TABLE public.project_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_comment_mentions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS public_auth_all_project_comments ON public.project_comments;
CREATE POLICY public_auth_all_project_comments ON public.project_comments
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS public_auth_all_project_comment_mentions ON public.project_comment_mentions;
CREATE POLICY public_auth_all_project_comment_mentions ON public.project_comment_mentions
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

COMMENT ON TABLE public.project_comments IS
  'Comentários da aba Comentários do workspace SES Projetos (visíveis à equipe do projeto).';
COMMENT ON TABLE public.project_comment_mentions IS
  'Menções explícitas (@ usuário) em comentários; read_at nulo = não lido pelo mencionado.';
