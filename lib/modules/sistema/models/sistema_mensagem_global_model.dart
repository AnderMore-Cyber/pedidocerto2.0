class SistemaMensagemGlobalModel {
  const SistemaMensagemGlobalModel({
    required this.id,
    this.titulo,
    required this.corpo,
    required this.ativo,
    required this.updatedAt,
  });

  final int id;
  final String? titulo;
  final String corpo;
  final bool ativo;
  final DateTime updatedAt;

  factory SistemaMensagemGlobalModel.fromJson(Map<String, dynamic> json) {
    final updatedRaw = json['updated_at'];
    DateTime updated;
    if (updatedRaw is String) {
      updated = DateTime.tryParse(updatedRaw) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    } else {
      updated = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    return SistemaMensagemGlobalModel(
      id: (json['id'] as num?)?.toInt() ?? 1,
      titulo: json['titulo']?.toString(),
      corpo: json['corpo']?.toString() ?? '',
      ativo: json['ativo'] == true,
      updatedAt: updated,
    );
  }

  String get updatedAtIsoUtc => updatedAt.toUtc().toIso8601String();

  bool get deveExibirAviso => ativo && corpo.trim().isNotEmpty;
}
