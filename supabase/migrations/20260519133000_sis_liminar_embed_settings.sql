-- URL do embed Looker Studio: fora do bundle JS estático (carregado em runtime).
-- Nota: usuários autenticados ainda podem ver o valor na aba Rede (DevTools); não há como
-- ocultar o destino real do iframe apenas no cliente.

CREATE TABLE IF NOT EXISTS public.sis_liminar_embed_settings (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  looker_liminares_embed_url text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.sis_liminar_embed_settings IS
  'Configuração SisLiminar: URL de incorporação do relatório Looker (uma linha, id=1).';

ALTER TABLE public.sis_liminar_embed_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS sis_liminar_embed_settings_select_authenticated ON public.sis_liminar_embed_settings;

CREATE POLICY sis_liminar_embed_settings_select_authenticated
  ON public.sis_liminar_embed_settings
  FOR SELECT
  TO authenticated
  USING (true);

INSERT INTO public.sis_liminar_embed_settings (id, looker_liminares_embed_url)
VALUES (
  1,
  'https://datastudio.google.com/embed/reporting/8f149fc7-e978-4580-ac4f-01e7742a13ab/page/bKbyF'
)
ON CONFLICT (id) DO UPDATE SET
  looker_liminares_embed_url = EXCLUDED.looker_liminares_embed_url,
  updated_at = now();
