-- Varas/juizados — comarcas 41 a 59 (dados divulgados pelo TJMT).
-- Idempotente: ON CONFLICT DO NOTHING.

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Campinápolis', 1,
   'Rua 103, nº 1410/1532 - União',
   'Campinápolis - MT - 78630-000', '(66) 3437-1729 - (66) 3437-1726', 'campinapolis@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 41
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Campo Verde', 1,
   'Praça dos Três Poderes, s/nº - Centro',
   'Campo Verde - MT - 78840-000', '(66) 3419-1179 - (66) 3419-1702', 'campo.verde@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 42
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Cláudia', 1,
   'Av. Gaspar Dutra, Quadra P3 - Centro',
   'Cláudia - MT - 78540-000', '(66) 3546-2629 - (66) 3546-2364', 'claudia@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 43
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Colniza', 1,
   'Rua Amapola, s/nº - Centro',
   'Colniza - MT - 78335-000', '(66) 3571-1575 - (66) 3571-1890', 'colniza@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 44
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Cotriguaçu', 1,
   'Av. Angelin Saia, nº 59 - Jardim Vitória Régia',
   'Cotriguaçu - MT - 78330-000', '(66) 3555-1586 - (66) 3555-1099', 'cotriguacu@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 45
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Dr. Francisco Moraes de Oliveira', 1,
   'Av. Júlio Muller, nº 98 - Centro',
   'Dom Aquino - MT - 78830-000', '(66) 3451-1224', 'dom.aquino@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 46
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Feliz Natal', 1,
   'Rua Milton Reis, nº 945 - Centro',
   'Feliz Natal - MT - 78885-000', '(66) 3585-2077 - (66) 3585-1766', 'feliz.natal@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 47
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Guarantã do Norte', 1,
   'Av. Guarantã, nº 1.255 - Cidade Nova',
   'Guarantã do Norte - MT - 78520-000', '(66) 3552-2040', 'guaranta.norte@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 48
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Guiratinga', 1,
   'Av. Rotary Internacional, nº 1.520 - Santa Maria Bertila',
   'Guiratinga - MT - 78760-000', '(66) 3431-1387 - (66) 3431-1600', 'guiratinga@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 49
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Itaúba', 1,
   'Avenida Tancredo Neves, s/nº - Centro',
   'Itaúba - MT - 78510-000', '(66) 3561-1039 - (66) 3561-1041', NULL::text,
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 50
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Dr. Francisco Bianco Filho', 1,
   'Av. Álvaro José Monteiro, s/nº - Centro',
   'Itiquira - MT - 78790-000', '(65) 3491-1391 - (65) 3491-1340', 'itiquira.distribuidor@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 51
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Jauru', 1,
   'Av. Rui Barbosa, nº 850 - Centro',
   'Jauru - MT - 78255-000', '(65) 3244-1368 - (65) 3244-1263', 'jauru@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 52
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Juscimeira', 1,
   'Rua O, nº 220 - Cajús',
   'Juscimeira - MT - 78810-000', '(66) 3412-1333 - (66) 3412-1119', 'juscimeira@tj.mt.gov.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 53
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Marcelândia', 1,
   'Rua dos Três Poderes, nº 850 - Centro',
   'Marcelândia - MT - 78535-000', '(66) 3536-2707 - (66) 3536-2534', 'marcelandia@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 54
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Matupá', 1,
   'Av. Hermínio Ometto, nº 321 - DR01',
   'Matupá - MT - 78525-000', '(66) 3595-1752 - (66) 3595-2374', 'matupa@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 55
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Dr. Péricles Rondon', 1,
   'Rua Amâncio Dias Pedroso, s/nº - Centro',
   'Nobres - MT - 78460-000', '(65) 3376-1229', 'nobres@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 56
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Nortelândia', 1,
   'Av. Valentin Peron, nº 220 - Centro',
   'Nortelândia - MT - 78430-000', '(65) 3346-1166', 'nortelandia@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 57
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Nova Canaã do Norte', 1,
   'Rua Alberto Alves, s/nº - Centro',
   'Nova Canaã do Norte - MT - 78515-970', '(66) 3551-1105 - (66) 3551-1097', 'nova.canaa@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 58
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Nova Monte Verde', 1,
   'Av. Rondonópolis, nº 516 - Centro',
   'Nova Monte Verde - MT - 78593-000', '(66) 3597-1691 - (66) 3597-1689', 'nova.monteverde@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 59
ON CONFLICT (comarca_id, sort_order) DO NOTHING;
