// Fonte única para mock e referência (espelha seeds SQL em supabase/migrations).
// Ordem = codigo 01–85 conforme tabela TJMT.

import '../domain/liminar_comarca_vara_tjmt.dart';

/// (codigo, nome, categoriaDb)
const List<(int, String, String)> kComarcasTjmtTuplas = [
  (1, 'Cuiabá', 'entrancia_unica'),
  (2, 'Rondonópolis', 'entrancia_unica'),
  (3, 'Sinop', 'entrancia_unica'),
  (4, 'Várzea Grande', 'entrancia_unica'),
  (5, 'Alta Floresta', 'entrancia_unica'),
  (6, 'Barra do Garças', 'entrancia_unica'),
  (7, 'Cáceres', 'entrancia_unica'),
  (8, 'Diamantino', 'entrancia_unica'),
  (9, 'Lucas do Rio Verde', 'entrancia_unica'),
  (10, 'Primavera do Leste', 'entrancia_unica'),
  (11, 'Sorriso', 'entrancia_unica'),
  (12, 'Tangará da Serra', 'entrancia_unica'),
  (13, 'Água Boa', 'entrancia_unica'),
  (14, 'Alto Araguaia', 'entrancia_unica'),
  (15, 'Barra do Bugres', 'entrancia_unica'),
  (16, 'Campo Novo do Parecis', 'entrancia_unica'),
  (17, 'Canarana', 'entrancia_unica'),
  (18, 'Chapada dos Guimarães', 'entrancia_unica'),
  (19, 'Colíder', 'entrancia_unica'),
  (20, 'Comodoro', 'entrancia_unica'),
  (21, 'Jaciara', 'entrancia_unica'),
  (22, 'Juara', 'entrancia_unica'),
  (23, 'Juína', 'entrancia_unica'),
  (24, 'Mirassol D\'Oeste', 'entrancia_unica'),
  (25, 'Nova Mutum', 'entrancia_unica'),
  (26, 'Nova Xavantina', 'entrancia_unica'),
  (27, 'Paranatinga', 'entrancia_unica'),
  (28, 'Peixoto de Azevedo', 'entrancia_unica'),
  (29, 'Pontes e Lacerda', 'entrancia_unica'),
  (30, 'Porto Alegre do Norte', 'entrancia_unica'),
  (31, 'Poxoréu', 'entrancia_unica'),
  (32, 'São José do Rio Claro', 'entrancia_unica'),
  (33, 'Vila Rica', 'entrancia_unica'),
  (34, 'Alto Garças', 'entrancia_unica'),
  (35, 'Alto Taquari', 'entrancia_unica'),
  (36, 'Apiacás', 'entrancia_unica'),
  (37, 'Araputanga', 'entrancia_unica'),
  (38, 'Arenápolis', 'entrancia_unica'),
  (39, 'Aripuanã', 'entrancia_unica'),
  (40, 'Brasnorte', 'entrancia_unica'),
  (41, 'Campinápolis', 'entrancia_unica'),
  (42, 'Campo Verde', 'entrancia_unica'),
  (43, 'Cláudia', 'entrancia_unica'),
  (44, 'Colniza', 'entrancia_unica'),
  (45, 'Cotriguaçu', 'entrancia_unica'),
  (46, 'Dom Aquino', 'entrancia_unica'),
  (47, 'Feliz Natal', 'entrancia_unica'),
  (48, 'Guarantã do Norte', 'entrancia_unica'),
  (49, 'Guiratinga', 'entrancia_unica'),
  (50, 'Itaúba', 'entrancia_unica'),
  (51, 'Itiquira', 'entrancia_unica'),
  (52, 'Jauru', 'entrancia_unica'),
  (53, 'Juscimeira', 'entrancia_unica'),
  (54, 'Marcelândia', 'entrancia_unica'),
  (55, 'Matupá', 'entrancia_unica'),
  (56, 'Nobres', 'entrancia_unica'),
  (57, 'Nortelândia', 'entrancia_unica'),
  (58, 'Nova Canaã do Norte', 'entrancia_unica'),
  (59, 'Nova Monte Verde', 'entrancia_unica'),
  (60, 'Nova Ubiratã', 'entrancia_unica'),
  (61, 'Novo São Joaquim', 'entrancia_unica'),
  (62, 'Paranaíta', 'entrancia_unica'),
  (63, 'Pedra Preta', 'entrancia_unica'),
  (64, 'Poconé', 'entrancia_unica'),
  (65, 'Porto dos Gaúchos', 'entrancia_unica'),
  (66, 'Porto Esperidião', 'entrancia_unica'),
  (67, 'Querência', 'entrancia_unica'),
  (68, 'Ribeirão Cascalheira', 'entrancia_unica'),
  (69, 'Rio Branco', 'entrancia_unica'),
  (70, 'Rosário Oeste', 'entrancia_unica'),
  (71, 'Sto Antônio do Leverger', 'entrancia_unica'),
  (72, 'S. Félix do Araguaia', 'entrancia_unica'),
  (73, 'S. José dos Quatro Marcos', 'entrancia_unica'),
  (74, 'Sapezal', 'entrancia_unica'),
  (75, 'Tabaporã', 'entrancia_unica'),
  (76, 'Tapurah', 'entrancia_unica'),
  (77, 'Terra Nova do Norte', 'entrancia_unica'),
  (78, 'Vera', 'entrancia_unica'),
  (79, 'Vila Bela da SS. Trindade', 'entrancia_unica'),
  (80, 'Confresa', 'comarca_nao_instalada'),
  (81, 'Nova Brasilândia', 'comarca_nao_instalada'),
  (82, 'Nova Olímpia', 'comarca_nao_instalada'),
  (83, 'Torixoréu', 'comarca_nao_instalada'),
  (84, 'Ipiranga do Norte', 'comarca_nao_instalada'),
  (85, 'Itanhangá', 'comarca_nao_instalada'),
];

