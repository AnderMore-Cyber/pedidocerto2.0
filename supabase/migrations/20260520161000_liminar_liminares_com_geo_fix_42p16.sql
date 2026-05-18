-- Corrige erro 42P16 ao alterar liminares_com_geo com CREATE OR REPLACE VIEW (ordem/nomes
-- de colunas incompatíveis com a view já existente). Idempotente.
--
-- Se já aplicou uma versão antiga de 20260520160000 via SQL manual que falhou ou ficou
-- inconsistente, esta migração recria a view com o esquema definitivo.

DROP VIEW IF EXISTS public.liminares_com_geo;

CREATE VIEW public.liminares_com_geo
WITH (security_invoker = true) AS
SELECT
  l.*,
  c.latitude AS tjmt_comarca_latitude,
  c.longitude AS tjmt_comarca_longitude,
  v.latitude AS tjmt_vara_latitude,
  v.longitude AS tjmt_vara_longitude,
  COALESCE(v.latitude, c.latitude) AS map_latitude,
  COALESCE(v.longitude, c.longitude) AS map_longitude,
  trim(both FROM concat_ws(
    ', ',
    nullif(trim(both FROM v.endereco), ''),
    nullif(trim(both FROM v.cidade_uf_cep), '')
  )) AS tjmt_vara_endereco_completo,
  CASE
    WHEN trim(both FROM l.comarca) ~ '^[0-9]+\s*-\s*.+'
    THEN trim(both FROM substring(
      trim(both FROM l.comarca) FROM '^[0-9]+\s*-\s*(.+)$'
    ))
    ELSE NULL
  END AS tjmt_comarca_nome_sem_codigo,
  CASE
    WHEN c.id IS NOT NULL
    THEN concat_ws(', ', trim(both FROM c.nome), 'Mato Grosso', 'Brasil')
    WHEN trim(both FROM l.comarca) ~ '^[0-9]+\s*-\s*.+'
    THEN concat_ws(', ',
      trim(both FROM substring(
        trim(both FROM l.comarca) FROM '^[0-9]+\s*-\s*(.+)$'
      )),
      'Mato Grosso',
      'Brasil')
    ELSE NULL
  END AS map_geocode_place_text,
  CASE
    WHEN trim(both FROM concat_ws(
      ', ',
      nullif(trim(both FROM v.endereco), ''),
      nullif(trim(both FROM v.cidade_uf_cep), '')
    )) <> ''
    THEN trim(both FROM concat_ws(
      ', ',
      nullif(trim(both FROM v.endereco), ''),
      nullif(trim(both FROM v.cidade_uf_cep), ''),
      'Brasil'
    ))
    ELSE NULL
  END AS map_geocode_vara_endereco_text,
  c.codigo AS tjmt_comarca_codigo,
  CASE
    WHEN c.id IS NOT NULL THEN trim(both FROM c.nome)
    WHEN trim(both FROM l.comarca) ~ '^[0-9]+\s*-\s*.+'
    THEN trim(both FROM substring(
      trim(both FROM l.comarca) FROM '^[0-9]+\s*-\s*(.+)$'
    ))
    ELSE NULL
  END AS map_localidade_cidade,
  CASE
    WHEN c.id IS NOT NULL OR trim(both FROM l.comarca) ~ '^[0-9]+\s*-\s*.+'
    THEN 'Mato Grosso'::text
    ELSE NULL
  END AS map_localidade_estado,
  CASE
    WHEN c.id IS NOT NULL OR trim(both FROM l.comarca) ~ '^[0-9]+\s*-\s*.+'
    THEN 'Brasil'::text
    ELSE NULL
  END AS map_localidade_pais,
  CASE
    WHEN c.id IS NOT NULL
    THEN concat_ws(', ', trim(both FROM c.nome), 'Mato Grosso', 'Brasil')
    WHEN trim(both FROM l.comarca) ~ '^[0-9]+\s*-\s*.+'
    THEN concat_ws(', ',
      trim(both FROM substring(
        trim(both FROM l.comarca) FROM '^[0-9]+\s*-\s*(.+)$'
      )),
      'Mato Grosso',
      'Brasil')
    ELSE NULL
  END AS map_localidade_texto_completo
FROM public.liminares l
LEFT JOIN public.liminar_comarcas_tjmt c
  ON (
    CASE
      WHEN btrim(l.comarca::text) ~ '^[0-9]+\s*-\s*.+'
      THEN NULLIF(substring(btrim(l.comarca::text) from '^([0-9]+)'), '')::integer
      ELSE NULL
    END
  ) = c.codigo
LEFT JOIN public.liminar_varas_tjmt v
  ON v.comarca_id = c.id
 AND trim(both FROM l.vara) = trim(both FROM v.nome);

COMMENT ON VIEW public.liminares_com_geo IS
  'Liminares + TJMT para mapas. Looker: preferir map_latitude + map_longitude (WGS84). '
  'Geocódigo por nome: map_localidade_texto_completo ou map_geocode_place_text '
  '("Cidade, Mato Grosso, Brasil"), ou dimensões map_localidade_cidade/estado/pais. '
  'Evitar só o nome da comarca (homónimos). Opcional: map_geocode_vara_endereco_text; '
  'tjmt_comarca_codigo para depuração. Data range: registrado_em ou outro campo data.';

GRANT SELECT ON public.liminares_com_geo TO authenticated;
GRANT SELECT ON public.liminares_com_geo TO service_role;
