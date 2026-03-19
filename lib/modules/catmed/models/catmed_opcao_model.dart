/// Opção de domínio para classificações externas CATMED (conservação, atenção, classe terapêutica).
class CatmedOpcaoModel {
  final String id;
  final String nome;
  final String? nomeNormalizado;

  CatmedOpcaoModel({
    required this.id,
    required this.nome,
    this.nomeNormalizado,
  });

  factory CatmedOpcaoModel.fromJson(Map<String, dynamic> json) {
    return CatmedOpcaoModel(
      id: json['id'] as String,
      nome: json['nome'] as String? ?? '',
      nomeNormalizado: json['nome_normalizado'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        if (nomeNormalizado != null) 'nome_normalizado': nomeNormalizado,
      };
}

/// Indica conservação termolábil (exibe ícone de gelo na UI).
bool catmedConservacaoEhTermolabil(String? nome) {
  if (nome == null || nome.isEmpty) return false;
  final n = nome.toLowerCase().replaceAll('á', 'a').replaceAll('í', 'i');
  return n.contains('termolabil');
}
