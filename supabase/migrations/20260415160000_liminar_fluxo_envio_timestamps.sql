-- Fluxo SisLiminar: envio ao assessor e recebimento pelo setor após encaminhamento.

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS enviada_assessor_em TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS setor_recebeu_encaminhamento_em TIMESTAMPTZ;

COMMENT ON COLUMN public.liminares.enviada_assessor_em IS 'Quando o cadastro disparou notificação / envio ao assessor jurídico (Salvar e enviar).';
COMMENT ON COLUMN public.liminares.setor_recebeu_encaminhamento_em IS 'Primeira abertura pelo setor competente após data_encaminhamento_setor.';
