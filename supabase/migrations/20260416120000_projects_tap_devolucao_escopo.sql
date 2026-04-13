-- TAP: escopo em duas frentes, histórico de solicitações na devolução, marcação de itens do plano incluídos pela Alta Gestão.

alter table public.projects
  add column if not exists escopo_inclui text,
  add column if not exists escopo_exclui text,
  add column if not exists tap_solicitacoes_alta_gestao jsonb not null default '[]'::jsonb;

alter table public.project_areas
  add column if not exists incluido_alta_gestao boolean not null default false;

alter table public.project_demands
  add column if not exists incluido_alta_gestao boolean not null default false;

alter table public.tasks
  add column if not exists incluido_alta_gestao boolean not null default false;

comment on column public.projects.escopo_inclui is 'Escopo TAP: o que será incluído no projeto.';
comment on column public.projects.escopo_exclui is 'Escopo TAP: o que ficará fora do projeto.';
comment on column public.projects.tap_solicitacoes_alta_gestao is 'Histórico JSON de solicitações de mudança ao devolver TAP (Alta Gestão).';
comment on column public.project_areas.incluido_alta_gestao is 'Etapa incluída pelo fluxo de devolução/solicitação da Alta Gestão.';
comment on column public.project_demands.incluido_alta_gestao is 'Entrega incluída pela Alta Gestão na devolução.';
comment on column public.tasks.incluido_alta_gestao is 'Tarefa incluída pela Alta Gestão na devolução.';
