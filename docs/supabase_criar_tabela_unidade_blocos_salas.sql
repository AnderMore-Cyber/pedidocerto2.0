-- Blocos e salas (instâncias) por unidade hospitalar. Ao adicionar sala informa quantidade de leitos;
-- itens fixos permanecem, por leito multiplicam. Nome da instância: "Nome Sala 01", "02"...
-- Execute após unidades_hospitalares, blocos_hospitalares e salas_hospitalares.

create table if not exists unidade_blocos (
  id uuid primary key default gen_random_uuid(),
  unidade_id uuid not null references unidades_hospitalares(id) on delete cascade,
  bloco_id text not null references blocos_hospitalares(id) on delete restrict,
  ordem int not null default 0,
  unique(unidade_id, bloco_id)
);

create table if not exists unidade_bloco_salas (
  id uuid primary key default gen_random_uuid(),
  unidade_bloco_id uuid not null references unidade_blocos(id) on delete cascade,
  sala_id text not null references salas_hospitalares(id) on delete restrict,
  nome_instancia text not null,
  quantidade_leitos int not null default 0 check (quantidade_leitos >= 0),
  ordem int not null default 0
);

create index if not exists idx_unidade_blocos_unidade on unidade_blocos(unidade_id);
create index if not exists idx_unidade_bloco_salas_unidade_bloco on unidade_bloco_salas(unidade_bloco_id);
comment on table unidade_blocos is 'Blocos existentes em cada unidade hospitalar.';
comment on table unidade_bloco_salas is 'Instâncias de salas por bloco na unidade (ex.: Isolamento UTI 01, 02); quantidade_leitos para cálculo de equipamentos por leito.';
