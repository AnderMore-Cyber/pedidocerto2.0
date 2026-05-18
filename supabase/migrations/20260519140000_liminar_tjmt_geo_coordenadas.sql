-- Coordenadas para mapas (Looker Studio): sede da comarca e ponto da vara.
-- No Looker: use `liminares_com_geo` com map_latitude + map_longitude como Latitude/Longitude
-- geográficos — não use a dimensão comarca como localização (homónimos fora de MT).

ALTER TABLE public.liminar_comarcas_tjmt
  ADD COLUMN IF NOT EXISTS latitude double precision,
  ADD COLUMN IF NOT EXISTS longitude double precision;

COMMENT ON COLUMN public.liminar_comarcas_tjmt.latitude IS
  'Latitude WGS84 (graus decimais); centro da comarca para mapa quando a vara não tem coordenadas.';
COMMENT ON COLUMN public.liminar_comarcas_tjmt.longitude IS
  'Longitude WGS84 (graus decimais); centro da comarca para mapa quando a vara não tem coordenadas.';

ALTER TABLE public.liminar_varas_tjmt
  ADD COLUMN IF NOT EXISTS latitude double precision,
  ADD COLUMN IF NOT EXISTS longitude double precision;

COMMENT ON COLUMN public.liminar_varas_tjmt.latitude IS
  'Latitude WGS84 do endereço da vara; tem prioridade sobre a comarca em map_latitude.';
COMMENT ON COLUMN public.liminar_varas_tjmt.longitude IS
  'Longitude WGS84 do endereço da vara; tem prioridade sobre a comarca em map_longitude.';

-- Junta liminar ↔ TJMT pelo código «NN» em «NN - Nome» (tolera espaços no hífen).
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
  'Liminares + TJMT para mapas. Looker: map_latitude + map_longitude; geocódigo texto: '
  'map_localidade_texto_completo ou map_geocode_place_text («Cidade, Mato Grosso, Brasil»), '
  'ou map_localidade_cidade/estado/pais. Evitar só nome da comarca. tjmt_comarca_codigo: depuração.';

GRANT SELECT ON public.liminares_com_geo TO authenticated;
GRANT SELECT ON public.liminares_com_geo TO service_role;

-- Sedes das comarcas (WGS84), alinhado a `kComarcasTjmtCoordenadas` no app (códigos 81–85 sem ponto).
UPDATE public.liminar_comarcas_tjmt AS c
SET
  latitude = v.lat,
  longitude = v.lng
FROM (
  VALUES
    (1, -15.5961::double precision, -56.0967::double precision),
    (2, -16.4708, -54.6356),
    (3, -11.8604, -55.5091),
    (4, -15.6458, -56.1322),
    (5, -9.86674, -56.0867),
    (6, -15.8804, -52.264),
    (7, -16.0724, -57.6889),
    (8, -14.4085, -56.4419),
    (9, -13.0588, -55.9042),
    (10, -15.3500, -54.3000),
    (11, -12.5425, -55.7211),
    (12, -14.6229, -57.4933),
    (13, -14.051, -52.1601),
    (14, -17.3153, -53.2181),
    (15, -15.0702, -57.1878),
    (16, -13.6690, -57.8900),
    (17, -13.5500, -52.2700),
    (18, -15.4600, -55.7500),
    (19, -11.3200, -55.4600),
    (20, -14.2300, -59.7800),
    (21, -15.9600, -54.9600),
    (22, -11.2500, -57.5200),
    (23, -11.3700, -58.4200),
    (24, -15.5800, -58.0000),
    (25, -13.8300, -56.0800),
    (26, -14.6700, -52.3500),
    (27, -14.4800, -54.2400),
    (28, -10.3200, -55.4600),
    (29, -15.8500, -59.4500),
    (30, -11.8700, -51.6300),
    (31, -15.8300, -54.4000),
    (32, -13.3600, -56.7200),
    (33, -10.0100, -51.1200),
    (34, -16.9462, -53.5272),
    (35, -17.8241, -53.2792),
    (36, -9.53981, -57.4587),
    (37, -15.4641, -58.3425),
    (38, -14.4472, -56.8437),
    (39, -10.1723, -59.4568),
    (40, -12.0000, -57.9600),
    (41, -14.5300, -52.5500),
    (42, -15.5500, -55.1700),
    (43, -11.5100, -55.3400),
    (44, -9.3800, -59.0000),
    (45, -9.8400, -58.1200),
    (46, -15.0000, -54.0000),
    (47, -12.3800, -55.0000),
    (48, -9.9800, -54.9100),
    (49, -16.3500, -53.7800),
    (50, -11.0600, -55.2800),
    (51, -17.2000, -54.8600),
    (52, -15.3400, -58.8700),
    (53, -16.0500, -54.8800),
    (54, -11.0000, -54.4000),
    (55, -10.1800, -55.3400),
    (56, -14.7200, -56.3300),
    (57, -14.4500, -56.8000),
    (58, -11.0200, -55.8300),
    (59, -10.0000, -55.0000),
    (60, -12.9800, -55.0000),
    (61, -14.9000, -53.0000),
    (62, -9.6700, -56.4800),
    (63, -16.6200, -54.4700),
    (64, -16.2600, -56.6200),
    (65, -11.5300, -57.4100),
    (66, -15.8600, -59.0600),
    (67, -12.6000, -52.2000),
    (68, -12.6400, -51.9900),
    (69, -15.0000, -58.0000),
    (70, -14.8400, -56.4200),
    (71, -15.8600, -56.0700),
    (72, -11.6400, -51.7300),
    (73, -15.6300, -58.4800),
    (74, -12.9892, -58.7645),
    (75, -11.3007, -56.8312),
    (76, -12.695, -56.5178),
    (77, -10.517, -55.231),
    (78, -12.3017, -55.3045),
    (79, -15.0068, -59.9504),
    (80, -10.6400, -51.5700)
) AS v(codigo, lat, lng)
WHERE c.codigo = v.codigo;
