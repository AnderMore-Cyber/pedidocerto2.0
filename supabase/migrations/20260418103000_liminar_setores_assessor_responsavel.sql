-- SisLiminar: assessor da pasta (nome/e-mail/ID) + vínculo oficial das pastas 1–5 aos setores SAF, ATCRUE, HOME CARE, CRIDAC, NAJ.

ALTER TABLE public.liminar_setores
  ADD COLUMN IF NOT EXISTS assessor_responsavel_nome TEXT,
  ADD COLUMN IF NOT EXISTS assessor_responsavel_email TEXT,
  ADD COLUMN IF NOT EXISTS assessor_responsavel_usuario_id UUID REFERENCES public.usuarios (id) ON DELETE SET NULL;

COMMENT ON COLUMN public.liminar_setores.assessor_responsavel_nome IS
  'Assessor responsável por dar andamento na pasta vinculada a este setor (exibição e contato).';
COMMENT ON COLUMN public.liminar_setores.assessor_responsavel_email IS
  'E-mail opcional do assessor da pasta.';
COMMENT ON COLUMN public.liminar_setores.assessor_responsavel_usuario_id IS
  'Quando preenchido, o app pode registrar recebimento na pasta ao abrir a liminar com este usuário logado.';

-- Libera reatribuição sem violar índice único em assessoramento_pasta.
UPDATE public.liminar_setores SET assessoramento_pasta = NULL;

UPDATE public.liminar_setores SET assessoramento_pasta = 1, sort_order = 1 WHERE UPPER(TRIM(sigla)) = 'SAF';
UPDATE public.liminar_setores SET assessoramento_pasta = 2, sort_order = 2 WHERE UPPER(TRIM(sigla)) = 'ATCRUE';
UPDATE public.liminar_setores SET assessoramento_pasta = 4, sort_order = 4 WHERE UPPER(TRIM(sigla)) = 'CRIDAC';

INSERT INTO public.liminar_setores (sigla, descricao, competencias, categoria, sort_order, assessoramento_pasta)
VALUES (
  'HOME CARE',
  'Home Care — continuidade assistencial domiciliar',
  'Andamento da pasta 3 (Home Care) e acompanhamento dos itens desta trilha.',
  'saude_mt',
  3,
  3
)
ON CONFLICT (sigla) DO UPDATE SET
  assessoramento_pasta = EXCLUDED.assessoramento_pasta,
  sort_order = EXCLUDED.sort_order,
  descricao = EXCLUDED.descricao,
  competencias = EXCLUDED.competencias,
  categoria = EXCLUDED.categoria;

INSERT INTO public.liminar_setores (sigla, descricao, competencias, categoria, sort_order, assessoramento_pasta)
VALUES (
  'NAJ',
  'Núcleo de Assessoramento Jurídico',
  'Andamento da pasta 5 (especialidade médica / trilha associada ao assessoramento).',
  'juridico',
  5,
  5
)
ON CONFLICT (sigla) DO UPDATE SET
  assessoramento_pasta = EXCLUDED.assessoramento_pasta,
  sort_order = EXCLUDED.sort_order,
  descricao = EXCLUDED.descricao,
  competencias = EXCLUDED.competencias,
  categoria = EXCLUDED.categoria;
