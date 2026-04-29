-- Se aparecer erro "column categoria_registro does not exist", execute antes
-- a migração completa em:
--   supabase/migrations/20260429153000_liminar_preliminar_multi_pacientes.sql
-- ou rode o bloco abaixo (idempotente) e depois o UPDATE final.

-- 1) Coluna + constraint (igual à migração; seguro repetir com IF NOT EXISTS)
ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS categoria_registro TEXT NOT NULL DEFAULT 'LIMINAR';

ALTER TABLE public.liminares DROP CONSTRAINT IF EXISTS liminares_categoria_registro_chk;
ALTER TABLE public.liminares
  ADD CONSTRAINT liminares_categoria_registro_chk
  CHECK (categoria_registro IN ('LIMINAR','PRELIMINAR'));

-- 2) Todos os registros existentes como liminar plena (categoria explícita)
UPDATE public.liminares
SET categoria_registro = 'LIMINAR'
WHERE categoria_registro IS DISTINCT FROM 'LIMINAR';
