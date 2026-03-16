-- Cadastro de salas por bloco hospitalar (mapeamento completo: gases, áreas mínimas, exigências).
-- Execute após supabase_criar_tabela_blocos_hospitalares.sql

create table if not exists salas_hospitalares (
  id text primary key,
  id_bloco text not null references blocos_hospitalares(id) on delete restrict,
  nome_sala text not null,
  tipo_risco text,
  dependencia_direta text,
  area_min_m2 text,
  gases_medicinais text,
  exigencia_sanitaria text,
  fonte_normativa text
);

create index if not exists idx_salas_hospitalares_id_bloco on salas_hospitalares(id_bloco);
create index if not exists idx_salas_hospitalares_tipo_risco on salas_hospitalares(tipo_risco);

comment on table salas_hospitalares is 'Salas por bloco: requisitos de gases, áreas mínimas e exigências sanitárias.';
