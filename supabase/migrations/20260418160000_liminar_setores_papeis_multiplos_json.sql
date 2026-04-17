-- SisLiminar: vários assessores da pasta e vários responsáveis do setor por registro (JSONB de UUIDs em texto).

ALTER TABLE public.liminar_setores
  ADD COLUMN IF NOT EXISTS assessores_pasta_usuario_ids jsonb NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS responsaveis_setor_usuario_ids jsonb NOT NULL DEFAULT '[]'::jsonb;

COMMENT ON COLUMN public.liminar_setores.assessores_pasta_usuario_ids IS
  'Lista de UUIDs (texto) de usuários assessores da pasta (módulo jurídico).';
COMMENT ON COLUMN public.liminar_setores.responsaveis_setor_usuario_ids IS
  'Lista de UUIDs (texto) de usuários responsáveis pelo setor nesta pasta (módulo jurídico).';

UPDATE public.liminar_setores
SET assessores_pasta_usuario_ids = jsonb_build_array(assessor_pasta_usuario_id::text)
WHERE assessor_pasta_usuario_id IS NOT NULL
  AND jsonb_array_length(assessores_pasta_usuario_ids) = 0;

UPDATE public.liminar_setores
SET responsaveis_setor_usuario_ids = jsonb_build_array(responsavel_setor_usuario_id::text)
WHERE responsavel_setor_usuario_id IS NOT NULL
  AND jsonb_array_length(responsaveis_setor_usuario_ids) = 0;
