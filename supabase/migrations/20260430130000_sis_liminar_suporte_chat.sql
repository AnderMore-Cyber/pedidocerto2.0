-- Chat de suporte SisLiminar (texto). Opcional: usar com repositório Supabase no app.
-- Após aplicar, configurar RLS conforme política da instituição.

create table if not exists public.sis_liminar_suporte_mensagens (
  id uuid primary key default gen_random_uuid(),
  criado_em timestamptz not null default now(),
  autor_id uuid references auth.users (id) on delete set null,
  autor_nome text not null,
  autor_matricula text,
  texto text not null,
  eh_resposta_admin boolean not null default false
);

create index if not exists idx_sis_liminar_suporte_criado_em
  on public.sis_liminar_suporte_mensagens (criado_em desc);

alter table public.sis_liminar_suporte_mensagens enable row level security;

-- Ajuste fino: restrinja INSERT/SELECT a perfis admin ou usuários autenticados do módulo.
create policy "sis_liminar_suporte_select_authenticated"
  on public.sis_liminar_suporte_mensagens
  for select
  to authenticated
  using (true);

create policy "sis_liminar_suporte_insert_authenticated"
  on public.sis_liminar_suporte_mensagens
  for insert
  to authenticated
  with check (true);

comment on table public.sis_liminar_suporte_mensagens is
  'Mensagens do chat de suporte ao módulo SisLiminar (histórico textual).';
