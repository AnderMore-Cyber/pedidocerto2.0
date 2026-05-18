-- Estrutura opcional de subpastas (dois níveis) por setor de referência da pasta,
-- com vínculos de assessores e responsáveis por folha. Consumido pelo app SisLiminar.

alter table public.liminar_setores
  add column if not exists subpastas_json jsonb not null default '{}'::jsonb;

comment on column public.liminar_setores.subpastas_json is
  'Árvores opcionais assessoramento/setor: {"assessoramento":[{"id","titulo","filhos":[{"id","titulo","assessores_pasta_usuario_ids"}]}],"setor":[...]}';
