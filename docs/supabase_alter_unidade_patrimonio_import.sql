-- ATENÇÃO: use este arquivo SOMENTE se a tabela unidade_patrimonio_equipamentos
-- JÁ EXISTIR numa versão antiga (sem colunas de importação).
--
-- Instalação nova: rode APENAS:
--   supabase_criar_tabela_unidade_patrimonio_equipamentos.sql
-- (ele já cria a tabela completa — não precisa deste ALTER.)
--
-- Migração de tabela antiga para o esquema com importação:

alter table unidade_patrimonio_equipamentos
  add column if not exists equipamento_texto_origem text,
  add column if not exists compatibilidade_percentual numeric(5,2),
  add column if not exists localizacao_sigla text,
  add column if not exists destino_cnes text,
  add column if not exists import_batch_id uuid,
  add column if not exists origem text default 'manual';

alter table unidade_patrimonio_equipamentos
  alter column cod_item_renem drop not null;

comment on column unidade_patrimonio_equipamentos.equipamento_texto_origem is 'Texto original da coluna EQUIPAMENTO na importação.';
comment on column unidade_patrimonio_equipamentos.compatibilidade_percentual is 'Compatibilidade com item RENEM (0–100).';
comment on column unidade_patrimonio_equipamentos.localizacao_sigla is 'SIGLA da unidade (coluna LOCALIZAÇÃO ATUAL).';
comment on column unidade_patrimonio_equipamentos.destino_cnes is 'CNES destino (coluna DESTINO).';
comment on column unidade_patrimonio_equipamentos.origem is 'manual | importacao_lista';

alter table unidade_patrimonio_equipamentos
  alter column unidade_id drop not null;

create index if not exists idx_unidade_patrimonio_sigla on unidade_patrimonio_equipamentos(localizacao_sigla);
create index if not exists idx_unidade_patrimonio_destino_cnes on unidade_patrimonio_equipamentos(destino_cnes);
create index if not exists idx_unidade_patrimonio_import_batch on unidade_patrimonio_equipamentos(import_batch_id);
