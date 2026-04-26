-- SES-PRO administrativo deixa de ser obrigatório no cadastro global; protocolos ficam por pasta (trâmite).
ALTER TABLE public.liminares DROP CONSTRAINT IF EXISTS liminares_processo_sigadoc_unique;
ALTER TABLE public.liminares ALTER COLUMN processo_sigadoc DROP NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS liminares_processo_sigadoc_unique_partial
  ON public.liminares (processo_sigadoc)
  WHERE processo_sigadoc IS NOT NULL AND btrim(processo_sigadoc) <> '';
