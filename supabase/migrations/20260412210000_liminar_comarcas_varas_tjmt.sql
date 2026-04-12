-- Comarcas e varas TJMT (Mato Grosso) para cadastro de liminar — ordem oficial 01–85.
CREATE TABLE IF NOT EXISTS public.liminar_comarcas_tjmt (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  codigo SMALLINT NOT NULL UNIQUE CHECK (codigo >= 1 AND codigo <= 85),
  nome TEXT NOT NULL,
  categoria TEXT NOT NULL CHECK (categoria IN ('entrancia_unica', 'comarca_nao_instalada')),
  sort_order SMALLINT NOT NULL UNIQUE
);

CREATE INDEX IF NOT EXISTS idx_liminar_comarcas_tjmt_sort ON public.liminar_comarcas_tjmt (sort_order);

COMMENT ON TABLE public.liminar_comarcas_tjmt IS 'Comarcas TJMT (ordem numérica para dropdown SisLiminar).';

CREATE TABLE IF NOT EXISTS public.liminar_varas_tjmt (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  comarca_id UUID NOT NULL REFERENCES public.liminar_comarcas_tjmt (id) ON DELETE CASCADE,
  nome TEXT NOT NULL,
  sort_order INTEGER NOT NULL,
  endereco TEXT,
  cidade_uf_cep TEXT,
  telefones TEXT,
  email TEXT,
  horario_funcionamento TEXT,
  UNIQUE (comarca_id, sort_order)
);

CREATE INDEX IF NOT EXISTS idx_liminar_varas_tjmt_comarca ON public.liminar_varas_tjmt (comarca_id);

COMMENT ON TABLE public.liminar_varas_tjmt IS 'Varas/juizados por comarca (expandir por comarca ao longo do tempo).';

ALTER TABLE public.liminar_comarcas_tjmt ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.liminar_varas_tjmt ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS liminar_comarcas_tjmt_select_auth ON public.liminar_comarcas_tjmt;
CREATE POLICY liminar_comarcas_tjmt_select_auth ON public.liminar_comarcas_tjmt
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS liminar_varas_tjmt_select_auth ON public.liminar_varas_tjmt;
CREATE POLICY liminar_varas_tjmt_select_auth ON public.liminar_varas_tjmt
  FOR SELECT TO authenticated USING (true);

