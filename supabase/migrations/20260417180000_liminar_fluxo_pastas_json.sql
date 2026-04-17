-- Trilha operacional por pasta de assessoramento (alerta → assessor → setor → manifestação → retorno).
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS fluxo_pastas_json JSONB NOT NULL DEFAULT '[]'::jsonb;

COMMENT ON COLUMN public.liminares.fluxo_pastas_json IS
  'Lista de objetos por pasta (1–5): timestamps de alerta, leitura assessor, encaminhamento, recebimento/manifestação do setor, retorno ao assessor.';
