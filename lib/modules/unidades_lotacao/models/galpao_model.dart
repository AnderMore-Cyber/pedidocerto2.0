/// Galpão do Centro Logístico (armazenamento / distribuição).
class GalpaoModel {
  GalpaoModel({
    this.id,
    required this.secretariaId,
    required this.numero,
    required this.tipoArmazenamento,
    this.vinculoSecretariaId,
    this.vinculoSuperintendencia,
  });

  final String? id;
  final String secretariaId;
  final String numero;
  final String tipoArmazenamento;
  /// Ex.: Secretaria de Estado de Saúde (quem “usa” o armazenamento).
  final String? vinculoSecretariaId;
  /// Ex.: nome da superintendência ou setor dentro da secretaria vinculada.
  final String? vinculoSuperintendencia;

  factory GalpaoModel.fromJson(Map<String, dynamic> json) {
    return GalpaoModel(
      id: json['id'] as String?,
      secretariaId: json['secretaria_id'] as String,
      numero: json['numero'] as String,
      tipoArmazenamento: json['tipo_armazenamento'] as String,
      vinculoSecretariaId: json['vinculo_secretaria_id'] as String?,
      vinculoSuperintendencia: json['vinculo_superintendencia'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'secretaria_id': secretariaId,
        'numero': numero,
        'tipo_armazenamento': tipoArmazenamento,
        'vinculo_secretaria_id': vinculoSecretariaId,
        'vinculo_superintendencia': vinculoSuperintendencia,
      };
}
