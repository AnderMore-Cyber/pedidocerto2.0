-- Varas/juizados — comarcas 02 a 10 (dados divulgados pelo TJMT / formulário SisLiminar).
-- Idempotente: ON CONFLICT DO NOTHING.

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Rondonópolis', 1,
   'Rua Rio Branco, n.º 2.299 - Jd. Guanabara',
   'Rondonópolis - MT - 78710-100', '(66) 3410-6100', 'roo.forumcivel@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('Juizado Volante Ambiental de Rondonópolis', 2,
   'Rua Rio Branco, 2.299 - Jd. Guanabara',
   'Rondonópolis - MT - 78710-100', '(66) 3410-6100 - (66) 9984-1182', 'je.rondonopolisjuvam@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 2
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Sinop', 1,
   'Praça dos Três Poderes, 175 - Centro',
   'Sinop - MT - 78550-138', '(66) 3520-3800', 'sinop@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 3
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Várzea Grande', 1,
   'Av. Castelo Branco, s/nº - Paço Municipal Couto Magalhães, Centro',
   'Várzea Grande - MT - 78125-700', '(65) 3688-8400', 'varzea.grande@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('Vara da Infância e Juventude', 2,
   'Av. Castelo Branco, s/nº - Paço Municipal Couto Magalhães, Centro',
   'Várzea Grande - MT - 78125-700', '(65) 3688-8400', 'varzea.grande@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('Juizado Especial Cível e Criminal do Cristo Rei', 3,
   'Av. Dom Orlando Chaves, 2655 - bloco D, UNIVAG',
   'Várzea Grande - MT - 78118-000', '(65) 3685-1041', 'juizado.cristorei@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('Juizado Especial Cível e Criminal do Jardim Glória', 4,
   'Av. Castelo Branco, s/nº - Bairro Água Limpa',
   'Várzea Grande - MT - 78125-700', '(65) 3686-2184 - (65) 3686-2719', 'juizado.jardimgloria@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 4
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Alta Floresta', 1,
   'Av. Ariosto da Riva, 1.987 - Centro',
   'Alta Floresta - MT - 78580-000', '(66) 3512-3600', 'alta.floresta@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 5
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Domingos Sávio Brandão de Lira', 1,
   'Rua Francisco Lira, nº 1.051 - Setor Sena Marques',
   'Barra do Garças - MT - 78600-906', '(66) 3402-4400', 'barra.garcas@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h (MT)')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 6
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Luiz Marques Ambrósio', 1,
   'Rua das maravilhas, s/nº - Cavalhada',
   'Cáceres - MT - 78200-000', '(65) 3211-1300 - (65) 3222-3456', 'caceres@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 7
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Oscar Travassos', 1,
   'Av. Irmão Miguel Abib, s/nº - Jardim Eldorado',
   'Diamantino - MT - 78400-000', '(65) 3336-1611 - (65) 3336-1629', 'diamantino@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 8
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Lucas do Rio Verde', 1,
   'Av. Brasil, nº 3183-S - Parque dos Buritis',
   'Lucas do Rio Verde - MT - 78455-000', '(65) 3548-2100', 'lucas.rioverde@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 9
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Primavera do Leste', 1,
   'Av. Dom Sebastião Figueiredo, nº 460 - Jardim das Américas',
   'Primavera do Leste - MT - 78850-000', '(66) 3500-1100', 'primavera.leste@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 10
ON CONFLICT (comarca_id, sort_order) DO NOTHING;
