-- =============================================================================
-- Tabelas CNES (DADOS CNES.xlsx)
-- Local: supabase/scripts/ (não é migration com timestamp — não roda em `supabase db push`).
-- Executar no Supabase: SQL Editor → New query → colar e Run.
-- Permite sobrescrever: ao enviar novo XLSX pela Área de Administradores,
-- as tabelas são esvaziadas (truncate) e preenchidas com os dados do arquivo.
-- =============================================================================

-- Remove tabelas e função antigas para recriar com a estrutura correta.
-- (Se as tabelas foram criadas antes com outro esquema, isso evita o erro "column codigo_cnes does not exist".)
DROP FUNCTION IF EXISTS truncate_cnes_tabelas();
DROP TABLE IF EXISTS cnes_servicoclassificacao_novo CASCADE;
DROP TABLE IF EXISTS cnes_equipesatencaobasica_novo CASCADE;
DROP TABLE IF EXISTS cnes_equipamentos_novo CASCADE;
DROP TABLE IF EXISTS cnes_estabelecimentos_novo CASCADE;
DROP TABLE IF EXISTS cnes_leitos CASCADE;

-- 1) CNES_LEITOS (aba CNES_LEITOS)
CREATE TABLE IF NOT EXISTS cnes_leitos (
  id BIGSERIAL PRIMARY KEY,
  ano TEXT,
  mes TEXT,
  codigo_cnes TEXT,
  estabelecimento_nome TEXT,
  estabelecimento_municipio_codigo TEXT,
  estabelecimento_municipio_nome TEXT,
  estabelecimento_regional TEXT,
  estabelecimento_macrorregiao TEXT,
  estabelecimento_microrregiao TEXT,
  tipo_unidade TEXT,
  esfera_administrativa TEXT,
  atividade TEXT,
  natureza TEXT,
  tipo_leito TEXT,
  especialidade TEXT,
  especialidade2 TEXT,
  qtd_existente TEXT,
  qtd_sus TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cnes_leitos_codigo_cnes ON cnes_leitos(codigo_cnes);
CREATE INDEX IF NOT EXISTS idx_cnes_leitos_ano_mes ON cnes_leitos(ano, mes);

-- 2) CNES_ESTABELECIMENTOS_NOVO (aba CNES_ESTABELECIMENTOS_NOVO)
CREATE TABLE IF NOT EXISTS cnes_estabelecimentos_novo (
  id BIGSERIAL PRIMARY KEY,
  ano TEXT,
  codigo_cnes TEXT,
  codigo_cnes2 TEXT,
  estabelecimento_nome TEXT,
  estabelecimento_municipio_codigo TEXT,
  estabelecimento_municipio_nome TEXT,
  estabelecimento_regional TEXT,
  estabelecimento_macrorregiao TEXT,
  estabelecimento_microrregiao TEXT,
  vinculo_sus TEXT,
  tipo_gestao TEXT,
  esfera_administrativa TEXT,
  atividade TEXT,
  natureza TEXT,
  clientela TEXT,
  tipo_unidade TEXT,
  turno_atendimento TEXT,
  nivel_hierarquia TEXT,
  tipo_prestador TEXT,
  cpf_cnpj TEXT,
  razao_social TEXT,
  endereco TEXT,
  numero TEXT,
  complemento TEXT,
  bairro TEXT,
  cep TEXT,
  telefone TEXT,
  fax TEXT,
  email TEXT,
  alvara_numero TEXT,
  alvara_data_expedicao TEXT,
  atendimento_prestado_internacao_sus TEXT,
  atendimento_prestado_internacao_particular TEXT,
  atendimento_prestado_internacao_seguro_proprio TEXT,
  atendimento_prestado_internacao_seguro_terceiros TEXT,
  atendimento_prestado_ambulatorio_sus TEXT,
  atendimento_prestado_ambulatorio_particular TEXT,
  atendimento_prestado_ambulatorio_seguro_proprio TEXT,
  atendimento_prestado_ambulatorio_seguro_terceiros TEXT,
  atendimento_prestado_sadt_sus TEXT,
  atendimento_prestado_sadt_particular TEXT,
  atendimento_prestado_sadt_seguro_proprio TEXT,
  atendimento_prestado_sadt_seguro_terceiros TEXT,
  atendimento_prestado_urgencia_sus TEXT,
  atendimento_prestado_urgencia_particular TEXT,
  atendimento_prestado_urgencia_seguro_proprio TEXT,
  atendimento_prestado_urgencia_seguro_terceiros TEXT,
  atendimento_prestado_outros_sus TEXT,
  atendimento_prestado_outros_particular TEXT,
  atendimento_prestado_outros_seguro_proprio TEXT,
  atendimento_prestado_outros_seguro_terceiros TEXT,
  atendimento_prestado_vigilancia_sus TEXT,
  atendimento_prestado_vigilancia_particular TEXT,
  atendimento_prestado_vigilancia_seguro_proprio TEXT,
  atendimento_prestado_vigilancia_seguro_terceiros TEXT,
  atendimento_prestado_regulacao_sus TEXT,
  atendimento_prestado_regulacao_particular TEXT,
  atendimento_prestado_regulacao_seguro_proprio TEXT,
  atendimento_prestado_regulacao_seguro_terceiros TEXT,
  situacao_unidade TEXT,
  data_inclusao TEXT,
  data_exclusao TEXT,
  unidade_sentinela_pactuada_saude_trabalhador TEXT,
  qtd_estabelecimento TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cnes_estab_codigo_cnes ON cnes_estabelecimentos_novo(codigo_cnes);

-- 3) CNES_EQUIPAMENTOS_NOVO (aba CNES_EQUIPAMENTOS_NOVO)
CREATE TABLE IF NOT EXISTS cnes_equipamentos_novo (
  id BIGSERIAL PRIMARY KEY,
  ano TEXT,
  codigo_cnes TEXT,
  estabelecimento_nome TEXT,
  estabelecimento_municipio_codigo TEXT,
  estabelecimento_municipio_nome TEXT,
  estabelecimento_regional TEXT,
  estabelecimento_macrorregiao TEXT,
  estabelecimento_microrregiao TEXT,
  tipo_unidade TEXT,
  esfera_administrativa TEXT,
  equipamento_grupo TEXT,
  equipamento_tipo TEXT,
  indicado_sus TEXT,
  qtd_existente TEXT,
  qtd_uso TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cnes_equip_codigo_cnes ON cnes_equipamentos_novo(codigo_cnes);

-- 4) CNES_EQUIPESATENCAOBASICA_NOVO (aba CNES_EQUIPESATENCAOBASICA_NOVO)
CREATE TABLE IF NOT EXISTS cnes_equipesatencaobasica_novo (
  id BIGSERIAL PRIMARY KEY,
  ano TEXT,
  codigo_cnes TEXT,
  estabelecimento_nome TEXT,
  estabelecimento_municipio_codigo TEXT,
  estabelecimento_municipio_nome TEXT,
  estabelecimento_regional TEXT,
  estabelecimento_macrorregiao TEXT,
  estabelecimento_microrregiao TEXT,
  tipo_unidade TEXT,
  esfera_administrativa TEXT,
  equipe_tipo_codigo TEXT,
  equipe_tipo TEXT,
  equipe_nome TEXT,
  area_nome TEXT,
  segmento_nome TEXT,
  segmento_tipo TEXT,
  equipe_atende_populacao_assistida_quilombolas TEXT,
  equipe_atende_populacao_assistida_assentados TEXT,
  equipe_atende_populacao_assistida_geral TEXT,
  equipe_atende_populacao_assistida_escola TEXT,
  equipe_atende_populacao_assistida_indigena TEXT,
  equipe_atende_populacao_assistida_pronasci TEXT,
  equipe_data_ativacao TEXT,
  equipe_data_desativacao TEXT,
  equipe_motivo_desativacao TEXT,
  equipe_tipo_desativacao TEXT,
  qtd_equipes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cnes_equipes_codigo_cnes ON cnes_equipesatencaobasica_novo(codigo_cnes);

-- 5) CNES_SERVICOCLASSIFICACAO_NOVO (aba CNES_SERVICOCLASSIFICACAO_NOVO)
-- Nota: no arquivo a coluna é "CodigoCNES"; normalizada para codigo_cnes
CREATE TABLE IF NOT EXISTS cnes_servicoclassificacao_novo (
  id BIGSERIAL PRIMARY KEY,
  ano TEXT,
  codigo_cnes TEXT,
  estabelecimento_nome TEXT,
  estabelecimento_municipio_codigo TEXT,
  estabelecimento_municipio_nome TEXT,
  estabelecimento_regional TEXT,
  estabelecimento_macrorregiao TEXT,
  estabelecimento_microrregiao TEXT,
  tipo_unidade TEXT,
  esfera_administrativa TEXT,
  servico_nome TEXT,
  classificacao_nome TEXT,
  classificacao_tipo TEXT,
  ambulatorial_sus TEXT,
  ambulatorial_nao_sus TEXT,
  hospitalar_sus TEXT,
  hospitalar_nao_sus TEXT,
  qtd_servico_classificacao TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cnes_serv_codigo_cnes ON cnes_servicoclassificacao_novo(codigo_cnes);

-- =============================================================================
-- RLS (opcional): permitir apenas service_role ou usuários admin nas tabelas CNES
-- Se quiser que apenas o backend (service) e admins leiam/escrevam, ajuste as políticas.
-- =============================================================================
ALTER TABLE cnes_leitos ENABLE ROW LEVEL SECURITY;
ALTER TABLE cnes_estabelecimentos_novo ENABLE ROW LEVEL SECURITY;
ALTER TABLE cnes_equipamentos_novo ENABLE ROW LEVEL SECURITY;
ALTER TABLE cnes_equipesatencaobasica_novo ENABLE ROW LEVEL SECURITY;
ALTER TABLE cnes_servicoclassificacao_novo ENABLE ROW LEVEL SECURITY;

-- Política: permitir tudo para authenticated (o app usa anon + RLS pode ser refinado depois)
CREATE POLICY "cnes_leitos_all" ON cnes_leitos FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "cnes_estabelecimentos_novo_all" ON cnes_estabelecimentos_novo FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "cnes_equipamentos_novo_all" ON cnes_equipamentos_novo FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "cnes_equipesatencaobasica_novo_all" ON cnes_equipesatencaobasica_novo FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "cnes_servicoclassificacao_novo_all" ON cnes_servicoclassificacao_novo FOR ALL USING (true) WITH CHECK (true);

-- =============================================================================
-- Função para esvaziar as tabelas CNES antes de nova carga (sobrescrever).
-- Chamada pelo app: supabase.rpc('truncate_cnes_tabelas')
-- =============================================================================
CREATE OR REPLACE FUNCTION truncate_cnes_tabelas()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  TRUNCATE cnes_leitos, cnes_estabelecimentos_novo, cnes_equipamentos_novo,
            cnes_equipesatencaobasica_novo, cnes_servicoclassificacao_novo
  RESTART IDENTITY CASCADE;
END;
$$;

-- Permissão para o app chamar a função (anon/authenticated)
GRANT EXECUTE ON FUNCTION truncate_cnes_tabelas() TO anon;
GRANT EXECUTE ON FUNCTION truncate_cnes_tabelas() TO authenticated;
GRANT EXECUTE ON FUNCTION truncate_cnes_tabelas() TO service_role;
