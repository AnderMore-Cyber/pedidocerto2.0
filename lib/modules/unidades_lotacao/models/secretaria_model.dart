class SecretariaModel {
  final String? id;
  final String? governoId;
  final String nome;
  final String? sigla;
  final String? descricao;
  /// `padrao` = adjuntas + unidades; `centro_logistico` = filhos são galpões.
  final String? organogramaModo;

  SecretariaModel({
    this.id,
    this.governoId,
    required this.nome,
    this.sigla,
    this.descricao,
    this.organogramaModo,
  });

  factory SecretariaModel.fromJson(Map<String, dynamic> json) {
    return SecretariaModel(
      id: json['id'] as String?,
      governoId: json['governo_id'] as String?,
      nome: json['nome'] as String,
      sigla: json['sigla'] as String?,
      descricao: json['descricao'] as String?,
      organogramaModo: json['organograma_modo'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'governo_id': governoId,
        'nome': nome,
        'sigla': sigla,
        'descricao': descricao,
        'organograma_modo': organogramaModo ?? 'padrao',
      };

  /// Centro logístico: organograma com **galpões** em vez de adjunta/unidade.
  bool get isCentroLogisticoOrganograma {
    if (organogramaModo == 'centro_logistico') return true;
    final n = nome.toLowerCase();
    return n.contains('centro log') &&
        (n.contains('armazenamento') || n.contains('distribui'));
  }
}
