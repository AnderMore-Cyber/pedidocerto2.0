/// Comarca do TJMT (tabela de apoio ao cadastro de liminar).
class LiminarComarcaTjmt {
  const LiminarComarcaTjmt({
    required this.id,
    required this.codigo,
    required this.nome,
    required this.categoria,
  });

  final String id;
  final int codigo;
  final String nome;
  /// `entrancia_unica` | `comarca_nao_instalada`
  final String categoria;

  String get rotulo => '${codigo.toString().padLeft(2, '0')} - $nome';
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
}
