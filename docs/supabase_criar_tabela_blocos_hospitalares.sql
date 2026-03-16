-- Cadastro Mestre de Blocos Hospitalares (consolidação final).
-- Execute no Supabase (SQL Editor) uma vez. Depois importe os dados do CSV.
-- CSV: docs/Cadastro_Mestre_Blocos_Hospitalares.csv (separador ;)

create table if not exists blocos_hospitalares (
  id text primary key,
  nome_bloco text not null,
  classificacao text,
  tipo_risco text,
  complexidade text,
  porte_sugerido text,
  qde_leitos_min text,
  blocos_dependentes text,
  descricao_tecnica text,
  motivo_inclusao text,
  especialidades_indicadas text,
  fonte_normativa text,
  acesso_restrito text,
  climatizacao_especial text,
  gases_medicinais text
);

create index if not exists idx_blocos_hospitalares_classificacao on blocos_hospitalares(classificacao);
create index if not exists idx_blocos_hospitalares_complexidade on blocos_hospitalares(complexidade);
create index if not exists idx_blocos_hospitalares_tipo_risco on blocos_hospitalares(tipo_risco);

comment on table blocos_hospitalares is 'Cadastro mestre dos blocos hospitalares: interdependência, risco, complexidade, porte e fontes normativas.';