INSERT INTO public.liminar_comarcas_tjmt (codigo, nome, categoria, sort_order) VALUES
(1, 'Cuiabá', 'entrancia_unica', 1),
(2, 'Rondonópolis', 'entrancia_unica', 2),
(3, 'Sinop', 'entrancia_unica', 3),
(4, 'Várzea Grande', 'entrancia_unica', 4),
(5, 'Alta Floresta', 'entrancia_unica', 5),
(6, 'Barra do Garças', 'entrancia_unica', 6),
(7, 'Cáceres', 'entrancia_unica', 7),
(8, 'Diamantino', 'entrancia_unica', 8),
(9, 'Lucas do Rio Verde', 'entrancia_unica', 9),
(10, 'Primavera do Leste', 'entrancia_unica', 10),
(11, 'Sorriso', 'entrancia_unica', 11),
(12, 'Tangará da Serra', 'entrancia_unica', 12),
(13, 'Água Boa', 'entrancia_unica', 13),
(14, 'Alto Araguaia', 'entrancia_unica', 14),
(15, 'Barra do Bugres', 'entrancia_unica', 15),
(16, 'Campo Novo do Parecis', 'entrancia_unica', 16),
(17, 'Canarana', 'entrancia_unica', 17),
(18, 'Chapada dos Guimarães', 'entrancia_unica', 18),
(19, 'Colíder', 'entrancia_unica', 19),
(20, 'Comodoro', 'entrancia_unica', 20),
(21, 'Jaciara', 'entrancia_unica', 21),
(22, 'Juara', 'entrancia_unica', 22),
(23, 'Juína', 'entrancia_unica', 23),
(24, 'Mirassol D''Oeste', 'entrancia_unica', 24),
(25, 'Nova Mutum', 'entrancia_unica', 25),
(26, 'Nova Xavantina', 'entrancia_unica', 26),
(27, 'Paranatinga', 'entrancia_unica', 27),
(28, 'Peixoto de Azevedo', 'entrancia_unica', 28),
(29, 'Pontes e Lacerda', 'entrancia_unica', 29),
(30, 'Porto Alegre do Norte', 'entrancia_unica', 30),
(31, 'Poxoréu', 'entrancia_unica', 31),
(32, 'São José do Rio Claro', 'entrancia_unica', 32),
(33, 'Vila Rica', 'entrancia_unica', 33),
(34, 'Alto Garças', 'entrancia_unica', 34),
(35, 'Alto Taquari', 'entrancia_unica', 35),
(36, 'Apiacás', 'entrancia_unica', 36),
(37, 'Araputanga', 'entrancia_unica', 37),
(38, 'Arenápolis', 'entrancia_unica', 38),
(39, 'Aripuanã', 'entrancia_unica', 39),
(40, 'Brasnorte', 'entrancia_unica', 40),
(41, 'Campinápolis', 'entrancia_unica', 41),
(42, 'Campo Verde', 'entrancia_unica', 42),
(43, 'Cláudia', 'entrancia_unica', 43),
(44, 'Colniza', 'entrancia_unica', 44),
(45, 'Cotriguaçu', 'entrancia_unica', 45),
(46, 'Dom Aquino', 'entrancia_unica', 46),
(47, 'Feliz Natal', 'entrancia_unica', 47),
(48, 'Guarantã do Norte', 'entrancia_unica', 48),
(49, 'Guiratinga', 'entrancia_unica', 49),
(50, 'Itaúba', 'entrancia_unica', 50),
(51, 'Itiquira', 'entrancia_unica', 51),
(52, 'Jauru', 'entrancia_unica', 52),
(53, 'Juscimeira', 'entrancia_unica', 53),
(54, 'Marcelândia', 'entrancia_unica', 54),
(55, 'Matupá', 'entrancia_unica', 55),
(56, 'Nobres', 'entrancia_unica', 56),
(57, 'Nortelândia', 'entrancia_unica', 57),
(58, 'Nova Canaã do Norte', 'entrancia_unica', 58),
(59, 'Nova Monte Verde', 'entrancia_unica', 59),
(60, 'Nova Ubiratã', 'entrancia_unica', 60),
(61, 'Novo São Joaquim', 'entrancia_unica', 61),
(62, 'Paranaíta', 'entrancia_unica', 62),
(63, 'Pedra Preta', 'entrancia_unica', 63),
(64, 'Poconé', 'entrancia_unica', 64),
(65, 'Porto dos Gaúchos', 'entrancia_unica', 65),
(66, 'Porto Esperidião', 'entrancia_unica', 66),
(67, 'Querência', 'entrancia_unica', 67),
(68, 'Ribeirão Cascalheira', 'entrancia_unica', 68),
(69, 'Rio Branco', 'entrancia_unica', 69),
(70, 'Rosário Oeste', 'entrancia_unica', 70),
(71, 'Sto Antônio do Leverger', 'entrancia_unica', 71),
(72, 'S. Félix do Araguaia', 'entrancia_unica', 72),
(73, 'S. José dos Quatro Marcos', 'entrancia_unica', 73),
(74, 'Sapezal', 'entrancia_unica', 74),
(75, 'Tabaporã', 'entrancia_unica', 75),
(76, 'Tapurah', 'entrancia_unica', 76),
(77, 'Terra Nova do Norte', 'entrancia_unica', 77),
(78, 'Vera', 'entrancia_unica', 78),
(79, 'Vila Bela da SS. Trindade', 'entrancia_unica', 79),
(80, 'Confresa', 'comarca_nao_instalada', 80),
(81, 'Nova Brasilândia', 'comarca_nao_instalada', 81),
(82, 'Nova Olímpia', 'comarca_nao_instalada', 82),
(83, 'Torixoréu', 'comarca_nao_instalada', 83),
(84, 'Ipiranga do Norte', 'comarca_nao_instalada', 84),
(85, 'Itanhangá', 'comarca_nao_instalada', 85)
ON CONFLICT (codigo) DO NOTHING;

