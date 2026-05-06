class PortalModuloManutencaoModel {
  const PortalModuloManutencaoModel({
    required this.moduloId,
    required this.indisponivel,
    this.previsaoOnlineEm,
    this.mensagemOpcional,
    required this.updatedAt,
  });

  final String moduloId;
  final bool indisponivel;
  final DateTime? previsaoOnlineEm;
  final String? mensagemOpcional;
  final DateTime updatedAt;

  factory PortalModuloManutencaoModel.fromJson(Map<String, dynamic> json) {
    DateTime parseUpdated(dynamic v) {
      if (v is String) {
        return DateTime.tryParse(v) ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      }
      return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }

    DateTime? parseOpt(dynamic v) {
      if (v == null) return null;
      if (v is String) return DateTime.tryParse(v);
      return null;
    }

    return PortalModuloManutencaoModel(
      moduloId: json['modulo_id']?.toString() ?? '',
      indisponivel: json['indisponivel'] == true,
      previsaoOnlineEm: parseOpt(json['previsao_online_em']),
      mensagemOpcional: json['mensagem_opcional']?.toString(),
      updatedAt: parseUpdated(json['updated_at']),
    );
  }

  Map<String, dynamic> toJsonUpsert() {
    String? msg;
    final raw = mensagemOpcional?.trim();
    if (raw != null && raw.isNotEmpty) msg = raw;
    return {
      'modulo_id': moduloId,
      'indisponivel': indisponivel,
      'previsao_online_em': previsaoOnlineEm?.toUtc().toIso8601String(),
      'mensagem_opcional': msg,
    };
  }
}
