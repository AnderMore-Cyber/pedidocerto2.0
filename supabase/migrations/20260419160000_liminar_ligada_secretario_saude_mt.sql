-- Prioridade institucional máxima: liminar com ligação direta ao Secretário de Saúde de MT.
alter table public.liminares
  add column if not exists ligada_secretario_saude_mt boolean not null default false;

comment on column public.liminares.ligada_secretario_saude_mt is
  'Se true, a liminar é tratada como prioridade máxima (ligação direta ao Secretário de Saúde de MT).';
