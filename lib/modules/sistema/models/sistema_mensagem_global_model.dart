class SistemaMensagemGlobalModel {
  const SistemaMensagemGlobalModel({
    required this.id,
    this.titulo,
    required this.corpo,
    required this.ativo,
    required this.updatedAt,
    this.escopo = 'todos',
    this.destinatariosIds = const [],
  });

  final int id;
  final String? titulo;
  final String corpo;
  final bool ativo;
  final DateTime updatedAt;
  /// `todos` | `selecionados`
  final String escopo;
  final List<String> destinatariosIds;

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
      escopo: () {
        final e = json['escopo']?.toString().trim();
        if (e == 'selecionados') return 'selecionados';
        return 'todos';
      }(),
      destinatariosIds: _uuidsFromJson(json['destinatarios_ids']),
    );
  }

  static List<String> _uuidsFromJson(dynamic v) {
    if (v == null) return [];
    if (v is List) {
      return v
          .map((e) => e.toString())
          .where((s) => s.isNotEmpty)
          .toList(growable: false);
    }
    return [];
  }

  String get updatedAtIsoUtc => updatedAt.toUtc().toIso8601String();

  bool get deveExibirAviso => ativo && corpo.trim().isNotEmpty;

  bool get escopoTodos => escopo != 'selecionados';
}
