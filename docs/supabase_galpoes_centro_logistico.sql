-- Galpões do Centro Logístico de Armazenamento e Distribuição
-- Executar no SQL Editor do Supabase após revisar políticas RLS.

-- Modo de exibição no organograma (opcional; há fallback por nome no app)
ALTER TABLE secretarias
  ADD COLUMN IF NOT EXISTS organograma_modo text NOT NULL DEFAULT 'padrao';
-- Valores: 'padrao' | 'centro_logistico'

COMMENT ON COLUMN secretarias.organograma_modo IS
  'padrao: adjuntas/unidades; centro_logistico: filhos são galpões';

CREATE TABLE IF NOT EXISTS galpoes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  secretaria_id uuid NOT NULL REFERENCES secretarias(id) ON DELETE CASCADE,
  numero text NOT NULL,
  tipo_armazenamento text NOT NULL,
  vinculo_secretaria_id uuid REFERENCES secretarias(id) ON DELETE SET NULL,
  vinculo_superintendencia text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_galpoes_secretaria ON galpoes(secretaria_id);
CREATE INDEX IF NOT EXISTS idx_galpoes_vinculo_secretaria ON galpoes(vinculo_secretaria_id);

COMMENT ON TABLE galpoes IS
  'Galpões vinculados a uma secretaria tipo centro logístico; podem referenciar outra secretaria e texto de superintendência/setor.';

-- Ajuste RLS conforme seu projeto (ex.: só autenticados leem; só admin escreve)
-- ALTER TABLE galpoes ENABLE ROW LEVEL SECURITY;
