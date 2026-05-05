-- SisLiminar: suporte à designação do técnico responsável pelo setor (app → tecnico_responsavel_* + historico_json).
-- As colunas public.liminares.tecnico_responsavel_id / tecnico_responsavel_nome já existem em 20260408120000_modulo_liminares.sql.
-- A política liminares_update_authenticated (20260502180000_liminar_rls_delete_somente_administrador.sql) já permite UPDATE para authenticated.

CREATE INDEX IF NOT EXISTS idx_liminares_tecnico_responsavel
  ON public.liminares (tecnico_responsavel_id);

COMMENT ON COLUMN public.liminares.tecnico_responsavel_id IS
  'Usuário (public.usuarios) designado como técnico / responsável operacional do setor competente nesta liminar.';
COMMENT ON COLUMN public.liminares.tecnico_responsavel_nome IS
  'Nome exibido gravado junto ao vínculo (espelho do cadastro no momento da designação/troca).';