typedef _LiminarVaraTjmtSeedRow = ({
  int ordem,
  String nome,
  String? endereco,
  String? cidadeUfCep,
  String? telefones,
  String? email,
  String? horario,
});

List<LiminarVaraTjmt> _liminarVarasTjmtDesdeRows(
  String comarcaId,
  List<_LiminarVaraTjmtSeedRow> rows,
) =>
    [
      for (final r in rows)
        LiminarVaraTjmt(
          id: '$comarcaId-vara-${r.ordem}',
          comarcaId: comarcaId,
          nome: r.nome,
          sortOrder: r.ordem,
          endereco: r.endereco,
          cidadeUfCep: r.cidadeUfCep,
          telefones: r.telefones,
          email: r.email,
          horarioFuncionamento: r.horario,
        ),
    ];

/// Varas da comarca Cuiabá (codigo 1) — ordem institucional informada pelo TJMT.
List<LiminarVaraTjmt> varasCuiabaMock(String comarcaId) {
  const rows = <_LiminarVaraTjmtSeedRow>[
    (
      ordem: 1,
      nome: 'Fórum Desembargador José Vidal',
      endereco: 'Av. Des. Milton Figueiredo Ferreira Mendes, s/nº - Centro Político Administrativo',
      cidadeUfCep: 'Cuiabá - MT - 78049-075',
      telefones: '(65) 3648-6000',
      email: null,
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 2,
      nome: '1º Juizado Especial Cível de Cuiabá',
      endereco: 'Av. Historiador Rubens de Mendonça, nº 1894 - Bosque da Saúde',
      cidadeUfCep: 'Cuiabá - MT - 78050-000',
      telefones: '(65) 3313-8000 - (65) 3313-8008',
      email: 'primeiro.jec.cuiaba@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 3,
      nome: '2º Juizado Especial Cível de Cuiabá',
      endereco: 'Av. Historiador Rubens de Mendonça, nº 1894 - Bosque da Saúde',
      cidadeUfCep: 'Cuiabá - MT - 78050-000',
      telefones: '(65) 3313-8000 - (65) 3313-8008',
      email: 'segundo.jec.cuiaba@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 4,
      nome: '3º Juizado Especial Cível de Cuiabá - Complexo Miranda Reis',
      endereco: 'Rua Miranda Reis, nº 441 - Poção',
      cidadeUfCep: 'Cuiabá - MT - 78015-640',
      telefones: '(65) 3313-9800',
      email: 'terceiro.jec.cuiaba@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 5,
      nome: '4º Juizado Especial Cível de Cuiabá',
      endereco: '(Edifício Des. José Vidal - Fórum de Cuiabá) - Centro Político Administrativo',
      cidadeUfCep: 'Cuiabá - MT - 78050-970',
      telefones: '(65) 3648-6555 - (65) 3648-6556',
      email: 'quarto.jec.cuiaba@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 6,
      nome: '5º Juizado Especial Cível de Cuiabá',
      endereco: '(Edifício Des. José Vidal - Fórum de Cuiabá) - Centro Político Administrativo',
      cidadeUfCep: 'Cuiabá - MT - 78050-970',
      telefones: '(65) 3648-6625 - (65) 3648-6628',
      email: 'quinto.jec.cuiaba@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 7,
      nome: '6º Juizado Especial Cível de Cuiabá',
      endereco: 'Av. Historiador Rubens de Mendonça, nº 1894 - Bosque da Saúde',
      cidadeUfCep: 'Cuiabá - MT - 78050-000',
      telefones: '(65) 3313-8000',
      email: 'sexto.jec.cuiaba@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 8,
      nome: '8º Juizado Especial Cível de Cuiabá - Complexo Miranda Reis',
      endereco: 'Rua Miranda Reis, nº 441 - Poção',
      cidadeUfCep: 'Cuiabá - MT - 78015-640',
      telefones: '(65) 3313-9800',
      email: 'oitavo.jec.cuiaba@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 9,
      nome: 'Juizado Especial da Fazenda Pública de Cuiabá - Complexo Miranda Reis',
      endereco: 'Rua Miranda Reis, nº 441 - Poção',
      cidadeUfCep: 'Cuiabá - MT - 78015-640',
      telefones: '(65) 3313-9800',
      email: 'cuiaba.jefazenda@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 10,
      nome: 'JUVAM - Juizado Especial Volante Ambiental de Cuiabá',
      endereco: 'Rua Cereja, nº 355 - Bosque da Saúde',
      cidadeUfCep: 'Cuiabá - MT - 78050-080',
      telefones: '(65) 3642-4064',
      email: 'juvam@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 11,
      nome: 'SAI - Serviço de Atendimento Imediato de Cuiabá',
      endereco: 'Av. Getúlio Vargas, nº 450 - Centro Norte',
      cidadeUfCep: 'Cuiabá - MT - 78005-600',
      telefones: '(65) 9982-8282 - (65) 9982-8383',
      email: 'sai@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 7h às 19h',
    ),
    (
      ordem: 12,
      nome: 'Juizado Especial Criminal Unificado do Centro',
      endereco: 'Av. Getúlio Vargas, nº 450 - Centro Norte',
      cidadeUfCep: 'Cuiabá - MT - 78005-600',
      telefones: '(65) 3313-1100 - (65) 3623-7340',
      email: 'je.criminalunificado@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 13,
      nome: 'Juizado da Infância e Juventude',
      endereco: 'Av. Dante Martins de Oliveira, s/nº - Planalto',
      cidadeUfCep: 'Cuiabá - MT - 78058-800',
      telefones: '(65) 3645-8200',
      email: 'jia@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
    (
      ordem: 14,
      nome: 'JEI - Juizado Especial Itinerante de Cuiabá',
      endereco: 'Rua Miranda Reis, nº 441 - Poção',
      cidadeUfCep: 'Cuiabá - MT - 78015-640',
      telefones: '(65) 3313-9800',
      email: 'je.itinerante@tjmt.jus.br',
      horario: 'De segunda a sexta-feira, das 13h às 19h',
    ),
  ];

  return _liminarVarasTjmtDesdeRows(comarcaId, rows);
}

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod2 = [
  (
    ordem: 1,
    nome: 'Fórum de Rondonópolis',
    endereco: 'Rua Rio Branco, n.º 2.299 - Jd. Guanabara',
    cidadeUfCep: 'Rondonópolis - MT - 78710-100',
    telefones: '(66) 3410-6100',
    email: 'roo.forumcivel@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
  (
    ordem: 2,
    nome: 'Juizado Volante Ambiental de Rondonópolis',
    endereco: 'Rua Rio Branco, 2.299 - Jd. Guanabara',
    cidadeUfCep: 'Rondonópolis - MT - 78710-100',
    telefones: '(66) 3410-6100 - (66) 9984-1182',
    email: 'je.rondonopolisjuvam@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod3 = [
  (
    ordem: 1,
    nome: 'Fórum de Sinop',
    endereco: 'Praça dos Três Poderes, 175 - Centro',
    cidadeUfCep: 'Sinop - MT - 78550-138',
    telefones: '(66) 3520-3800',
    email: 'sinop@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod4 = [
  (
    ordem: 1,
    nome: 'Fórum de Várzea Grande',
    endereco: 'Av. Castelo Branco, s/nº - Paço Municipal Couto Magalhães, Centro',
    cidadeUfCep: 'Várzea Grande - MT - 78125-700',
    telefones: '(65) 3688-8400',
    email: 'varzea.grande@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
  (
    ordem: 2,
    nome: 'Vara da Infância e Juventude',
    endereco: 'Av. Castelo Branco, s/nº - Paço Municipal Couto Magalhães, Centro',
    cidadeUfCep: 'Várzea Grande - MT - 78125-700',
    telefones: '(65) 3688-8400',
    email: 'varzea.grande@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
  (
    ordem: 3,
    nome: 'Juizado Especial Cível e Criminal do Cristo Rei',
    endereco: 'Av. Dom Orlando Chaves, 2655 - bloco D, UNIVAG',
    cidadeUfCep: 'Várzea Grande - MT - 78118-000',
    telefones: '(65) 3685-1041',
    email: 'juizado.cristorei@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
  (
    ordem: 4,
    nome: 'Juizado Especial Cível e Criminal do Jardim Glória',
    endereco: 'Av. Castelo Branco, s/nº - Bairro Água Limpa',
    cidadeUfCep: 'Várzea Grande - MT - 78125-700',
    telefones: '(65) 3686-2184 - (65) 3686-2719',
    email: 'juizado.jardimgloria@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod5 = [
  (
    ordem: 1,
    nome: 'Fórum de Alta Floresta',
    endereco: 'Av. Ariosto da Riva, 1.987 - Centro',
    cidadeUfCep: 'Alta Floresta - MT - 78580-000',
    telefones: '(66) 3512-3600',
    email: 'alta.floresta@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod6 = [
  (
    ordem: 1,
    nome: 'Fórum Domingos Sávio Brandão de Lira',
    endereco: 'Rua Francisco Lira, nº 1.051 - Setor Sena Marques',
    cidadeUfCep: 'Barra do Garças - MT - 78600-906',
    telefones: '(66) 3402-4400',
    email: 'barra.garcas@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h (MT)',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod7 = [
  (
    ordem: 1,
    nome: 'Fórum Luiz Marques Ambrósio',
    endereco: 'Rua das maravilhas, s/nº - Cavalhada',
    cidadeUfCep: 'Cáceres - MT - 78200-000',
    telefones: '(65) 3211-1300 - (65) 3222-3456',
    email: 'caceres@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod8 = [
  (
    ordem: 1,
    nome: 'Fórum Desembargador Oscar Travassos',
    endereco: 'Av. Irmão Miguel Abib, s/nº - Jardim Eldorado',
    cidadeUfCep: 'Diamantino - MT - 78400-000',
    telefones: '(65) 3336-1611 - (65) 3336-1629',
    email: 'diamantino@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod9 = [
  (
    ordem: 1,
    nome: 'Fórum de Lucas do Rio Verde',
    endereco: 'Av. Brasil, nº 3183-S - Parque dos Buritis',
    cidadeUfCep: 'Lucas do Rio Verde - MT - 78455-000',
    telefones: '(65) 3548-2100',
    email: 'lucas.rioverde@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod10 = [
  (
    ordem: 1,
    nome: 'Fórum de Primavera do Leste',
    endereco: 'Av. Dom Sebastião Figueiredo, nº 460 - Jardim das Américas',
    cidadeUfCep: 'Primavera do Leste - MT - 78850-000',
    telefones: '(66) 3500-1100',
    email: 'primavera.leste@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

/// Mock / fallback offline para varas TJMT (comarcas com seed no app e no SQL: 1–10).
List<LiminarVaraTjmt> varasTjmtMockParaComarca(String comarcaId) {
  final m = RegExp(r'^tjmt-com-(\d+)$').firstMatch(comarcaId);
  if (m == null) return [];
  final cod = int.parse(m.group(1)!);
  return switch (cod) {
    1 => varasCuiabaMock(comarcaId),
    2 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod2),
    3 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod3),
    4 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod4),
    5 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod5),
    6 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod6),
    7 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod7),
    8 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod8),
    9 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod9),
    10 => _liminarVarasTjmtDesdeRows(comarcaId, _kVarasTjmtCod10),
    _ => <LiminarVaraTjmt>[],
  };
}

/// Seed mock com [comarcaIdReal] (UUID no Supabase ou `tjmt-com-N` no mock).
List<LiminarVaraTjmt> varasTjmtMockParaComarcaComId(String comarcaIdReal, int codigo) {
  final base = varasTjmtMockParaComarca('tjmt-com-$codigo');
  if (base.isEmpty) return [];
  return [
    for (final v in base)
      LiminarVaraTjmt(
        id: '$comarcaIdReal-vara-${v.sortOrder}',
        comarcaId: comarcaIdReal,
        nome: v.nome,
        sortOrder: v.sortOrder,
        endereco: v.endereco,
        cidadeUfCep: v.cidadeUfCep,
        telefones: v.telefones,
        email: v.email,
        horarioFuncionamento: v.horarioFuncionamento,
      ),
  ];
}

List<LiminarComarcaTjmt> comarcasTjmtMock() => [
      for (final t in kComarcasTjmtTuplas)
        LiminarComarcaTjmt(
          id: 'tjmt-com-${t.$1}',
          codigo: t.$1,
          nome: t.$2,
          categoria: t.$3,
        ),
    ];
