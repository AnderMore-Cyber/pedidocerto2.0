-- Chat interno por liminar (mensagens com pasta, papel e identificação do autor).
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS chat_interno_json JSONB NOT NULL DEFAULT '[]'::jsonb;

COMMENT ON COLUMN public.liminares.chat_interno_json IS
  'Mensagens do chat interno: id, texto, usuario_nome, usuario_matricula, quando (ISO UTC), pasta_numero (1–5), papel (assessor_pasta | responsavel_setor).';
