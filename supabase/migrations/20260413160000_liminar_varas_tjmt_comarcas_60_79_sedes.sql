-- Varas — comarcas 60 a 79; 81/82/84/85 sede em comarca instalada (dados TJMT).
-- 80 Confresa e 83 Torixoréu: sem endereço próprio no material colado — omitidos.
-- Idempotente: ON CONFLICT DO NOTHING.

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Nova Ubiratã', 1,
   'Av. Tancredo Neves, nº 1.131 - Centro',
   'Nova Ubiratã - MT - 78888-000', '(66) 3579-1227 - (66) 3579-1395', 'nova.ubirata@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 60
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Novo São Joaquim', 1,
   'Rua 31 de Março, 550 - Bairro Jardim das Palmeiras',
   'Novo São Joaquim - MT - 78625-000', '(66) 3479-1355 - (66) 3479-1798', 'novo.saojoaquim@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 61
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Paranaíta', 1,
   'Av. Alceu Rossi, s/nº - Centro',
   'Paranaíta - MT - 78590-100', '(66) 3563-1033 - (66) 3563-1778', 'paranaita.unica@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 62
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Pedra Preta', 1,
   'Rua Oscar Soares, 443 - Centro',
   'Pedra Preta - MT - 78795-000', '(66) 3486-1197 - (66) 3486-1492', 'pedra.preta@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 63
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Poconé', 1,
   'Avenida Dom Aquino, nº 372 - Centro',
   'Poconé - MT - 78175-000', '(65) 3345-1507 - (65) 3345-2022', 'pocone@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 64
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Porto dos Gaúchos', 1,
   'Av. Diamantino, 1.487 - Centro',
   'Porto dos Gaúchos - MT - 78560-000', '(66) 3526-1239 - (66) 3526-1340', 'porto.gauchos@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 65
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Porto Esperidião', 1,
   'Rua Juscelino Kubitschek, 49 - Centro',
   'Porto Esperidião - MT - 78240-000', '(65) 3225-1583 - (65) 3225-1584', 'porto.esperidiao@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 66
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Querência', 1,
   'Av. CD, s/nº - Qda 06 - Lotes 4, 6 e 8 - Setor C',
   'Querência - MT - 78643-000', '(66) 3529-2220 - (66) 3529-2221', 'querencia@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 67
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Ribeirão Cascalheira', 1,
   'Av. Padre João Bosco, s/nº - Praça da Rodoviária',
   'Ribeirão Cascalheira - MT - 78675-000', '(66) 3489-1831 - (66) 3489-1619', 'ribeirao.cascalheira@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 68
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Elon Carvalho', 1,
   'Rua José Silveira Tavares, nº 937 - Centro',
   'Rio Branco - MT - 78275-000', '(65) 3257-1295 - (65) 3257-1365', 'rio.branco@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 69
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Rosário Oeste', 1,
   'Avenida Otávio Costa, s/nº - Centro',
   'Rosário Oeste - MT - 78470-000', '(65) 3356-1533 - (65) 3356-1599', 'rosario.oeste@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 70
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Santo Antônio do Leverger', 1,
   'Rua Benjamin Constant, 99 - Centro',
   'Santo Antônio do Leverger - MT - 78180-000', '(65) 3341-1426 - (65) 3341-1428 - (65) 3341-1123', 'santo.antonio@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 71
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de São Félix do Araguaia', 1,
   'Av. Gov. José Fragelli, 786 - Centro',
   'São Félix do Araguaia - MT - 78670-000',
   '(66) 3522-1148 - (66) 3522-1114 - (66) 3522-1468 - (66) 3522-1125', 'saofelix.araguaia@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 72
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador João da Cunha Cavalcanti', 1,
   'Rua Pres. Getúlio Vargas, s/nº - Vista Alegre',
   'São José dos Quatro Marcos - MT - 78285-000', '(65) 3251-1182', 'saojose.quatromarcos@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 73
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Sapezal', 1,
   'Av. Pirambóia, 800 - Centro',
   'Sapezal - MT - 78365-000', '(65) 3383-1877', 'sapezal@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 74
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Tabaporã', 1,
   'Rua Carlos Roberto Platero, Q 134, s/nº',
   'Tabaporã - MT - 78563-000', '(66) 3557-1116 - (66) 3557-1616', 'tabapora@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 75
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Tapurah', 1,
   'Av. Rio de Janeiro, 223 - Centro',
   'Tapurah - MT - 78555-000', '(66) 3547-1854 - (66) 3547-2186', 'tapurah@tj.mt.gov.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 76
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Terra Nova do Norte', 1,
   'Av. Cloves Felício Vettorato, n. 100 - Centro',
   'Terra Nova do Norte - MT - 78505-000', '(66) 3534-1740 - (66) 3534-1936', 'terra.nova@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 77
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Vera', 1,
   'Rua Otawa, nº 1729 - Bairro Esperança',
   'Vera - MT - 78880-000', '(66) 3583-1503 - (66) 3583-1422', 'vera@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 78
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Vila Bela da Santíssima Trindade', 1,
   'Rua Municipal, s/nº - Centro',
   'Vila Bela da Santíssima Trindade - MT - 78245-000', '(65) 3259-1204 - (65) 3259-1368', 'vila.bela@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 79
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

-- Nova Brasilândia (81): sede Chapada dos Guimarães (cod. 18).
INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Chapada dos Guimarães (sede para Nova Brasilândia)', 1,
   'Praça Rafael de Siqueira, 970 - Centro',
   'Chapada dos Guimarães - MT - 78195-000', '(65) 3301-1236 - (65) 3301-1033', 'chapada.guimaraes@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 81
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

-- Nova Olímpia (82): sede Barra do Bugres (cod. 15).
INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Milton Figueiredo Ferreira Mendes (sede para Nova Olímpia)', 1,
   'Av. Dep. Hitler Sansão, nº 1154 - Jardim Boa Esperança',
   'Barra do Bugres - MT - 78390-000', '(65) 3361-1260 - (65) 3361-1261 - (65) 3361-1061', 'barra.bugres@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 82
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

-- Ipiranga do Norte (84): sede Sorriso (cod. 11).
INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Leão Neto do Carmo (sede para Ipiranga do Norte)', 1,
   'Rua Canoas, n. 641 - Centro',
   'Sorriso - MT - 78890-000', '(66) 3545-8400', 'sorriso@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 84
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

-- Itanhangá (85): sede Tapurah (cod. 76).
INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Tapurah (sede para Itanhangá)', 1,
   'Av. Rio de Janeiro, 223 - Centro',
   'Tapurah - MT - 78555-000', '(66) 3547-1854 - (66) 3547-2186', 'tapurah@tj.mt.gov.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 85
ON CONFLICT (comarca_id, sort_order) DO NOTHING;
