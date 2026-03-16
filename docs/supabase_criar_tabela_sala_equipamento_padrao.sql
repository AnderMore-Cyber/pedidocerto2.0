-- Padrão de equipamentos por tipo de sala (RENEM). Define se quantidade é fixa ou por leito.
-- Execute após salas_hospitalares e renem_equipamentos existirem.

create table if not exists sala_equipamento_padrao (
  id uuid primary key default gen_random_uuid(),
  id_sala text not null references salas_hospitalares(id) on delete cascade,
  cod_item_renem text not null,
  tipo_quantidade text not null check (tipo_quantidade in ('fixo', 'por_leito')),
  quantidade numeric not null default 1 check (quantidade > 0),
  unique(id_sala, cod_item_renem)
);

create index if not exists idx_sala_equipamento_padrao_id_sala on sala_equipamento_padrao(id_sala);
comment on table sala_equipamento_padrao is 'Equipamentos padronizados por tipo de sala (RENEM); fixo ou por leito para cálculo ao registrar sala na unidade.';
