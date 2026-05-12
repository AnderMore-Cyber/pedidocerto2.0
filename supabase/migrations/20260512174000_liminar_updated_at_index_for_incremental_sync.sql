-- SisLiminar: acelera sincronizacao incremental por updated_at no cliente.
-- Consulta alvo:
--   SELECT * FROM public.liminares
--   WHERE updated_at >= :cursor
--   ORDER BY updated_at, id
--   LIMIT ...

CREATE INDEX IF NOT EXISTS idx_liminares_updated_at_id
  ON public.liminares (updated_at DESC, id);

