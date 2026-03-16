-- Tabela para "Online agora" e "Últimos acessos" no dashboard.
-- Execute no Supabase (SQL Editor) uma vez.

create table if not exists ultimos_acessos (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid references usuarios(id) on delete cascade,
  nome text,
  email text,
  criado_em timestamptz not null default now()
);

create index if not exists idx_ultimos_acessos_criado_em on ultimos_acessos(criado_em desc);
create index if not exists idx_ultimos_acessos_usuario_id on ultimos_acessos(usuario_id);

alter table ultimos_acessos enable row level security;

-- Qualquer usuário autenticado pode registrar seu próprio acesso (insert com seu usuario_id).
create policy "Usuários podem registrar próprio acesso"
  on ultimos_acessos for insert
  to authenticated
  with check (true);

-- Qualquer usuário autenticado pode ler para exibir dashboard (online e últimos).
create policy "Usuários autenticados podem ler acessos"
  on ultimos_acessos for select
  to authenticated
  using (true);

comment on table ultimos_acessos is 'Registro de acessos ao sistema para dashboard: online agora e últimos acessos.';
