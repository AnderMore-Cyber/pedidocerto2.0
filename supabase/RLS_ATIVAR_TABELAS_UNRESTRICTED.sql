-- =============================================================================
-- RLS: corrigir tabelas «UNRESTRICTED» no Supabase (sem perder dados)
-- =============================================================================
-- O que este script faz:
--   • ALTER TABLE ... ENABLE ROW LEVEL SECURITY — não remove nem altera linhas.
--   • Cria políticas para o role «authenticated» (usuário com sessão JWT válida).
-- O que NÃO muda:
--   • Dados existentes permanecem intactos.
--   • A chave «service_role» continua a ignorar RLS (Edge Functions / backend).
--
-- Após executar: usuários anônimos (chave anon sem login) deixam de ler/escrever
-- nestas tabelas via PostgREST — alinhado ao aviso do painel Supabase.
--
-- Como aplicar: SQL Editor do Supabase → colar → Run. Se alguma tabela não
-- existir no seu projeto, comente o bloco correspondente ou use o script
-- alternativo com IF EXISTS (fim do arquivo).
-- =============================================================================

-- Política única por tabela: CRUD para usuários autenticados (mesmo padrão de
-- docs/supabase_modulo_gestao_projetos_hibrido.sql e scripts CNES/CATMED).

-- ---------------------------------------------------------------------------
-- Atas e marcas
-- ---------------------------------------------------------------------------
ALTER TABLE public.atas ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_atas ON public.atas;
CREATE POLICY public_auth_all_atas ON public.atas FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.ata_credores ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_ata_credores ON public.ata_credores;
CREATE POLICY public_auth_all_ata_credores ON public.ata_credores FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.ata_credor_itens ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_ata_credor_itens ON public.ata_credor_itens;
CREATE POLICY public_auth_all_ata_credor_itens ON public.ata_credor_itens FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.marcas_fabricantes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_marcas_fabricantes ON public.marcas_fabricantes;
CREATE POLICY public_auth_all_marcas_fabricantes ON public.marcas_fabricantes FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- Auditoria
-- ---------------------------------------------------------------------------
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_audit_logs ON public.audit_logs;
CREATE POLICY public_auth_all_audit_logs ON public.audit_logs FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- Infraestrutura / unidades / patrimônio
-- ---------------------------------------------------------------------------
ALTER TABLE public.blocos_hospitalares ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_blocos_hospitalares ON public.blocos_hospitalares;
CREATE POLICY public_auth_all_blocos_hospitalares ON public.blocos_hospitalares FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.salas_hospitalares ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_salas_hospitalares ON public.salas_hospitalares;
CREATE POLICY public_auth_all_salas_hospitalares ON public.salas_hospitalares FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.sala_equipamento_padrao ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_sala_equipamento_padrao ON public.sala_equipamento_padrao;
CREATE POLICY public_auth_all_sala_equipamento_padrao ON public.sala_equipamento_padrao FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.unidade_blocos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_unidade_blocos ON public.unidade_blocos;
CREATE POLICY public_auth_all_unidade_blocos ON public.unidade_blocos FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.unidade_bloco_salas ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_unidade_bloco_salas ON public.unidade_bloco_salas;
CREATE POLICY public_auth_all_unidade_bloco_salas ON public.unidade_bloco_salas FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.unidades_hospitalares ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_unidades_hospitalares ON public.unidades_hospitalares;
CREATE POLICY public_auth_all_unidades_hospitalares ON public.unidades_hospitalares FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.unidade_patrimonio_equipamentos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_unidade_patrimonio_equipamentos ON public.unidade_patrimonio_equipamentos;
CREATE POLICY public_auth_all_unidade_patrimonio_equipamentos ON public.unidade_patrimonio_equipamentos FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.unidades_medida ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_unidades_medida ON public.unidades_medida;
CREATE POLICY public_auth_all_unidades_medida ON public.unidades_medida FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.galpoes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_galpoes ON public.galpoes;
CREATE POLICY public_auth_all_galpoes ON public.galpoes FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.gabinete_gestao_hospitalar_unidades ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_gabinete_gestao_hospitalar_unidades ON public.gabinete_gestao_hospitalar_unidades;
CREATE POLICY public_auth_all_gabinete_gestao_hospitalar_unidades ON public.gabinete_gestao_hospitalar_unidades FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- Organograma / governo
-- ---------------------------------------------------------------------------
ALTER TABLE public.governo ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_governo ON public.governo;
CREATE POLICY public_auth_all_governo ON public.governo FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.secretarias ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_secretarias ON public.secretarias;
CREATE POLICY public_auth_all_secretarias ON public.secretarias FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.secretarias_adjuntas ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_secretarias_adjuntas ON public.secretarias_adjuntas;
CREATE POLICY public_auth_all_secretarias_adjuntas ON public.secretarias_adjuntas FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.setores ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_setores ON public.setores;
CREATE POLICY public_auth_all_setores ON public.setores FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- CNES (tabelas «antigas» sem sufixo _novo)
-- ---------------------------------------------------------------------------
ALTER TABLE public.cnes_equipamentos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_cnes_equipamentos ON public.cnes_equipamentos;
CREATE POLICY public_auth_all_cnes_equipamentos ON public.cnes_equipamentos FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.cnes_equipesatencaobasica ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_cnes_equipesatencaobasica ON public.cnes_equipesatencaobasica;
CREATE POLICY public_auth_all_cnes_equipesatencaobasica ON public.cnes_equipesatencaobasica FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.cnes_estabelecimentos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_cnes_estabelecimentos ON public.cnes_estabelecimentos;
CREATE POLICY public_auth_all_cnes_estabelecimentos ON public.cnes_estabelecimentos FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.cnes_servicoclassificacao ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_cnes_servicoclassificacao ON public.cnes_servicoclassificacao;
CREATE POLICY public_auth_all_cnes_servicoclassificacao ON public.cnes_servicoclassificacao FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- Custos / Indicasus
-- ---------------------------------------------------------------------------
ALTER TABLE public.custo_unidade_importacao ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_custo_unidade_importacao ON public.custo_unidade_importacao;
CREATE POLICY public_auth_all_custo_unidade_importacao ON public.custo_unidade_importacao FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.custo_unidade_importacao_historico ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_custo_unidade_importacao_historico ON public.custo_unidade_importacao_historico;
CREATE POLICY public_auth_all_custo_unidade_importacao_historico ON public.custo_unidade_importacao_historico FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.indicasus_importacao ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_indicasus_importacao ON public.indicasus_importacao;
CREATE POLICY public_auth_all_indicasus_importacao ON public.indicasus_importacao FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.indicasus_importacao_historico ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_indicasus_importacao_historico ON public.indicasus_importacao_historico;
CREATE POLICY public_auth_all_indicasus_importacao_historico ON public.indicasus_importacao_historico FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- Fornecedores
-- ---------------------------------------------------------------------------
ALTER TABLE public.fornecedores ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_fornecedores ON public.fornecedores;
CREATE POLICY public_auth_all_fornecedores ON public.fornecedores FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.fornecedor_representantes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_fornecedor_representantes ON public.fornecedor_representantes;
CREATE POLICY public_auth_all_fornecedor_representantes ON public.fornecedor_representantes FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- ---------------------------------------------------------------------------
-- Usuários e permissões (app usa sessão após login)
-- ---------------------------------------------------------------------------
ALTER TABLE public.usuarios ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_usuarios ON public.usuarios;
CREATE POLICY public_auth_all_usuarios ON public.usuarios FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

ALTER TABLE public.usuario_permissoes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS public_auth_all_usuario_permissoes ON public.usuario_permissoes;
CREATE POLICY public_auth_all_usuario_permissoes ON public.usuario_permissoes FOR ALL TO authenticated
  USING (true) WITH CHECK (true);
