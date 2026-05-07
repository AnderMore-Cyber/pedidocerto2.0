-- Postgres Changes (Realtime) para o SisLiminar.
-- O app inscreve mudanças nessas tabelas para atualizar o cache em memória.
--
-- Idempotente: se alguma já estiver em `supabase_realtime` (erro 42710), não tenta de novo.

do $body$
declare
  t text;
  tabelas text[] := array[
    'liminares',
    'liminar_alertas',
    'liminar_pacientes_lnk'
  ];
begin
  foreach t in array tabelas
  loop
    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = t
    ) then
      execute format(
        'alter publication supabase_realtime add table public.%I',
        t
      );
    end if;
  end loop;
end;
$body$;
