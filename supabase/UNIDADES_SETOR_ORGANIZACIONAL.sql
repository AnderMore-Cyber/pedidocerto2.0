-- Vínculo organizacional opcional: unidade hospitalar pode referenciar um setor
-- (filho de adjunta ou de outra unidade) sob a mesma secretaria.
-- Execute no Supabase após a base de unidade/lotação existir.

alter table public.unidades_hospitalares
  add column if not exists setor_organizacional_id uuid
    references public.setores(id) on delete set null;

create index if not exists idx_unidades_hospitalares_setor_org
  on public.unidades_hospitalares(setor_organizacional_id);

comment on column public.unidades_hospitalares.setor_organizacional_id is
  'Opcional: setor (sob adjunta ou unidade da mesma secretaria) para vínculo organizacional.';
