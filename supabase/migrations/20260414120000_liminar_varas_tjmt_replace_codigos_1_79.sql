-- Substitui todas as varas de `liminar_varas_tjmt` das comarcas com código 1–79.
-- Fonte: tool/tjmt_varas.tsv (alinhado ao mock em lib/.../tjmt_comarcas_varas_seed.dart).
-- Não remove nem altera varas das comarcas 80–85 (não instaladas / sede).
-- IDs UUID das varas mudam: liminares.vara é TEXT (rótulo), não FK.

DELETE FROM public.liminar_varas_tjmt v
USING public.liminar_comarcas_tjmt c
WHERE v.comarca_id = c.id
  AND c.codigo >= 1
  AND c.codigo <= 79;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Esp. Direito Bancário — Rachel Fernandes Alencastro Martins (Ato de Remoção Nº 269 de 23/01/2025)', 1),
  ('2ª Vara Esp. Direito Bancário — Rita Soraya Tolentino de Barros (Ato de Promoção Nº 87 de 27/01/2005)', 2),
  ('3ª Vara Esp. Direito Bancário — Alex Nunes de Figueiredo (Ato de Remoção Nº 887 de 29/07/2019)', 3),
  ('4ª Vara Esp. Direito Bancário — Leonardo de Campos Costa e Silva Pitaluga (Ato de Remoção Nº 1236 de 19/09/2023)', 4),
  ('1ª Vara Cível — Márcio Aparecido Guedes (Ato de Remoção Nº 896 de 12/09/2024); Convocado para o TJ (desde 27/09/2024), Vinculado ao 1º Grau', 5),
  ('Juiz de Direito da 1ª Vara Cível — Marcos Aurélio dos Reis Ferreira (Termo de Entrada em Exercício Nº S/N de 31/05/2023); Coordenador do CEJUSC Virtual Empresarial', 6),
  ('2ª Vara Cível — Adriana Sant Anna Coningham (Ato de Promoção Nº 447/2012/C.MAG de 24/05/2012)', 7),
  ('3ª Vara Cível — Ana Paula da Veiga Carlota Miranda (Ato de Remoção Nº 320 de 14/03/2024)', 8),
  ('4ª Vara Cível — Ana Cristina Silva Mendes (Ato de Remoção Nº 323 de 14/03/2024), com Núcleo de Justiça Digital dos Juizados Especiais de Cuiabá (Portaria nº 2016 de 22/12/2025)', 9),
  ('5ª Vara Cível — Jamilson Haddad Campos (Ato de Remoção Nº 1033 de 30/06/2025)', 10),
  ('6ª Vara Cível — Luis Otávio Pereira Marques (Ato de Remoção Nº 548 de 24/04/2025)', 11),
  ('7ª Vara Cível — Yale Sabo Mendes (Ato de Remoção Nº 557/2012/CMAG de 16/08/2012), com Núcleo de Justiça Digital de Execuções Fiscais de Cuiabá como Juiz III (Portaria nº 1733 de 07/11/2025)', 12),
  ('8ª Vara Cível — Alexandre Elias Filho (Ato de Remoção Nº 1243 de 25/11/2021)', 13),
  ('9ª Vara Cível — Gilberto Lopes Bussiki (Ato de Promoção Nº 1472/2013-CMAG de 19/12/2013)', 14),
  ('10ª Vara Cível — Sinii Savana Bosse Saboia Ribeiro (Ato de Remoção Nº 561/2012/CMAG de 16/08/2012), com Núcleo de Justiça Digital dos Juizados Especiais de Cuiabá (Portaria nº 1605 de 16/10/2025)', 15),
  ('11ª Vara Cível — Olinda de Quadros Altomare (Ato de Remoção Nº 1160/2013-CMAG de 23/08/2013)', 16),
  ('Núcleo de Atuação Estratégica - NAE · Subst.: - Cristhiane Trombini Puia Baggio - Portaria Nº 103 de 08/01/2025; - Laura Dorilêo Cândido - Portaria Nº 103 de 08/01/2025; - Pierro de Faria Mendes - Portaria Nº 103 de 08/01/2025; - Antonio Bertalia Neto - Portaria Nº 152 de 27/01/2026 como Juiz Cooperador; - Gabriella Andressa Moreira Dias de Oliveira - Portaria Nº 152 de 27/01/2026 como Juíza Cooperadora;', 17),
  ('1ª Vara Esp. de Família e Sucessões — Angela Regina Gama da Silveira Gutierres Gimenez (Ato de Promoção Nº 446/2012/C.MAG de 24/05/2012)', 18),
  ('2ª Vara Esp. de Família e Sucessões — V A G A · Subst.: Em Escala Automática de Substituição pela Unidade [1ª V. Esp. Família e Sucessões de Cuiabá] *', 19),
  ('3ª Vara Esp. de Família e Sucessões — Elza Yara Ribeiro Sales Sansão (Ato de Promoção Nº 412 de 10/05/2018)', 20),
  ('4ª Vara Esp. de Família e Sucessões — Ricardo Alexandre Riccielli Sobrinho (Ato de Promoção Nº 358 de 09/03/2023)', 21),
  ('5ª Vara Esp. de Família e Sucessões — Luis Fernando Voto Kirche (Ato de Promoção Nº 89/2013-CMAG de 06/02/2013)', 22),
  ('1ª Vara Esp. da Fazenda Pública — João Thiago de França Guerra (Ato de Remoção Nº 78 de 02/02/2022); Juiz Auxiliar da Presidência do Conselho Nacional de Justiça - CNJ · Subst.: - Laura Dorilêo Cândido - Portaria Nº 1514 de 29/09/2025, com Núcleo de Atuação Estratégica - NAE de Cuiabá (Portaria nº 103 de 08/01/2025) e , Titularidade em Núcleo de Justiça do Juiz de Garantias - Gabinete 4 de Cuiabá (Entrância Única);', 23),
  ('2ª Vara Esp. da Fazenda Pública — Antônio Veloso Peleja Júnior (Ato de Remoção Nº 253 de 23/01/2025); Convocado para o 2º Grau (Julgar Processos - desde 02/03/2026), Desvinculado do 1º Grau · Subst.: - Ramon Fagundes Botelho - Portaria Nº 842 de 05/06/2025, com 1ª Vara Esp. da Fazenda Pública de Várzea Grande (Portaria nº 1535 de 02/10/2025), com Núcleo de Justiça Digital da Saúde Pública de Cuiabá (Portaria nº 1535 de 02/10/2025) e , Titularidade em NAS - Gabinete 1 de Cuiabá (Entrância Única);', 24),
  ('3ª Vara Esp. da Fazenda Pública — Luís Aparecido Bortolussi Júnior (Ato de Remoção Nº 610 de 14/06/2024), com Núcleo de Justiça Digital de Execuções Fiscais de Cuiabá como Juiz II (Portaria nº 1583 de 09/10/2025)', 25),
  ('4ª Vara Esp. da Fazenda Pública — Paulo Márcio Soares de Carvalho (Ato de Promoção Nº 072/2004/T de 19/02/2004)', 26),
  ('5ª Vara Esp. da Fazenda Pública — Roberto Teixeira Seror (Ato de Remoção Nº 460/2012/CMAG de 04/06/2012)', 27),
  ('Vara Especializada de Execução Fiscal — Amini Haddad Campos (Ato de Remoção Nº 1.065 de 22/09/2022), com Núcleo de Justiça Digital da Saúde Pública de Cuiabá como Juiz III (Portaria nº 1351 de 13/11/2024)', 28),
  ('Juiz de Direito da Vara Especializada de Execução Fiscal — Adair Julieta da Silva (Ato de Remoção Nº 64/2015-PRES de 20/01/2015)', 29),
  ('Núcleo de Justiça Digital de Execuções Fiscais · Subst.: - João Bosco Soares da Silva - Portaria Nº 455 de 24/03/2026; - Luís Aparecido Bortolussi Júnior - Portaria Nº 1583 de 09/10/2025; - Yale Sabo Mendes - Portaria Nº 1733 de 07/11/2025;', 30),
  ('Vara Esp. do Meio Ambiente — Emerson Luis Pereira Cajango (Ato de Remoção Nº 457 de 28/03/2025)', 31),
  ('Vara Especializada em Ações Coletivas — Bruno D Oliveira Marques (Ato de Remoção Nº 201 de 18/01/2019); Coordenador do CEJUSC da Fazenda Pública', 32),
  ('Juiz de Direito da Vara Especializada em Ações Coletivas — Celia Regina Vidotti (Ato de Remoção Nº 65/2015-PRES de 20/01/2015)', 33),
  ('1ª Vara Esp. da Infância e Juventude — Gleide Bispo Santos (Ato de Remoção Nº 976/2011-C.MAG de 05/12/2011)', 34),
  ('2ª Vara Esp. da Infância e Juventude — Leilamar Aparecida Rodrigues (Ato de Remoção Nº 1237 de 19/09/2023)', 35),
  ('1ª Vara Esp. de Violência Dom. e Fam. contra Mulher — V A G A · Subst.: Em Escala Automática de Substituição pela Unidade [Juiz de Direito da 1ª Vara Esp. de Violência Dom. e Fam. contra Mulher de Cuiabá] *', 36),
  ('Juiz de Direito da 1ª Vara Esp. de Violência Dom. e Fam. contra Mulher — Hanae Yamamura de Oliveira (Ato de Promoção Nº 1125 de 24/08/2023); Diretora do Fórum (Desvinculada das Funções), Coordenadora do CEJUSC do Superendividamento · Subst.: - Gisele Alves Silva - Portaria Nº 1429 de 04/12/2024;', 37),
  ('2ª Vara Esp. de Violência Dom. e Fam. contra Mulher — Marcos Terencio Agostinho Pires (Ato de Remoção Nº 1237 de 19/09/2023)', 38),
  ('Juiz de Direito da 2ª Vara Esp. de Violência Dom. e Fam. contra Mulher — Tatyana Lopes de Araújo Borges (Ato de Remoção Nº 328 de 14/03/2024)', 39),
  ('1ª Vara Criminal — Monica Catarina Perri Siqueira (Ato de Remoção Nº 084/2005/T de 27/01/2005), com Juiz de Direito da 2ª Vara Criminal de Cuiabá como Juíza Cooperadora (Portaria nº 174 de 03/02/2021)', 40),
  ('2ª Vara Criminal — Geraldo Fernandes Fidelis Neto (Ato de Remoção Nº 478/2013-CMAG de 26/03/2013) · Subst.: - Alexandre Paulichi Chiovitti - Portaria Nº 1375 de 19/11/2024 como Juiz Cooperador, Titularidade em Vara Única de Santo Antônio de Leverger (Entrância Única), Juiz Eleitoral;', 41),
  ('Juiz de Direito da 2ª Vara Criminal — Cristiane Padim da Silva (Ato de Remoção Nº 1258 de 04/09/2025) · Subst.: - Monica Catarina Perri Siqueira - Portaria Nº 174 de 03/02/2021 como Juíza Cooperadora, Titularidade em 1ª Vara Criminal de Cuiabá (Entrância Única), (Processos de execução de pena em regime aberto); - Edna Ederli Coutinho - Portaria Nº 1513 de 29/09/2025 como Juíza Cooperadora, com Núcleo de Justiça do Juiz de Garantias - Gabinete 3 de Cuiabá (Portaria nº 1513 de 29/09/2025) e , Titularidade em Núcleo de Justiça do Juiz de Garantias - Gabinete 2 de Cuiabá (Entrância Única), (Proc.exec. semiaberto, alternativas livramento condicional incidentes Acordos não persecução penal);', 42),
  ('3ª Vara Criminal — Julio César Molina Duarte Monteiro (Ato de Promoção Nº 1071 de 22/08/2019)', 43),
  ('4ª Vara Criminal — Marcos Faleiros da Silva (Ato de Remoção Nº 322 de 14/03/2024)', 44),
  ('5ª Vara Criminal — Silvana Ferrer Arruda (Ato de Promoção Nº 1079 de 10/11/2016)', 45),
  ('6ª Vara Criminal — João Francisco Campos de Almeida (Ato de Remoção Nº 1445 de 26/09/2025)', 46),
  ('7ª Vara Criminal — Jean Garcia de Freitas Bezerra (Ato de Remoção Nº 632 de 27/06/2024)', 47),
  ('Juiz de Direito II da 7ª Vara Criminal — João Filho de Almeida Portela (Ato de Remoção Nº 470 de 29/04/2024); Juiz Auxiliar da C.G.J (Desvinculado das Funções) · Subst.: Em Escala Automática de Substituição pela Unidade [7ª Vara Criminal(Antiga Esp. Crime Organizado). de Cuiabá] *', 48),
  ('8ª Vara Criminal — Jurandir Florêncio de Castilho Júnior (Ato de Remoção Nº 632 de 26/05/2023)', 49),
  ('9ª Vara Criminal — Renata do Carmo Evaristo Parreira (Ato de Remoção Nº 417/2015-PRES de 19/03/2015)', 50),
  ('10ª Vara Criminal — Moacir Rogério Tortato (Ato de Remoção Nº 1567 de 13/11/2025)', 51),
  ('11ª Vara Criminal (J.Militar) — José Mauro Nagib Jorge (Ato de Remoção Nº 1662 de 11/12/2025)', 52),
  ('12ª Vara Criminal — Anna Paula Gomes de Freitas (Ato de Remoção Nº 710 de 25/07/2024); Juíza Auxiliar da C.G.J (Desvinculada das Funções) · Subst.: - Helícia Vitti Lourenço - Portaria Nº 1429 de 04/12/2024;', 53),
  ('13ª Vara Criminal — Francisco Alexandre Ferreira Mendes Neto (Ato de Remoção Nº 562/2012-CMAG de 16/08/2012); Diretor Substituto do Fórum', 54),
  ('14ª Vara Criminal — João Bosco Soares da Silva (Ato de Remoção Nº 1436 de 25/09/2025), com Núcleo de Justiça Digital de Execuções Fiscais de Cuiabá como Juiz I (Portaria nº 455 de 24/03/2026)', 55),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 1 — Henriqueta Fernanda Chaves Alencar Ferreira Lima (Ato de Remoção Nº 1116 de 24/07/2025)', 56),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 2 — Edna Ederli Coutinho (Ato de Remoção Nº 1440 de 25/09/2025), com Juiz de Direito da 2ª Vara Criminal de Cuiabá como Juíza Cooperadora (Portaria nº 1513 de 29/09/2025), com Núcleo de Justiça do Juiz de Garantias - Gabinete 3 de Cuiabá (Portaria nº 1513 de 29/09/2025)', 57),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 3 — Cássio Leite de Barros Netto (Ato de Remoção Nº 1117 de 24/07/2025); Juiz Eleitoral · Subst.: - Edna Ederli Coutinho - Portaria Nº 1513 de 29/09/2025, com Juiz de Direito da 2ª Vara Criminal de Cuiabá como Juíza Cooperadora (Portaria nº 1513 de 29/09/2025) e , Titularidade em Núcleo de Justiça do Juiz de Garantias - Gabinete 2 de Cuiabá (Entrância Única);', 58),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 4 — Laura Dorilêo Cândido (Ato de Remoção Nº 1441 de 25/09/2025), com Núcleo de Atuação Estratégica - NAE de Cuiabá (Portaria nº 103 de 08/01/2025), com 1ª Vara Esp. da Fazenda Pública de Cuiabá (Portaria nº 1514 de 29/09/2025)', 59),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 5 — Cláudia Anffe Nunes da Cunha (Ato de Remoção Nº 1561 de 13/11/2025)', 60),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 6 — Pedro Flory Diniz Nogueira (Ato de Remoção Nº 1562 de 13/11/2025)', 61),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 7 — Luis Felipe Lara de Souza (Ato de Remoção Nº 1564 de 13/11/2025)', 62),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 8 — Antonio Fábio da Silva Marquezini (Ato de Remoção Nº 1622 de 28/11/2025)', 63),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 9 — Marina Carlos França (Ato de Remoção Nº 1565 de 13/11/2025)', 64),
  ('Núcleo de Justiça do Juiz de Garantias - Gabinete 10 — Lílian Bartolazzi Laurindo Bianchini (Ato de Remoção Nº 1623 de 28/11/2025)', 65),
  ('1º Juizado Especial Cível (Gabinete 1) — Lúcia Peruffo (Ato de Remoção Nº 975/2011-C.MAG de 05/12/2011)', 66),
  ('1º Juizado Especial Cível (Gabinete 2) — Cláudia Beatriz Schmidt (Ato de Remoção Nº 760 de 22/06/2023)', 67),
  ('2º Juizado Especial Cível (Gabinete 1) — Marcelo Sebastião Prado de Moraes (Ato de Promoção Nº 619/2013-CMAG de 25/04/2013); Juiz Auxiliar da Corregedoria Regional Eleitoral - TRE-MT (Vinculado)', 68),
  ('2º Juizado Especial Cível (Gabinete 2) — Carlos Jose Rondon Luz (Ato de Remoção Nº 759 de 22/06/2023)', 69),
  ('3º Juizado Especial Cível (Gabinete 1) — Fernando da Fonsêca Melo (Ato de Remoção Nº 1573 de 13/11/2025)', 70),
  ('3º Juizado Especial Cível (Gabinete 2) — Edleuza Zorgetti Monteiro da Silva (Ato de Remoção Nº 1033 de 30/06/2025)', 71),
  ('4º Juizado Especial Cível (Gabinete 1) — Antonio Horácio da Silva Neto (Ato de Remoção Nº 457 de 28/03/2025)', 72),
  ('4º Juizado Especial Cível (Gabinete 2) — Tulio Duailibi Alves Souza (Ato de Remoção Nº 762 de 22/06/2023); Juiz Auxiliar da Presidência (Desvinculado das Funções) · Subst.: - Murilo Moura Mesquita - Portaria Nº 1429 de 04/12/2024;', 73),
  ('5º Juizado Especial Cível (Gabinete 1) — Graciene Pauline Mazeto Correa da Costa (Ato de Remoção Nº 1210 de 11/11/2022)', 74),
  ('5º Juizado Especial Cível (Gabinete 2) — Lamisse Roder Feguri Alves Corrêa (Ato de Promoção Nº 1473/2013/CMAG de 19/12/2013)', 75),
  ('6º Juizado Especial Cível (Gabinete 1) — Flávio Maldonado de Barros (Ato de Remoção Nº 1238 de 19/09/2023)', 76),
  ('6º Juizado Especial Cível (Gabinete 2) — Claudio Roberto Zeni Guimarães (Ato de Remoção Nº 224 de 02/02/2023)', 77),
  ('7º Juizado Especial Cível (Gabinete 1) — Tatiane Colombo (Ato de Remoção Nº 756 de 22/06/2023)', 78),
  ('7º Juizado Especial Cível (Gabinete 2) — Patricia Ceni dos Santos (Ato de Remoção Nº 1238 de 19/09/2023)', 79),
  ('Juizado Especial da Fazenda Pública (Gabinete 1) — Christiane da Costa Marques Neves (Ato de Remoção Nº 254 de 26/03/2026); Juíza Auxiliar da Presidência (Desvinculada das Funções) · Subst.: - Glenda Moreira Borges - Portaria Nº 1351 de 02/09/2025;', 80),
  ('Juizado Especial da Fazenda Pública (Gabinete 2) — Érico de Almeida Duarte (Ato de Remoção Nº 328 de 14/03/2024), com Núcleo de Justiça Digital dos Juizados Especiais de Cuiabá como Juiz Cooperador (Portaria nº 2015 de 22/12/2025)', 81),
  ('Juizado Especial Criminal — Maria Rosi de Meira Borba (Ato de Remoção Nº 761 de 22/06/2023)', 82),
  ('Núcleo de Justiça Digital dos Juizados Especiais · Subst.: - Sinii Savana Bosse Saboia Ribeiro - Portaria Nº 1605 de 16/10/2025; - Ana Cristina Silva Mendes - Portaria Nº 2016 de 22/12/2025; - Érico de Almeida Duarte - Portaria Nº 2015 de 22/12/2025 como Juiz Cooperador; - Cristhiane Trombini Puia Baggio - Portaria Nº 328 de 27/02/2026 como Juíza Cooperadora;', 83),
  ('Núcleo de Justiça Digital da Saúde Pública · Subst.: - Amini Haddad Campos - Portaria Nº 1351 de 13/11/2024; - Francisco Ney Gaíva - Portaria Nº 329 de 27/02/2026 como Juiz Cooperador; - Ramon Fagundes Botelho - Portaria Nº 1535 de 02/10/2025;', 84),
  ('1ª Turma Recursal - Gabinete 1 — Gonçalo Antunes de Barros Neto (Ato de Remoção Nº 67 de 25/01/2024)', 85),
  ('1ª Turma Recursal - Gabinete 2 — Walter Pereira de Souza (Ato de Remoção Nº 618 de 25/05/2023)', 86),
  ('1ª Turma Recursal - Gabinete 3 — Eduardo Calmon de Almeida Cezar (Ato de Remoção Nº 635 de 27/06/2024)', 87),
  ('1ª Turma Recursal - Gabinete 4 — Eulice Jaqueline da Costa Silva Cherulli (Ato de Remoção Nº 620 de 25/05/2023)', 88),
  ('2ª Turma Recursal - Gabinete 1 — Gleidson de Oliveira Grisoste Barbosa (Ato de Remoção Nº 1445 de 26/09/2025)', 89),
  ('2ª Turma Recursal - Gabinete 2 — Edson Dias Reis (Ato de Remoção Nº 373 de 27/02/2025)', 90),
  ('2ª Turma Recursal - Gabinete 3 — Suzana Guimarães Ribeiro (Ato de Promoção Nº 467 de 29/04/2024)', 91),
  ('2ª Turma Recursal - Gabinete 4 — João Alberto Menna Barreto Duarte (Ato de Remoção Nº 624 de 30/05/2023); Presidente da 2ª Turma Recursal', 92),
  ('3ª Turma Recursal - Gabinete 1 — Valmir Alaércio dos Santos (Ato de Remoção Nº 625 de 30/05/2023); Presidente da 3ª Turma Recursal, Presidente das Turmas Recursais Reunidas', 93),
  ('3ª Turma Recursal - Gabinete 2 — Hildebrando da Costa Marques (Ato de Remoção Nº 626 de 31/05/2023)', 94),
  ('3ª Turma Recursal - Gabinete 3 — Aristeu Dias Batista Vilella (Ato de Remoção Nº 627 de 31/05/2023)', 95),
  ('3ª Turma Recursal - Gabinete 4 — Valdeci Moraes Siqueira (Ato de Remoção Nº 628 de 30/05/2023)', 96),
  ('NAS - Gabinete 1 — Ramon Fagundes Botelho (Ato de Remoção Nº 659 de 22/05/2025), com 2ª Vara Esp. da Fazenda Pública de Cuiabá (Portaria nº 842 de 05/06/2025), com Núcleo de Justiça Digital da Saúde Pública de Cuiabá (Portaria nº 1535 de 02/10/2025), com 1ª Vara Esp. da Fazenda Pública de Várzea Grande (Portaria nº 1535 de 02/10/2025)', 97),
  ('NAS - Gabinete 2 — Valter Fabrício Simioni da Silva (Ato de Remoção Nº 1437 de 25/09/2025); designado para 2ª Vara Esp. de Família e Sucessões de Várzea Grande (Não Cumulativa)', 98),
  ('NAS - Gabinete 3 — Helícia Vitti Lourenço (Ato de Remoção Nº 1191 de 14/09/2023); designada para 12ª Vara Criminal de Cuiabá (Não Cumulativa)', 99),
  ('NAS - Gabinete 4 — Glenda Moreira Borges (Ato de Remoção Nº 1192 de 14/09/2023); designada para Juizado Especial da Fazenda Pública (Gabinete 1) de Cuiabá (Não Cumulativa)', 100),
  ('NAS - Gabinete 5 — Pierro de Faria Mendes (Ato de Remoção Nº 442 de 27/03/2025), com Núcleo de Atuação Estratégica - NAE de Cuiabá (Portaria nº 103 de 08/01/2025), com 1ª Vara Criminal de Várzea Grande (Portaria nº 506 de 31/03/2025)', 101),
  ('NAS - Gabinete 6 — Myrian Pavan Schenkel (Ato de Remoção Nº 895 de 12/09/2024); Juíza Auxiliar da C.G.J (Desvinculada das Funções)', 102),
  ('NAS - Gabinete 7 — Alethea Assunção Santos (Ato de Remoção Nº 894 de 12/09/2024); Juiza Auxiliar da Vice-Presidência (Desvinculada das Funções)', 103),
  ('NAS - Gabinete 8 — Gisele Alves Silva (Ato de Remoção Nº 1283 de 09/10/2023); designada para Juiz de Direito da 1ª Vara Esp. de Violência Dom. e Fam. contra Mulher de Cuiabá (Não Cumulativa)', 104),
  ('NAS - Gabinete 9 — Murilo Moura Mesquita (Ato de Remoção Nº 1368 de 26/10/2023); designado para 4º Juizado Especial Cível (Gabinete 2) de Cuiabá (Não Cumulativa)', 105),
  ('NAS - Gabinete 10 — Francisco Ney Gaíva (Ato de Remoção Nº 1284 de 09/10/2023); designado para 2ª Vara Esp. da Fazenda Pública de Várzea Grande (Não Cumulativa), Cumulativamente com Núcleo de Justiça Digital da Saúde Pública de Cuiabá como Juiz Cooperador (Portaria nº 329 de 27/02/2026)', 106)
) AS x(nome, ord)
WHERE c.codigo = 1;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Luiz Antonio Sari (Ato de Promoção Nº 169/04/TJ de 28/05/2004)', 1),
  ('2ª Vara Cível — Cláudio Deodato Rodrigues Pereira (Ato de Remoção Nº 557 de 23/05/2024) · Subst.: - Aroldo José Zonta Burgarelli - Portaria Nº 77 de 21/01/2026, Titularidade em Vara Única de Guiratinga (Entrância Única), Juiz Eleitoral;', 2),
  ('3ª Vara Cível — Milene Aparecida Pereira Beltramini (Ato de Promoção Nº 171/04/TJ de 28/05/2004)', 3),
  ('4ª Vara Cível — Renan Carlos Leão Pereira do Nascimento (Ato de Promoção Nº 619/2013-CMAG de 25/04/2013)', 4),
  ('1º Juizado Especial — Rafael Siman Carvalho (Ato de Remoção Nº 1446 de 26/09/2025)', 5),
  ('2º Juizado Especial — Wagner Plaza Machado Junior (Ato de Remoção Nº 1285 de 09/10/2023)', 6),
  ('1ª Vara Esp. de Família e Sucessões — Rhamice Ibrahim Ali Ahmad Abdallah (Ato de Remoção Nº 1352 de 26/10/2023)', 7),
  ('2ª Vara Esp. de Família e Sucessões — Wanderlei José dos Reis (Ato de Remoção Nº 1301 de 09/10/2023); Diretor Substituto do Fórum', 8),
  ('1ª Vara Esp. da Fazenda Pública — Francisco Rogério Barros (Ato de Remoção Nº 479/2013-CMAG de 26/03/2013), com 4ª Vara Cível de Sorriso (Portaria nº 738 de 23/05/2025)', 9),
  ('2ª Vara Esp. da Fazenda Pública — Jorge Hassib Ibrahim (Ato de Remoção Nº 94 de 12/02/2026)', 10),
  ('1ª Vara Criminal — Leonardo de Araujo Costa Tumiati (Ato de Remoção Nº 1351 de 26/10/2023)', 11),
  ('2ª Vara Criminal — Pedro Davi Benetti (Ato de Remoção Nº 1300 de 09/10/2023)', 12),
  ('3ª Vara Criminal — Cristhiane Trombini Puia Baggio (Ato de Remoção Nº 1474 de 24/11/2023), com Núcleo de Atuação Estratégica - NAE de Cuiabá (Portaria nº 103 de 08/01/2025), com Núcleo de Justiça Digital dos Juizados Especiais de Cuiabá como Juíza Cooperadora (Portaria nº 328 de 27/02/2026), com 2ª Vara Criminal de Tangará da Serra como Juíza Cooperadora (Portaria nº 31 de 19/03/2026)', 13),
  ('4ª Vara Criminal — Sabrina Andrade Galdino Rodrigues (Ato de Remoção Nº 1369 de 26/10/2023)', 14),
  ('5ª Vara Criminal — Aline Luciane Ribeiro Viana Quinto Bissoni (Ato de Remoção Nº 1150 de 27/10/2022); Diretora do Fórum', 15),
  ('Vara Especializada de Violência Doméstica e Familiar contra a Mulher — Maria Mazarelo Farias Pinto (Ato de Remoção Nº 1216 de 15/12/2016) · Subst.: - Antonio Bertalia Neto - Portaria Nº 35 de 06/04/2026 como Juiz Cooperador, com Núcleo de Atuação Estratégica - NAE de Cuiabá como Juiz Cooperador (Portaria nº 152 de 27/01/2026), com Vara Especializada da Infância e Juventude de Rondonópolis como Juiz Cooperador (Portaria nº 36 de 06/04/2026);', 16),
  ('Vara Especializada da Infância e Juventude — Maria das Graças Gomes da Costa (Ato de Promoção Nº 450/2012/C.MAG de 24/05/2012); Afastado das Funções (Decisão Órgão Especial) de 24/03/2026 a 21/06/2026 (Afastado das Funções) · Subst.: - Antonio Bertalia Neto - Portaria Nº 36 de 06/04/2026 como Juiz Cooperador, com Núcleo de Atuação Estratégica - NAE de Cuiabá como Juiz Cooperador (Portaria nº 152 de 27/01/2026), com Vara Especializada de Violência Doméstica e Familiar contra a Mulher de Rondonópolis como Juiz Cooperador (Portaria nº 35 de 06/04/2026); - Gabriella Andressa Moreira Dias de Oliveira - Portaria Nº 36 de 06/04/2026 como Juíza Cooperadora, com Núcleo de Atuação Estratégica - NAE de Cuiabá como Juíza Cooperadora (Portaria nº 152 de 27/01/2026);', 17)
) AS x(nome, ord)
WHERE c.codigo = 2;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Paulo Martini (Ato Nº 884 de 03/08/2015); Afastado das Funções (Decisão Tribunal Pleno) de 25/02/2016 a 31/12/2050 (Afastado das Funções) · Subst.: - Laio Portes Sthel - Portaria Nº 432 de 19/03/2026;', 1),
  ('2ª Vara Cível — Cleber Luis Zeferino de Paula (Ato de Remoção Nº 404 de 10/05/2018)', 2),
  ('3ª Vara Cível — Cristiano dos Santos Fialho (Ato de Promoção Nº 1307 de 26/11/2020)', 3),
  ('4ª Vara Cível — Giovana Pasqual de Mello (Ato de Promoção Nº 1076 de 10/11/2016) · Subst.: - Marco Antonio Luz de Amorim - Portaria Nº 433 de 19/03/2026 como Juiz Substituto, com 1ª Vara de Juara como Juiz Substituto (Portaria nº 135 de 23/01/2026);', 4),
  ('1ª Vara Criminal — Giselda Regina Sobreira de Oliveira Andrade (Ato de Remoção Nº 374 de 27/02/2025)', 5),
  ('2ª Vara Criminal — Rosângela Zacarkim dos Santos (Ato de Remoção Nº 268 de 23/01/2025)', 6),
  ('3ª Vara Criminal — Walter Tomaz da Costa (Ato de Remoção Nº 1287 de 09/10/2023)', 7),
  ('4ª Vara Criminal — Mario Augusto Machado (Ato de Remoção Nº 330 de 12/04/2018)', 8),
  ('5ª Vara Criminal — Anderson Clayton Dias Batista (Ato de Promoção Nº 64 de 25/01/2024)', 9),
  ('Vara Especializada da Fazenda Pública — Mirko Vincenzo Giannotte (Ato de Classificação Nº 1167 de 11/11/2022); Afastado das Funções (Decisão Órgão Especial) de 27/11/2025 a 27/11/2026 (Afastado das Funções) · Subst.: - Edson Carlos Wrubel Junior - Portaria Nº 1914 de 05/12/2025, Titularidade em Vara Única de Itaúba (Entrância Única);', 10),
  ('Vara Especializada da Infância e Juventude — Melissa de Lima Araújo (Ato de Remoção Nº 1424 de 13/11/2023); Diretora do Fórum', 11),
  ('Vara Especializada de Família e Sucessões — Luciene Kelly Marciano Roos (Ato de Remoção Nº 1304 de 09/10/2023)', 12),
  ('1º Juizado Especial — Cássio Luis Furim (Ato de Remoção Nº 1286 de 09/10/2023)', 13),
  ('2º Juizado Especial — Débora Roberta Pain Caldas (Ato de Remoção Nº 1229 de 09/12/2024); Diretora Substituta do Fórum', 14)
) AS x(nome, ord)
WHERE c.codigo = 3;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Ester Belém Nunes (Ato de Promoção Nº 069/2004/T de 19/02/2004)', 1),
  ('2ª Vara Cível — André Maurício Lopes Prioli (Ato de Promoção Nº 865/2014/CMAG de 18/12/2014)', 2),
  ('3ª Vara Cível — Wladys Roberto Freire do Amaral (Ato de Remoção Nº 660 de 22/05/2025); Juiz Eleitoral', 3),
  ('4ª Vara Cível — Flávio Miraglia Fernandes (Ato de Remoção Nº 498 de 25/04/2019)', 4),
  ('1ª Vara Esp. de Família e Sucessões — José Antonio Bezerra Filho (Ato de Remoção Nº 689/2014/CMAG de 16/10/2014)', 5),
  ('2ª Vara Esp. de Família e Sucessões — V A G A · Subst.: - Valter Fabrício Simioni da Silva - Portaria Nº 251 de 13/02/2026;', 6),
  ('3ª Vara Esp. de Família e Sucessões — Jorge Iafelice dos Santos (Ato de Remoção Nº 755 de 22/06/2023)', 7),
  ('Vara Esp. Infância e Juventude — Tiago Souza Nogueira de Abreu (Ato de Promoção Nº 1132 de 24/08/2023)', 8),
  ('1ª Vara Esp. da Fazenda Pública — Agamenon Alcântara Moreno Júnior (Ato de Remoção Nº 324 de 14/03/2024); Secretário-Geral do Tribunal de Justiça (Desvinculado das Funções) · Subst.: - Ramon Fagundes Botelho - Portaria Nº 1535 de 02/10/2025, com 2ª Vara Esp. da Fazenda Pública de Cuiabá (Portaria nº 842 de 05/06/2025), com Núcleo de Justiça Digital da Saúde Pública de Cuiabá (Portaria nº 1535 de 02/10/2025) e , Titularidade em NAS - Gabinete 1 de Cuiabá (Entrância Única);', 9),
  ('2ª Vara Esp. da Fazenda Pública — Gerardo Humberto Alves da Silva Junior (Ato de Remoção Nº 1256 de 04/09/2025); Juiz Auxiliar da Vice-Presidência (Desvinculado das Funções) · Subst.: - Francisco Ney Gaíva - Portaria Nº 1510 de 29/09/2025, com Núcleo de Justiça Digital da Saúde Pública de Cuiabá como Juiz Cooperador (Portaria nº 329 de 27/02/2026);', 10),
  ('3ª Vara Esp. da Fazenda Pública — Carlos Roberto Barros de Campos (Ato de Remoção Nº 1210 de 11/11/2022)', 11),
  ('1ª Vara Criminal — Jorge Alexandre Martins Ferreira (Ato de Promoção Nº 1131 de 24/08/2023); Juiz Auxiliar da C.G.J (Desvinculado das Funções) · Subst.: - Pierro de Faria Mendes - Portaria Nº 506 de 31/03/2025, com Núcleo de Atuação Estratégica - NAE de Cuiabá (Portaria nº 103 de 08/01/2025) e , Titularidade em NAS - Gabinete 5 de Cuiabá (Entrância Única);', 12),
  ('2ª Vara Criminal — Gabriel da Silveira Matos (Ato de Remoção Nº 560 de 23/05/2024)', 13),
  ('3ª Vara Criminal — Wladymir Perri (Ato de Remoção Nº 559 de 23/05/2024)', 14),
  ('4ª Vara Criminal — Abel Balbino Guimaraes (Ato de Remoção Nº 1127/2013-CMAG de 15/08/2013)', 15),
  ('5ª Vara Criminal — Luís Augusto Veras Gadelha (Ato de Remoção Nº 1129/2013-CMAG de 15/08/2013)', 16),
  ('Vara Especializada em Direito Bancário — Ângelo Judai Junior (Ato de Remoção Nº 376 de 27/02/2025); Diretor do Fórum', 17),
  ('Vara Esp. de Violência Dom. e Fam. contra Mulher — Juliano Hermont Hermes da Silva (Ato de Remoção Nº 37 de 22/01/2026)', 18),
  ('1º Juizado Especial (Gabinete 1) — Otavio Vinicius Affi Peixoto (Ato de Remoção Nº 1383 de 27/10/2023)', 19),
  ('1º Juizado Especial (Gabinete 2) — Marilza Aparecida Vitório (Ato de Remoção Nº 472 de 29/04/2024)', 20),
  ('2º Juizado Especial — Viviane Brito Rebello (Ato de Promoção Nº 1217 de 15/12/2016); Juíza Auxiliar do CNJ (Desvinculada das Funções) · Subst.: - Daiene Vaz Carvalho Goulart - Portaria Nº 1523 de 29/09/2025, Titularidade em Juizados Especiais de Cáceres (Entrância Única);', 21),
  ('Juizado Especial Criminal — Hugo José Freitas da Silva (Ato de Promoção Nº 1133 de 24/08/2023); Diretor Substituto do Fórum', 22)
) AS x(nome, ord)
WHERE c.codigo = 4;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Alexandre Sócrates da Silva Mendes (Ato de Remoção Nº 1342 de 26/10/2023); Diretor do Fórum', 1),
  ('2ª Vara — Tiberio de Lucena Batista (Ato de Remoção Nº 34 de 22/01/2026)', 2),
  ('3ª Vara — Janaína Rebucci Dezanetti (Ato de Remoção Nº 136 de 04/03/2022); Diretora Substituta do Fórum', 3),
  ('4ª Vara — V A G A · Subst.: - Luana Wendt Ferreira Corrêa da Costa - Portaria Nº 203 de 09/02/2026 como Juíza Substituta;', 4),
  ('5ª Vara — Jacob Sauer (Ato de Remoção Nº 1343 de 26/10/2023)', 5),
  ('Juizados Especiais — Milena Ramos de Lima e Souza Paro (Ato de Promoção Nº 860 de 30/07/2015)', 6)
) AS x(nome, ord)
WHERE c.codigo = 5;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Michell Lotfi Rocha da Silva (Ato de Promoção Nº 5539/2012/C.MAG de 15/10/2012); Diretor do Fórum', 1),
  ('2ª Vara Cível — Augusta Prutchansky Martins Gomes Negrão Nogueira (Ato de Remoção Nº 1231 de 26/09/2019); Diretora Substituta do Fórum', 2),
  ('3ª Vara Cível — Alexandre Meinberg Ceroy (Ato de Remoção Nº 1346 de 26/10/2023)', 3),
  ('4ª Vara Cível — Carlos Augusto Ferrari (Ato de Promoção Nº 329 de 12/04/2018)', 4),
  ('1ª Vara Criminal — Douglas Bernardes Romão (Ato de Remoção Nº 1092 de 14/09/2017)', 5),
  ('2ª Vara Criminal — Marcelo Sousa Melo Bento de Resende (Ato de Promoção Nº 1511 de 14/11/2019)', 6),
  ('3ª Vara Criminal — Luiz Antonio Muniz Rocha (Ato de Remoção Nº 1563 de 13/11/2025)', 7),
  ('Juizados Especiais — Jeverson Luiz Quintieri (Ato de Remoção Nº 1573 de 13/11/2025)', 8)
) AS x(nome, ord)
WHERE c.codigo = 6;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Ítalo Osvaldo Alves da Silva (Ato de Remoção Nº 549 de 24/04/2025)', 1),
  ('2ª Vara — Joseane Carla Ribeiro Viana Quinto Antunes (Ato de Remoção Nº 1305 de 26/11/2020); Diretora Substituta do Fórum', 2),
  ('3ª Vara — Elmo Lamoia de Moraes (Ato de Remoção Nº 1446 de 26/09/2025)', 3),
  ('4ª Vara — Raissa da Silva Santos Amaral (Ato de Remoção Nº 92 de 12/02/2026)', 4),
  ('1ª Vara Criminal — José Eduardo Mariano (Ato de Remoção Nº 1202 de 14/09/2023); Diretor do Fórum', 5),
  ('2ª Vara Criminal — Antonio Carlos Pereira de Sousa Junior (Ato de Remoção Nº 1096 de 25/10/2024)', 6),
  ('3ª Vara Criminal — Lucelia Oliveira Vizzotto (Ato de Remoção Nº 258 de 23/01/2025)', 7),
  ('4ª Vara Criminal — Vinicius Paiva Galhardo (Ato de Remoção Nº 256 de 26/03/2026)', 8),
  ('Juizados Especiais — Daiene Vaz Carvalho Goulart (Ato de Promoção Nº 1201 de 14/09/2023), com 2º Juizado Especial de Várzea Grande (Portaria nº 1523 de 29/09/2025)', 9)
) AS x(nome, ord)
WHERE c.codigo = 7;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Civel — André Luciano Costa Gahyva (Ato de Remoção Nº 248 de 22/03/2022); Juiz Eleitoral - Substituto, Diretor do Fórum', 1),
  ('2ª Vara Cível — Raul Lara Leite (Ato de Remoção Nº 471 de 29/04/2024); Juiz Eleitoral, Diretor Substituto do Fórum', 2),
  ('3ª Vara — VARA SUSPENSA', 3),
  ('4ª Vara — VARA SUSPENSA', 4),
  ('Vara Criminal (Antiga 2ª Vara Cível) — Janaína Cristina de Almeida (Ato de Promoção Nº 1203 de 14/09/2023)', 5),
  ('Vara Criminal — VARA SUSPENSA', 6)
) AS x(nome, ord)
WHERE c.codigo = 8;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Jean Paulo Leão Rufino (Ato de Remoção Nº 1525 de 14/12/2023)', 1),
  ('2ª Vara Cível — Ricardo Nicolino de Castro (Ato de Remoção Nº 1528 de 14/12/2023)', 2),
  ('3ª Vara Cível — Evandro Juarez Rodrigues (Ato de Remoção Nº 1293 de 09/10/2023); Diretor do Fórum', 3),
  ('4ª Vara Cível — Glauber Lingiardi Strachicini (Ato de Remoção Nº 1666 de 11/12/2025)', 4),
  ('1ª Vara Criminal — Conrado Machado Simão (Ato de Remoção Nº 1411 de 13/11/2023)', 5),
  ('2ª Vara Criminal — Fabio Petengill (Ato de Remoção Nº 1350 de 26/10/2023); Diretor Substituto do Fórum', 6),
  ('Juizados Especiais — Maurício Alexandre Ribeiro (Ato de Remoção Nº 1467 de 24/11/2023)', 7)
) AS x(nome, ord)
WHERE c.codigo = 9;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Fabrício Sávio da Veiga Carlota (Ato de Remoção Nº 1471 de 24/11/2023); Diretor Substituto do Fórum', 1),
  ('2ª Vara — Patrícia Cristiane Moreira (Ato de Promoção Nº 997 de 10/08/2017)', 2),
  ('3ª Vara — Alexandre Delicato Pampado (Ato de Remoção Nº 1097 de 25/10/2024); Diretor do Fórum', 3),
  ('4ª Vara — Lidiane de Almeida Anastácio Pampado (Ato de Remoção Nº 1420 de 13/11/2023)', 4),
  ('1ª Vara Criminal — Luciana Braga Simão Tomazetti (Ato de Remoção Nº 1228 de 09/12/2024)', 5),
  ('2ª Vara Criminal — Roger Augusto Bim Donega (Ato de Remoção Nº 1308 de 26/11/2020)', 6),
  ('Juizados Especiais — Eviner Valério (Ato de Promoção Nº 210/04/TJ de 02/07/2004)', 7)
) AS x(nome, ord)
WHERE c.codigo = 10;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Paula Saide Biagi Messen Mussi Casagrande (Ato de Promoção Nº 996 de 10/08/2017); Diretora Substituta do Fórum', 1),
  ('2ª Vara Cível — Silvia Renata Anffe Souza Alves de Moura (Ato de Promoção Nº 656 de 20/04/2017); Afastado das Funções (Decisão Órgão Especial) de 27/11/2025 a 27/11/2026 (Afastado das Funções) · Subst.: - Lener Leopoldo da Silva Coelho - Portaria Nº 1976 de 15/12/2025 como Juiz Cooperador, Titularidade em Juizados Especiais de Sorriso (Entrância Única);', 2),
  ('3ª Vara Cível — Fabio Alves Cardoso (Ato de Remoção Nº 1570 de 14/11/2025)', 3),
  ('4ª Vara Cível — Anderson Candiotto (Ato de Remoção Nº 1353 de 26/10/2023); Afastado das Funções (Decisão Órgão Especial) de 22/05/2025 a 31/12/2026 (Afastado das Funções) · Subst.: - Francisco Rogério Barros - Portaria Nº 738 de 23/05/2025, Titularidade em 1ª Vara Esp. da Fazenda Pública de Rondonópolis (Entrância Única);', 4),
  ('5ª Vara Cível — Emanuelle Chiaradia Navarro Mano (Ato de Remoção Nº 1425 de 13/11/2023); Juíza Eleitoral, Diretora do Fórum', 5),
  ('1ª Vara Criminal — Rafael Depra Panichella (Ato de Remoção Nº 1475 de 24/11/2023)', 6),
  ('2ª Vara Criminal — Arthur Moreira Pedreira de Albuquerque (Ato de Remoção Nº 443 de 27/03/2025); Juiz Eleitoral', 7),
  ('Juizados Especiais — Lener Leopoldo da Silva Coelho (Ato de Promoção Nº 1205 de 14/09/2023), com 2ª Vara Cível de Sorriso como Juiz Cooperador (Portaria nº 1976 de 15/12/2025)', 8)
) AS x(nome, ord)
WHERE c.codigo = 11;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Angela Maria Janczeski Goes (Ato de Remoção Nº 36 de 22/01/2026)', 1),
  ('2ª Vara Cível — Raiza Vitoria de Castro Rego Bastos Gonzaga (Ato de Remoção Nº 375 de 27/02/2025)', 2),
  ('3ª Vara Cível — Anderson Gomes Junqueira (Ato de Promoção Nº 860 de 30/07/2015); Diretor Substituto do Fórum', 3),
  ('4ª Vara Cível — Diego Hartmann (Ato de Remoção Nº 256 de 23/01/2025); Diretor do Fórum', 4),
  ('5ª Vara Cível — Vagner Dupim Dias (Ato de Remoção Nº 35 de 22/01/2026)', 5),
  ('1ª Vara Criminal — Ricardo Frazon Menegucci (Ato de Remoção Nº 255 de 23/01/2025)', 6),
  ('2ª Vara Criminal — Suelen Barizon Hartmann (Ato de Promoção Nº 1209 de 14/09/2023) · Subst.: - Cristhiane Trombini Puia Baggio - Portaria Nº 31 de 19/03/2026 como Juíza Cooperadora, com Núcleo de Atuação Estratégica - NAE de Cuiabá (Portaria nº 103 de 08/01/2025), com Núcleo de Justiça Digital dos Juizados Especiais de Cuiabá como Juíza Cooperadora (Portaria nº 328 de 27/02/2026) e , Titularidade em 3ª Vara Criminal de Rondonópolis (Entrância Única);', 7),
  ('Juizados Especiais — Marina Dantas Pereira (Ato de Remoção Nº 1571 de 13/11/2025)', 8)
) AS x(nome, ord)
WHERE c.codigo = 12;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara Cível — Jean Louis Maia Dias (Ato de Remoção Nº 94 de 12/02/2026)', 1),
  ('2ª Vara Cível — Rafaella Karlla de Oliveira Barbosa (Ato de Remoção Nº 1425 de 25/09/2025); Juíza Eleitoral, Diretora Substituta do Fórum', 2),
  ('1ª Vara Criminal — Caio Almeida Neves Martins (Ato de Remoção Nº 1660 de 11/12/2025); Diretor do Fórum', 3),
  ('2ª Vara Criminal — Daiane Marilyn Vaz (Ato de Promoção Nº 1.066 de 22/09/2022)', 4)
) AS x(nome, ord)
WHERE c.codigo = 13;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Daniel de Sousa Campos (Ato de Remoção Nº 1344 de 26/10/2023); Juiz Eleitoral, Diretor do Fórum', 1),
  ('2ª Vara — Ricardo Garcia Maziero (Ato de Remoção Nº 1423 de 25/09/2025); Juiz Eleitoral, Diretor Substituto do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 14;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Sílvio Mendonça Ribeiro Filho (Ato de Remoção Nº 291 de 03/04/2018); Diretor do Fórum', 1),
  ('2ª Vara — Arom Olímpio Pereira (Ato de Remoção Nº 1088 de 14/09/2017); Diretor Substituto do Fórum', 2),
  ('3ª Vara — V A G A · Subst.: - Antonio Dias de Souza Neto - Portaria Nº 135 de 23/01/2026 como Juiz Substituto;', 3)
) AS x(nome, ord)
WHERE c.codigo = 15;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Bruno César Singulani França (Ato de Remoção Nº 1347 de 26/10/2023); Diretor do Fórum', 1),
  ('2ª Vara — Fabrício Savazzi Bertoncini (Ato de Remoção Nº 1661 de 11/12/2025); Diretor Substituto do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 16;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Carlos Eduardo de Moraes e Silva (Ato de Remoção Nº 1468 de 24/11/2023); Juiz Eleitoral, Diretor do Fórum', 1),
  ('2ª Vara — Alex Ferreira Dourado (Ato de Remoção Nº 42 de 22/01/2026); (Feitos Cíveis), Diretor Substituto do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 17;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Leonisio Salles de Abreu Junior (Ato de Promoção Nº 1026 de 24/08/2017); Diretor do Fórum', 1),
  ('2ª Vara — Renato José de Almeida Costa Filho (Ato de Promoção Nº 133 de 04/03/2022); Diretor Substituto do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 18;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Erika Cristina Camilo Camin (Ato de Remoção Nº 1527 de 14/12/2023), com 3ª Vara de Colíder (Portaria nº 500 de 01/04/2026); Diretora Substituta do Fórum', 1),
  ('2ª Vara — Laio Portes Sthel (Ato de Remoção Nº 1428 de 25/09/2025); designado para 1ª Vara Cível de Sinop (Não Cumulativa) · Subst.: - Nathália de Assis Camargo Franco - Portaria Nº 481 de 30/03/2026 como Juíza Substituta;', 2),
  ('3ª Vara — Humberto Resende Costa (Ato de Remoção Nº 1566 de 13/11/2025), com Vara Única de Nova Canaã do Norte (Portaria nº 482 de 30/03/2026); Diretor do Fórum · Subst.: - Erika Cristina Camilo Camin - Portaria Nº 500 de 01/04/2026, Titularidade em 1ª Vara de Colíder (Entrância Única);', 3)
) AS x(nome, ord)
WHERE c.codigo = 19;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — V A G A · Subst.: - Magno Batista da Silva - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1),
  ('2ª Vara — V A G A · Subst.: - Pedro Henrique de Deus Moreira - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor Substituto do Fórum;', 2)
) AS x(nome, ord)
WHERE c.codigo = 20;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Fernando Kendi Ishikawa (Ato de Remoção Nº 1568 de 13/11/2025); Juiz Eleitoral, Diretor do Fórum', 1),
  ('2ª Vara — Fernanda Mayumi Kobayashi (Ato de Remoção Nº 1665 de 11/12/2025)', 2),
  ('3ª Vara — Ednei Ferreira dos Santos (Ato de Promoção Nº 302 de 26/01/2017); Diretor Substituto do Fórum', 3)
) AS x(nome, ord)
WHERE c.codigo = 21;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — V A G A · Subst.: - Marco Antonio Luz de Amorim - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, com 4ª Vara Cível de Sinop como Juiz Substituto (Portaria nº 433 de 19/03/2026), Diretor do Fórum;', 1),
  ('2ª Vara — V A G A · Subst.: - Isabela Ramos Frutuoso Delmondes - Portaria Nº 135 de 23/01/2026 como Juíza Substituta, Diretora Substituta do Fórum;', 2),
  ('3ª Vara — V A G A · Subst.: - Bruno Guerra Sant''Anna Deliberato - Portaria Nº 135 de 23/01/2026 como Juiz Substituto;', 3)
) AS x(nome, ord)
WHERE c.codigo = 22;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — V A G A · Subst.: - Ana Flávia Martins François - Portaria Nº 135 de 23/01/2026 como Juíza Substituta, Diretora do Fórum;', 1),
  ('2ª Vara — V A G A · Subst.: - Lais Paranhos Pita - Portaria Nº 135 de 23/01/2026 como Juíza Substituta;', 2),
  ('3ª Vara — V A G A · Subst.: - Victor Valarini - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor Substituto do Fórum;', 3)
) AS x(nome, ord)
WHERE c.codigo = 23;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Patrick Coelho Campos Gappo (Ato de Remoção Nº 1668 de 11/12/2025); Diretor Substituto do Fórum', 1),
  ('2ª Vara — Dimitri Teixeira Moreira Dos Santos (Ato de Remoção Nº 93 de 12/02/2026), com Vara Única de Araputanga (Portaria nº 268 de 19/02/2026); Juiz Eleitoral', 2),
  ('3ª Vara — Anderson Fernandes Vieira (Ato de Remoção Nº 1431 de 25/09/2025); Diretor do Fórum', 3)
) AS x(nome, ord)
WHERE c.codigo = 24;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Paula Tathiana Pinheiro Jampaulo (Ato de Remoção Nº 1435 de 25/09/2025) · Subst.: - Thais d''Eça Morais - Portaria Nº 378 de 05/03/2026 como Juíza Cooperadora;', 1),
  ('2ª Vara — Luciana de Souza Cavar Moretti (Ato de Promoção Nº 1245 de 19/11/2015); Diretora Substituta do Fórum', 2),
  ('3ª Vara — Ana Helena Alves Porcel Ronkoski (Ato de Remoção Nº 896 de 13/07/2017); Diretora do Fórum', 3)
) AS x(nome, ord)
WHERE c.codigo = 25;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Tabatha Tosetto (Ato de Remoção Nº 1420 de 25/09/2025); Juíza Eleitoral, Diretora do Fórum', 1),
  ('2ª Vara — Silvana Fleury Curado (Ato de Remoção Nº 1569 de 13/11/2025); Diretora Substituta do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 26;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — V A G A · Subst.: - Tiago Gonçalves Dos Santos - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor Substituto do Fórum;', 1),
  ('2ª Vara — Raiane Santos Arteman Dall''Acqua (Ato de Remoção Nº 1426 de 25/09/2025); Juíza Eleitoral, Diretora do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 27;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Guilherme Leite Roriz (Ato de Remoção Nº 41 de 22/01/2026); Diretor do Fórum', 1),
  ('2ª Vara — Joao Zibordi Lara (Ato de Remoção Nº 38 de 22/01/2026); Juiz Eleitoral, Diretor Substituto do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 28;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Marcelo Ferreira Botelho (Ato de Remoção Nº 1438 de 25/09/2025); Diretor Substituto do Fórum', 1),
  ('2ª Vara — V A G A · Subst.: - Hugo Fernando Men Lopes - Portaria Nº 135 de 23/01/2026 como Juiz Substituto;', 2),
  ('3ª Vara — Djessica Giseli Kuntzer (Ato de Remoção Nº 709 de 25/07/2024); Diretora do Fórum', 3)
) AS x(nome, ord)
WHERE c.codigo = 29;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — V A G A · Subst.: - Lessandro Réus Barbosa - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor Substituto do Fórum;', 1),
  ('2ª Vara — V A G A · Subst.: - Ana Carolina Pelicioni da Silva Volkers - Portaria Nº 135 de 23/01/2026 como Juíza Substituta, Diretora do Fórum;', 2),
  ('3ª Vara — V A G A · Subst.: - Nelson Luiz Pereira Júnior - Portaria Nº 135 de 23/01/2026 como Juiz Substituto;', 3)
) AS x(nome, ord)
WHERE c.codigo = 30;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — VARA SUSPENSA', 1),
  ('2ª Vara — Darwin de Souza Pontes (Ato de Remoção Nº 876 de 25/07/2019); Juiz Eleitoral, Diretor do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 31;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — Raisa Tavares Pessoa Nicolau (Ato de Remoção Nº 1530 de 14/12/2023); Diretora Substituta do Fórum', 1),
  ('2ª Vara — Pedro Antonio Mattos Schmidt (Ato de Remoção Nº 1423 de 13/11/2023); Diretor do Fórum', 2)
) AS x(nome, ord)
WHERE c.codigo = 32;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — VARA SUSPENSA', 1),
  ('2ª Vara — Ivan Lúcio Amarante (Ato de Promoção Nº 1025 de 24/08/2017); Afastado das Funções (Decisão CNJ) de 14/10/2024 a 31/12/2026 (Afastado das Funções) · Subst.: - Ana Emilia Moreira de Oliveira Gadelha - Portaria Nº 146 de 27/01/2026 como Juíza Substituta, Diretora Substituta do Fórum; - Felipe Barthon Lopez - Portaria Nº 146 de 27/01/2026 como Juiz Substituto, Diretor do Fórum;', 2)
) AS x(nome, ord)
WHERE c.codigo = 33;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Leandro Bozzola Guitarrara - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 34;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Luis Otavio Tonello dos Santos (Ato de Remoção Nº 40 de 22/01/2026); Juiz Eleitoral, Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 35;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Lawrence Pereira Midon (Ato de Promoção Nº 963 de 28/07/2023); Diretor do Fórum, Juiz Eleitoral', 1)
) AS x(nome, ord)
WHERE c.codigo = 36;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Dimitri Teixeira Moreira Dos Santos - Portaria Nº 268 de 19/02/2026, Titularidade em 2ª Vara de Mirassol DOeste (Entrância Única), Juiz Eleitoral, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 37;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Leonardo Lucio Santos (Ato de Remoção Nº 1432 de 25/09/2025); Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 38;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Yago da Silva Sebastião - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 39;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Israel Tibes Wense de Almeida Gomes - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 40;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Michele Cristina Ribeiro de Oliveira (Ato de Remoção Nº 1413 de 25/09/2025); Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 41;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — André Barbosa Guanaes Simões (Ato de Remoção Nº 686/2014/CMAG de 16/10/2014); Diretor do Fórum', 1),
  ('2ª Vara — Maria Lúcia Prati (Ato de Promoção Nº 856 de 30/07/2015); Diretora Substituta do Fórum', 2),
  ('3ª Vara — Caroline Schneider Guanaes Simões (Ato de Remoção Nº 687/2014/CMAG de 16/10/2014)', 3)
) AS x(nome, ord)
WHERE c.codigo = 42;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Thatiana dos Santos (Portaria Nº 232/2014/PRES de 27/06/2014); Diretora do Fórum, Juíza Eleitoral', 1)
) AS x(nome, ord)
WHERE c.codigo = 43;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - José Dos Santos Ramalho Júnior - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 44;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Gezicler Luiza Sossanovicz Artilheiro (Ato de Remoção Nº 1414 de 25/09/2025); Juíza Eleitoral, Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 45;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Amanda Pereira Leite Dias (Ato de Remoção Nº 1663 de 11/12/2025); Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 46;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Fernando Akio Maeda (Ato de Remoção Nº 1664 de 11/12/2025); Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 47;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Guilherme Carlos Kotovicz (Ato de Promoção Nº 965 de 28/07/2023); Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 48;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Aroldo José Zonta Burgarelli (Ato de Remoção Nº 335 de 12/04/2018), com 2ª Vara Cível de Rondonópolis (Portaria nº 77 de 21/01/2026); Diretor do Fórum, Juiz Eleitoral', 1)
) AS x(nome, ord)
WHERE c.codigo = 49;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Edson Carlos Wrubel Junior (Ato de Promoção Nº 974 de 28/07/2023), com Vara Especializada da Fazenda Pública de Sinop (Portaria nº 1914 de 05/12/2025); Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 50;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Romeu da Cunha Gomes (Ato de Remoção Nº 43 de 22/01/2026); Juiz Eleitoral, Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 51;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Louisa Rachel Medeiros Florentino Imperador (Ato de Remoção Nº 1430 de 26/09/2025); Diretora do Fórum · Subst.: - Victor Hugo Sousa Santos - Portaria Nº 269 de 19/02/2026 como Juiz Substituto, com Vara Única de Vila Bela da Santíssima Trindade como Juiz Substituto (Portaria nº 135 de 23/01/2026);', 1)
) AS x(nome, ord)
WHERE c.codigo = 52;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Alcindo Peres da Rosa (Ato de Remoção Nº 1298 de 04/12/2015); Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 53;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Francisco Barbosa Júnior - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 54;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Natalia Paranzini Gorni Janene (Ato de Remoção Nº 39 de 22/01/2026); (Feitos Criminais), Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 55;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Daniel Campos Silva de Siqueira (Ato de Remoção Nº 1296 de 09/10/2023); Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 56;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Lorena Amaral Malhado (Ato de Remoção Nº 1297 de 09/10/2023); Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 57;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Humberto Resende Costa - Portaria Nº 482 de 30/03/2026, Titularidade em 3ª Vara de Colíder (Entrância Única), Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 58;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Taynã Cristine Silva Araujo - Portaria Nº 135 de 23/01/2026 como Juíza Substituta, Diretora do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 59;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Izabele Balbinotti - Portaria Nº 135 de 23/01/2026 como Juíza Substituta, Diretora do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 60;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Danilo Marques Ribeiro Alves - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 61;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Dante Rodrigo Aranha da Silva (Ato de Remoção Nº 1473 de 24/11/2023); Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 62;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Márcio Rogério Martins (Portaria Nº 232/2014/PRES de 27/06/2014); Diretor do Fórum, Juiz Eleitoral', 1)
) AS x(nome, ord)
WHERE c.codigo = 63;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Kátia Rodrigues Oliveira (Portaria Nº 523 de 28/08/2015); Juíza Eleitoral, Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 64;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Thiago Rais de Castro - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 65;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: Em Escala Automática de Substituição pela Unidade [Vara Única de São José dos Quatro Marcos] *', 1)
) AS x(nome, ord)
WHERE c.codigo = 66;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Thalles Nóbrega Miranda Rezende de Britto (Portaria Nº 514 de 04/09/2017); Diretor do Fórum, Juiz Eleitoral', 1)
) AS x(nome, ord)
WHERE c.codigo = 67;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Laís Baptista Trindade - Portaria Nº 135 de 23/01/2026 como Juíza Substituta, Diretora do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 68;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Luciana Sittinieri Leon (Ato de Remoção Nº 1421 de 25/09/2025); Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 69;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Marilia Augusto de Oliveira Plaza (Ato de Remoção Nº 1669 de 11/12/2025); Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 70;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Alexandre Paulichi Chiovitti (Ato de Remoção Nº 1292 de 04/12/2015), com 2ª Vara Criminal de Cuiabá como Juiz Cooperador (Portaria nº 1375 de 19/11/2024); Juiz Eleitoral, Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 71;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('1ª Vara — VARA SUSPENSA', 1),
  ('2ª Vara — V A G A · Subst.: - Raphael Alves Oldemburg - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 2)
) AS x(nome, ord)
WHERE c.codigo = 72;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Marcos André da Silva (Ato de Remoção Nº 538 de 02/05/2023); Juiz Eleitoral, Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 73;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Luiz Guilherme Carvalho Guimaraes (Ato de Remoção Nº 1412 de 25/09/2025); Juiz Eleitoral, Diretor do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 74;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Iron Silva Muniz - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 75;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Patricia Bedin (Ato de Remoção Nº 1418 de 25/09/2025); Diretora do Fórum', 1)
) AS x(nome, ord)
WHERE c.codigo = 76;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Iorran Damasceno Oliveira - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 77;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — Victor Lima Pinto Coelho (Ato de Remoção Nº 293 de 31/03/2022); Diretor do Fórum, Juiz Eleitoral', 1)
) AS x(nome, ord)
WHERE c.codigo = 78;

INSERT INTO public.liminar_varas_tjmt (comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)
SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text
FROM public.liminar_comarcas_tjmt c,
(VALUES
  ('Vara Única — V A G A · Subst.: - Victor Hugo Sousa Santos - Portaria Nº 135 de 23/01/2026 como Juiz Substituto, com Vara Única de Jauru como Juiz Substituto (Portaria nº 269 de 19/02/2026), Diretor do Fórum;', 1)
) AS x(nome, ord)
WHERE c.codigo = 79;
