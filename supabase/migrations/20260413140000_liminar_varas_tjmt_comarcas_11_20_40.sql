-- Varas/juizados — comarcas 11 e 20 a 40 (dados divulgados pelo TJMT).
-- Idempotente: ON CONFLICT DO NOTHING.

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Leão Neto do Carmo', 1,
   'Rua Canoas, n. 641 - Centro',
   'Sorriso - MT - 78890-000', '(66) 3545-8400', 'sorriso@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 11
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Simão Aureliano de Barros Filho', 1,
   'Rua Pará, nº 192 - Jardim Mato Grosso',
   'Comodoro - MT - 78310-000', '(65) 3283-1623 - (65) 3283-1615', 'comodoro@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 20
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Jaciara', 1,
   'Av. Zé de Bia, s/nº - Jardim Aeroporto II',
   'Jaciara - MT - 78820-000', '(66) 3461-2113', 'jaciara@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 21
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Dr. José Lima Rodrigues', 1,
   'Rua Anita Garibaldi, s/nº - Centro',
   'Juara - MT - 78575-000', '(66) 3556-1496', 'juara@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 22
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Wandyr Clait Duarte', 1,
   'Praça dos Três Poderes, 294 - Centro',
   'Juína - MT - 78320-000', '(66) 3566-1563 - (66) 3566-1531', 'juina@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 23
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Mirassol D''Oeste', 1,
   'Av. Joaquim Cunha, 595, Qd 10, Lote 4 - Alto da Boa Vista',
   'Mirassol D''Oeste - MT - 78280-000', '(65) 3241-1391 - (65) 3241-1620', 'mirassol.doeste@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 24
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Nova Mutum', 1,
   'Rua das Helicônias, nº 444N - Jardim das Orquídeas',
   'Nova Mutum - MT - 78450-000', '(65) 3308-3434', 'nova.mutum@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 25
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Nova Xavantina', 1,
   'Rua Expedição Roncador Xingu, s/nº - Centro',
   'Nova Xavantina - MT - 78690-000', '(66) 3438-5600', 'nova.xavantina@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 26
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Paranatinga', 1,
   'Avenida XV de Novembro, 118 - Centro',
   'Paranatinga - MT - 78870-000', '(66) 3573-1003 - (66) 3573-1506', 'paranatinga@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 27
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Peixoto de Azevedo', 1,
   'Rua Pedro Álvares Cabral, 38 - Centro',
   'Peixoto de Azevedo - MT - 78530-000', '(66) 3575-2028 - (66) 3575-2312', 'peixoto2vara@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 28
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Pontes e Lacerda', 1,
   'Av. Paraná, 2598 - Jardim São José',
   'Pontes e Lacerda - MT - 78250-000', '(65) 3266-8600', 'pontes.lacerda@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 29
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Porto Alegre do Norte', 1,
   'Rua 16, Qd. 20, s/n - Loteamento Santos Dumont',
   'Porto Alegre do Norte - MT - 78655-000', '(66) 3569-1216 - (66) 3569-1278 - (66) 3569-1549', 'portoalegre.norte@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 30
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Poxoréu', 1,
   'Rua Euclides da Cunha, s/nº - Sta Luzia',
   'Poxoréu - MT - 78800-000', '(66) 3436-1250 - (66) 3436-1919', 'poxoreu@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 31
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Raul Bezerra', 1,
   'Rua Santa Catarina, 737 - Centro',
   'São José do Rio Claro - MT - 78435-000', '(65) 3386-1577', 'saojose.rioclaro@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 32
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Vila Rica', 1,
   'Av. Perimetral Sul, nº 370 - Bairro Inconfidentes',
   'Vila Rica - MT - 78645-000', '(66) 3554-1603 - (66) 3554-1496 - (66) 3554-1414', 'vila.rica@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 33
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Alto Garças', 1,
   'Rua Dom Aquino, 383 - Centro',
   'Alto Garças - MT - 78770-000', '(66) 3471-2508 - (66) 3471-2509', 'alto.garcas@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 34
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Alto Taquari', 1,
   'Rua Altino Pereira de Souza, s/nº - Praça dos Três Poderes',
   'Alto Taquari - MT - 78785-000', '(66) 3496-1609 - (66) 3496-1706', 'alto.taquari@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 35
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Apiacás', 1,
   'Av. Dante Martins de Oliveira, s/nº - Centro',
   'Apiacás - MT - 78595-000', '(66) 3593-1501 - (66) 3593-1750', 'apiacas@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 36
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador João Luiz Da Fonseca', 1,
   'Av. Castelo Branco, s/nº - Centro',
   'Araputanga - MT - 78260-000', '(65) 3261-1273 - (65) 3261-1700', 'araputanga@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 37
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Arenápolis', 1,
   'Rua Juscelino Kubitscheck, nº 629 - Novo Horizonte',
   'Arenápolis - MT - 78420-000', '(65) 3343-1375', 'arenapolis@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 38
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Aripuanã', 1,
   'Av. Dois de Dezembro, nº 792 - Cidade Alta',
   'Aripuanã - MT - 78325-000', '(66) 3565-2070 - (66) 3565-2259', 'aripuana@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 39
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Brasnorte', 1,
   'Av. General Osório, nº 363 - Centro',
   'Brasnorte - MT - 78350-000', '(66) 3592-2243 - (66) 3592-2287', 'brasnorte@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 40
ON CONFLICT (comarca_id, sort_order) DO NOTHING;