-- Varas da comarca Cuiabá (codigo 1)
INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, x.endereco, x.cidade_uf_cep, x.telefones, x.email, x.horario
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Fórum Desembargador José Vidal', 1,
   'Av. Des. Milton Figueiredo Ferreira Mendes, s/nº - Centro Político Administrativo',
   'Cuiabá - MT - 78049-075', '(65) 3648-6000', NULL::text,
   'De segunda a sexta-feira, das 13h às 19h'),
  ('1º Juizado Especial Cível de Cuiabá', 2,
   'Av. Historiador Rubens de Mendonça, nº 1894 - Bosque da Saúde',
   'Cuiabá - MT - 78050-000', '(65) 3313-8000 - (65) 3313-8008', 'primeiro.jec.cuiaba@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('2º Juizado Especial Cível de Cuiabá', 3,
   'Av. Historiador Rubens de Mendonça, nº 1894 - Bosque da Saúde',
   'Cuiabá - MT - 78050-000', '(65) 3313-8000 - (65) 3313-8008', 'segundo.jec.cuiaba@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('3º Juizado Especial Cível de Cuiabá - Complexo Miranda Reis', 4,
   'Rua Miranda Reis, nº 441 - Poção',
   'Cuiabá - MT - 78015-640', '(65) 3313-9800', 'terceiro.jec.cuiaba@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('4º Juizado Especial Cível de Cuiabá', 5,
   '(Edifício Des. José Vidal - Fórum de Cuiabá) - Centro Político Administrativo',
   'Cuiabá - MT - 78050-970', '(65) 3648-6555 - (65) 3648-6556', 'quarto.jec.cuiaba@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('5º Juizado Especial Cível de Cuiabá', 6,
   '(Edifício Des. José Vidal - Fórum de Cuiabá) - Centro Político Administrativo',
   'Cuiabá - MT - 78050-970', '(65) 3648-6625 - (65) 3648-6628', 'quinto.jec.cuiaba@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('6º Juizado Especial Cível de Cuiabá', 7,
   'Av. Historiador Rubens de Mendonça, nº 1894 - Bosque da Saúde',
   'Cuiabá - MT - 78050-000', '(65) 3313-8000', 'sexto.jec.cuiaba@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('8º Juizado Especial Cível de Cuiabá - Complexo Miranda Reis', 8,
   'Rua Miranda Reis, nº 441 - Poção',
   'Cuiabá - MT - 78015-640', '(65) 3313-9800', 'oitavo.jec.cuiaba@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('Juizado Especial da Fazenda Pública de Cuiabá - Complexo Miranda Reis', 9,
   'Rua Miranda Reis, nº 441 - Poção',
   'Cuiabá - MT - 78015-640', '(65) 3313-9800', 'cuiaba.jefazenda@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('JUVAM - Juizado Especial Volante Ambiental de Cuiabá', 10,
   'Rua Cereja, nº 355 - Bosque da Saúde',
   'Cuiabá - MT - 78050-080', '(65) 3642-4064', 'juvam@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('SAI - Serviço de Atendimento Imediato de Cuiabá', 11,
   'Av. Getúlio Vargas, nº 450 - Centro Norte',
   'Cuiabá - MT - 78005-600', '(65) 9982-8282 - (65) 9982-8383', 'sai@tjmt.jus.br',
   'De segunda a sexta-feira, das 7h às 19h'),
  ('Juizado Especial Criminal Unificado do Centro', 12,
   'Av. Getúlio Vargas, nº 450 - Centro Norte',
   'Cuiabá - MT - 78005-600', '(65) 3313-1100 - (65) 3623-7340', 'je.criminalunificado@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('Juizado da Infância e Juventude', 13,
   'Av. Dante Martins de Oliveira, s/nº - Planalto',
   'Cuiabá - MT - 78058-800', '(65) 3645-8200', 'jia@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h'),
  ('JEI - Juizado Especial Itinerante de Cuiabá', 14,
   'Rua Miranda Reis, nº 441 - Poção',
   'Cuiabá - MT - 78015-640', '(65) 3313-9800', 'je.itinerante@tjmt.jus.br',
   'De segunda a sexta-feira, das 13h às 19h')
) AS x(nome, ord, endereco, cidade_uf_cep, telefones, email, horario)
WHERE c.codigo = 1
ON CONFLICT (comarca_id, sort_order) DO NOTHING;
