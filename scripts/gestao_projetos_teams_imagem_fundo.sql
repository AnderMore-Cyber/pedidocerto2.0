-- Imagem de fundo opcional do card do time (URL pública, ex. Supabase Storage).
ALTER TABLE public.teams ADD COLUMN IF NOT EXISTS imagem_fundo_url TEXT;

COMMENT ON COLUMN public.teams.imagem_fundo_url IS
  'URL da imagem de fundo do grupo (exibida no card com transparência).';
