class SistemaMensagemGlobalHistoricoModel {
  const SistemaMensagemGlobalHistoricoModel({
    required this.id,
    this.titulo,
    required this.corpo,
    required this.ativo,
    required this.escopo,
    required this.destinatariosIds,
    this.autorId,
    required this.autorNome,
    this.autorMatricula,
    required this.criadoEm,
  });

  final String id;
  final String? titulo;
  final String corpo;
  final bool ativo;
  final String escopo;
  final List<String> destinatariosIds;
  final String? autorId;
  final String autorNome;
  final String? autorMatricula;
  final DateTime criadoEm;

  factory SistemaMensagemGlobalHistoricoModel.fromJson(
      Map<String, dynamic> json) {
    final criadoRaw = json['criado_em'];
    DateTime criado;
    if (criadoRaw is String) {
      criado = DateTime.tryParse(criadoRaw) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    } else {
      criado = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    return SistemaMensagemGlobalHistoricoModel(
      id: json['id']?.toString() ?? '',
      titulo: json['titulo']?.toString(),
      corpo: json['corpo']?.toString() ?? '',
      ativo: json['ativo'] == true,
      escopo: (json['escopo']?.toString().trim().isNotEmpty ?? false)
          ? json['escopo'].toString()
          : 'todos',
      destinatariosIds: _uuidsFromJson(json['destinatarios_ids']),
      autorId: json['autor_id']?.toString(),
      autorNome: json['autor_nome']?.toString() ?? '',
      autorMatricula: json['autor_matricula']?.toString(),
      criadoEm: criado,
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

  bool get escopoTodos => escopo == 'todos';
}
