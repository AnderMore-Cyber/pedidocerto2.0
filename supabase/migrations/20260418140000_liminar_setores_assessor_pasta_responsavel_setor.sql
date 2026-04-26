-- SisLiminar: separa assessor da pasta (quem acompanha/encaminha) do responsável do setor (quem responde pela pasta).

ALTER TABLE public.liminar_setores
  ADD COLUMN IF NOT EXISTS responsavel_setor_usuario_id UUID REFERENCES public.usuarios (id) ON DELETE SET NULL;

COMMENT ON COLUMN public.liminar_setores.responsavel_setor_usuario_id IS
  'Usuário do setor que responde formalmente por esta pasta (recebimento/manifestação após o fluxo do assessor da pasta).';

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'liminar_setores'
      AND column_name = 'assessor_responsavel_usuario_id'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'liminar_setores'
      AND column_name = 'assessor_pasta_usuario_id'
  ) THEN
    ALTER TABLE public.liminar_setores
      RENAME COLUMN assessor_responsavel_usuario_id TO assessor_pasta_usuario_id;
  END IF;
END $$;

ALTER TABLE public.liminar_setores
  ADD COLUMN IF NOT EXISTS assessor_pasta_usuario_id UUID REFERENCES public.usuarios (id) ON DELETE SET NULL;

COMMENT ON COLUMN public.liminar_setores.assessor_pasta_usuario_id IS
  'Assessor da pasta: acompanha a pasta e encaminha ao setor; leitura da pasta na abertura quando for este usuário.';

COMMENT ON COLUMN public.liminar_setores.assessor_responsavel_nome IS
  'Opcional: nota ou contato adicional do assessor da pasta (além do usuário vinculado).';
COMMENT ON COLUMN public.liminar_setores.assessor_responsavel_email IS
  'Opcional: e-mail de contato do assessor da pasta.';
