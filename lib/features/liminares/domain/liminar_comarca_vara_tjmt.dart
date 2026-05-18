/// Comarca do TJMT (tabela de apoio ao cadastro de liminar).
class LiminarComarcaTjmt {
  const LiminarComarcaTjmt({
    required this.id,
    required this.codigo,
    required this.nome,
    required this.categoria,
    this.latitude,
    this.longitude,
  });

  final String id;
  final int codigo;
  final String nome;
  /// `entrancia_unica` | `comarca_nao_instalada`
  final String categoria;

  /// Graus decimais WGS84 (mapas / Looker Studio).
  final double? latitude;

  /// Graus decimais WGS84 (mapas / Looker Studio).
  final double? longitude;

  String get rotulo => '${codigo.toString().padLeft(2, '0')} - $nome';

  bool get temCoordenadasMapa =>
      latitude != null && longitude != null;
}

/// Vara / juizado vinculado a uma comarca (TJMT).
class LiminarVaraTjmt {
  const LiminarVaraTjmt({
    required this.id,
    required this.comarcaId,
    required this.nome,
    required this.sortOrder,
    this.endereco,
    this.cidadeUfCep,
    this.telefones,
    this.email,
    this.horarioFuncionamento,
    this.ehPlantao = false,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String comarcaId;
  final String nome;
  final int sortOrder;
  final String? endereco;
  final String? cidadeUfCep;
  final String? telefones;
  final String? email;
  final String? horarioFuncionamento;
  /// Vara em regime de plantão (exibe nas listagens / cadastro).
  final bool ehPlantao;

  /// Graus decimais WGS84 do endereço da vara (prioridade sobre comarca nos mapas).
  final double? latitude;

  /// Graus decimais WGS84 do endereço da vara (prioridade sobre comarca nos mapas).
  final double? longitude;

  bool get temCoordenadasMapa =>
      latitude != null && longitude != null;
}

/// Agregação para painel administrativo (quantidade de liminares por jurisdição textual).
class LiminarContagemPorComarcaVara {
  const LiminarContagemPorComarcaVara({
    required this.comarca,
    required this.vara,
    required this.total,
  });

  final String comarca;
  final String vara;
  final int total;
}
