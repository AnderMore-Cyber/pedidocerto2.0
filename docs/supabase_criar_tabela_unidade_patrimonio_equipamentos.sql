  -- Patrimônio de equipamentos (manual + importação LISTA ACOMPANHAMENTO).
  -- Execute UMA VEZ no Supabase (SQL Editor), após existirem: unidades_hospitalares e renem_equipamentos.
  --
  -- Se você já criou a tabela pela versão antiga (só marca/série), rode em seguida:
  --   supabase_alter_unidade_patrimonio_import.sql
  -- (ou apague a tabela antiga e rode só este arquivo do zero.)

  create table if not exists unidade_patrimonio_equipamentos (
    id uuid primary key default gen_random_uuid(),
    unidade_id uuid references unidades_hospitalares(id) on delete cascade,
    cod_item_renem text,
    equipamento_nome text,
    marca text,
    numero_serie text,
    equipamento_texto_origem text,
    compatibilidade_percentual numeric(5,2),
    localizacao_sigla text,
    destino_cnes text,
    import_batch_id uuid,
    origem text default 'manual',
    created_at timestamptz default now()
  );

  create index if not exists idx_unidade_patrimonio_unidade on unidade_patrimonio_equipamentos(unidade_id);
  create index if not exists idx_unidade_patrimonio_cod_renem on unidade_patrimonio_equipamentos(cod_item_renem);
  create index if not exists idx_unidade_patrimonio_sigla on unidade_patrimonio_equipamentos(localizacao_sigla);
  create index if not exists idx_unidade_patrimonio_destino_cnes on unidade_patrimonio_equipamentos(destino_cnes);
  create index if not exists idx_unidade_patrimonio_import_batch on unidade_patrimonio_equipamentos(import_batch_id);

  comment on table unidade_patrimonio_equipamentos is 'Patrimônio por unidade: RENEM, importação LISTA ACOMPANHAMENTO, compatibilidade % e CNES destino.';
  comment on column unidade_patrimonio_equipamentos.equipamento_texto_origem is 'Texto original da coluna EQUIPAMENTO na importação.';
  comment on column unidade_patrimonio_equipamentos.compatibilidade_percentual is 'Compatibilidade com item RENEM (0–100).';
  comment on column unidade_patrimonio_equipamentos.localizacao_sigla is 'SIGLA da unidade (coluna LOCALIZAÇÃO ATUAL).';
  comment on column unidade_patrimonio_equipamentos.destino_cnes is 'CNES destino (coluna DESTINO).';
  comment on column unidade_patrimonio_equipamentos.origem is 'manual | importacao_lista';
