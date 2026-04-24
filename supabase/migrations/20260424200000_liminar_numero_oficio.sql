-- Número do ofício (padrão institucional: OFÍCIO Nº sequencial/ano/siglas).
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS numero_oficio text NULL;

COMMENT ON COLUMN public.liminares.numero_oficio IS
  'Identificação do ofício emissão (ex.: OFÍCIO Nº 15/2026/DGP/SETOR), conforme manual de redação.';
