-- Varas/juizados — comarcas 12 a 19 (dados divulgados pelo TJMT).
-- Idempotente: ON CONFLICT DO NOTHING.

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Juíza Joanice Oliveira Da Silva Gonçalves', 1,
   'Av. Presidente Tancredo de Almeida Neves, Nº 1220-N - Centro',
   'Tangará da Serra - MT - 78300-000', '(65) 3339-2700', 'tangara.serra@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 12
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Salvador Pompeu de Barros Filho', 1,
   'Av. Júlio Campos, 390 - Centro',
   'Água Boa - MT - 78635-000', '(66) 3468-1694 - (66) 3468-2298', 'ab.dist@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 13
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Otair da Cruz Bandeira', 1,
   'Rua Onildo Taveira, nº 143',
   'Alto Araguaia - MT - 78780-000', '(66) 3481-1410 - (66) 3648-1211', 'alto.araguaia@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 14
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Milton Figueiredo Ferreira Mendes', 1,
   'Av. Dep. Hitler Sansão, nº 1154 - Jardim Boa Esperança',
   'Barra do Bugres - MT - 78390-000', '(65) 3361-1260 - (65) 3361-1261 - (65) 3361-1061', 'barra.bugres@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 15
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Mauro José Pereira', 1,
   'Av. Rio Grande do Sul, nº 563 - Centro',
   'Campo Novo do Parecis - MT - 78360-000', '(65) 3382-2440 - (65) 3382-1417', 'camponovo.parecis@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 16
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Francisco de Arruda Lobo Filho', 1,
   'Rua Miraguaí, nº 601 - Jardim Tropical',
   'Canarana - MT - 78640-000', '(66) 3478-1555 - (66) 3478-1658', 'canarana@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 17
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum de Chapada dos Guimarães', 1,
   'Praça Rafael de Siqueira, 970 - Centro',
   'Chapada dos Guimarães - MT - 78195-000', '(65) 3301-1236 - (65) 3301-1033', 'chapada.guimaraes@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 18
ON CONFLICT (comarca_id, sort_order) DO NOTHING;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador Alírio Cesário de Oliveira', 1,
   'Av. Juiz Wladimir Aparecido Baptista, 494 - Residencial Everest',
   'Colíder - MT - 78500-000', '(66) 3541-1285', 'colider@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 19
ON CONFLICT (comarca_id, sort_order) DO NOTHING;
