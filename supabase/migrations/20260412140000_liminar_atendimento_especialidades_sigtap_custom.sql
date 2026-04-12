-- SisLiminar: catálogo de especialidades (CFM/AMB), procedimentos fora do SIGTAP e itens de atendimento na liminar.

CREATE TABLE IF NOT EXISTS public.especialidades_medicas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL,
  foco_principal TEXT NOT NULL DEFAULT 'adulto'
    CHECK (foco_principal IN ('adulto', 'pediatrica', 'neonatal', 'todas')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT especialidades_medicas_nome_unique UNIQUE (nome)
);

CREATE TABLE IF NOT EXISTS public.sigtap_procedimentos_custom (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL,
  descricao TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by UUID REFERENCES public.usuarios(id) ON DELETE SET NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_sigtap_procedimentos_custom_nome_lower
  ON public.sigtap_procedimentos_custom (lower(trim(nome)));

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS atendimento_itens_json JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE public.especialidades_medicas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sigtap_procedimentos_custom ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS especialidades_medicas_select_authenticated ON public.especialidades_medicas;
CREATE POLICY especialidades_medicas_select_authenticated ON public.especialidades_medicas
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS especialidades_medicas_insert_authenticated ON public.especialidades_medicas;
CREATE POLICY especialidades_medicas_insert_authenticated ON public.especialidades_medicas
  FOR INSERT TO authenticated WITH CHECK (true);

DROP POLICY IF EXISTS sigtap_procedimentos_custom_all_authenticated ON public.sigtap_procedimentos_custom;
CREATE POLICY sigtap_procedimentos_custom_all_authenticated ON public.sigtap_procedimentos_custom
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

COMMENT ON TABLE public.especialidades_medicas IS 'Especialidades médicas (nomes únicos); seed CFM/AMB';
COMMENT ON TABLE public.sigtap_procedimentos_custom IS 'Procedimentos informados pelo usuário quando não existem no SIGTAP';
COMMENT ON COLUMN public.liminares.atendimento_itens_json IS 'Lista de itens solicitados (SIGTAP, consulta, cirurgia, fora SIGTAP)';

-- Seed inicial (ON CONFLICT preserva alterações manuais se o nome já existir)
INSERT INTO public.especialidades_medicas (nome, foco_principal) VALUES
  ('Acupuntura', 'adulto'),
  ('Alergia e Imunologia', 'adulto'),
  ('Anestesiologia', 'adulto'),
  ('Angiologia', 'adulto'),
  ('Cardiologia', 'adulto'),
  ('Cirurgia Cardiovascular', 'adulto'),
  ('Cirurgia de Cabeça e Pescoço', 'adulto'),
  ('Cirurgia do Aparelho Digestivo', 'adulto'),
  ('Cirurgia Geral', 'adulto'),
  ('Cirurgia Oncológica', 'adulto'),
  ('Cirurgia Plástica', 'adulto'),
  ('Cirurgia Torácica', 'adulto'),
  ('Cirurgia Vascular', 'adulto'),
  ('Clínica Médica', 'adulto'),
  ('Coloproctologia', 'adulto'),
  ('Dermatologia', 'adulto'),
  ('Endocrinologia e Metabologia', 'adulto'),
  ('Endoscopia', 'adulto'),
  ('Gastroenterologia', 'adulto'),
  ('Geriatria', 'adulto'),
  ('Ginecologia e Obstetrícia', 'adulto'),
  ('Hematologia e Hemoterapia', 'adulto'),
  ('Infectologia', 'adulto'),
  ('Mastologia', 'adulto'),
  ('Medicina de Emergência', 'adulto'),
  ('Medicina de Família e Comunidade', 'todas'),
  ('Medicina do Trabalho', 'adulto'),
  ('Medicina do Tráfego', 'adulto'),
  ('Medicina Esportiva', 'adulto'),
  ('Medicina Física e Reabilitação', 'adulto'),
  ('Medicina Intensiva', 'adulto'),
  ('Medicina Legal e Perícia Médica', 'adulto'),
  ('Medicina Nuclear', 'adulto'),
  ('Medicina Preventiva e Social', 'todas'),
  ('Nefrologia', 'adulto'),
  ('Neurocirurgia', 'adulto'),
  ('Neurologia', 'adulto'),
  ('Nutrologia', 'adulto'),
  ('Oftalmologia', 'adulto'),
  ('Oncologia Clínica', 'adulto'),
  ('Ortopedia e Traumatologia', 'adulto'),
  ('Otorrinolaringologia', 'adulto'),
  ('Patologia', 'todas'),
  ('Patologia Clínica / Medicina Laboratorial', 'todas'),
  ('Pneumologia', 'adulto'),
  ('Psiquiatria', 'adulto'),
  ('Radiologia e Diagnóstico por Imagem', 'todas'),
  ('Radioterapia', 'adulto'),
  ('Reumatologia', 'adulto'),
  ('Urologia', 'adulto'),
  ('Pediatria', 'pediatrica'),
  ('Alergia e Imunologia Pediátrica', 'pediatrica'),
  ('Cardiologia Pediátrica', 'pediatrica'),
  ('Dermatologia Pediátrica', 'pediatrica'),
  ('Endocrinologia Pediátrica', 'pediatrica'),
  ('Gastroenterologia Pediátrica', 'pediatrica'),
  ('Hematologia e Hemoterapia Pediátrica', 'pediatrica'),
  ('Infectologia Pediátrica', 'pediatrica'),
  ('Medicina do Adolescente (Hebiatria)', 'pediatrica'),
  ('Nefrologia Pediátrica', 'pediatrica'),
  ('Neurologia Pediátrica (Neuropediatria)', 'pediatrica'),
  ('Nutrologia Pediátrica', 'pediatrica'),
  ('Oncologia Pediátrica', 'pediatrica'),
  ('Pneumologia Pediátrica', 'pediatrica'),
  ('Psiquiatria da Infância e Adolescência', 'pediatrica'),
  ('Reumatologia Pediátrica', 'pediatrica'),
  ('Cirurgia Pediátrica', 'pediatrica'),
  ('Medicina Intensiva Pediátrica', 'pediatrica'),
  ('Emergência Pediátrica', 'pediatrica'),
  ('Neonatologia', 'neonatal'),
  ('Medicina Fetal', 'neonatal'),
  ('Medicina Intensiva Neonatal', 'neonatal')
ON CONFLICT (nome) DO NOTHING;
