-- Campo 5W2H "quanto" como valor monetário (soma no projeto).
-- Migra texto legado (ex.: "R$ 1.234,56") quando a coluna ainda for texto.

CREATE OR REPLACE FUNCTION public.gp_legacy_quanto_to_numeric(v text)
RETURNS NUMERIC(15,2)
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
  x text;
BEGIN
  IF v IS NULL THEN RETURN NULL; END IF;
  x := btrim(v);
  IF x = '' THEN RETURN NULL; END IF;

  IF x ~ '^-?[0-9]+(\.[0-9]+)?$' THEN
    RETURN round(x::numeric, 2);
  END IF;

  x := regexp_replace(x, 'R\$', '', 'gi');
  x := regexp_replace(x, '\s', '', 'g');
  IF x = '' THEN RETURN NULL; END IF;

  IF x LIKE '%,%' THEN
    x := replace(replace(x, '.', ''), ',', '.');
  END IF;

  RETURN round(x::numeric, 2);
EXCEPTION
  WHEN OTHERS THEN
    RETURN NULL;
END;
$$;

DO $$
DECLARE
  t text;
BEGIN
  SELECT c.data_type INTO t
  FROM information_schema.columns c
  WHERE c.table_schema = 'public'
    AND c.table_name = 'tasks'
    AND c.column_name = 'quanto';

  IF t IS NULL THEN
    NULL;
  ELSIF t = 'text' OR t = 'character varying' THEN
    EXECUTE $q$
      ALTER TABLE public.tasks
        ALTER COLUMN quanto TYPE NUMERIC(15,2)
        USING (
          CASE
            WHEN quanto IS NULL OR btrim(quanto::text) = '' THEN NULL
            ELSE public.gp_legacy_quanto_to_numeric(quanto::text)
          END
        )
    $q$;
  END IF;
END $$;

DROP FUNCTION IF EXISTS public.gp_legacy_quanto_to_numeric(text);

COMMENT ON COLUMN public.tasks.quanto IS '5W2H: valor em R$ (opcional); somado no total do projeto';
