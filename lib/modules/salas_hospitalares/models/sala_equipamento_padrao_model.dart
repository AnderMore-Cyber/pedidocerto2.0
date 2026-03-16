/// Item do padrão de equipamentos de uma sala: vínculo com RENEM, fixo ou por leito.
class SalaEquipamentoPadraoModel {
  final String? id;
  final String idSala;
  final String codItemRenem;
  final String tipoQuantidade; // 'fixo' | 'por_leito'
  final double quantidade;

  /// Dados do RENEM (preenchido ao buscar para exibição).
  final String? itemRenem;
  final double? valorSugeridoRenem;

  SalaEquipamentoPadraoModel({
    this.id,
    required this.idSala,
    required this.codItemRenem,
    required this.tipoQuantidade,
    this.quantidade = 1,
    this.itemRenem,
    this.valorSugeridoRenem,
  });

  bool get isFixo => tipoQuantidade == 'fixo';
  bool get isPorLeito => tipoQuantidade == 'por_leito';

  factory SalaEquipamentoPadraoModel.fromJson(Map<String, dynamic> json) {
    return SalaEquipamentoPadraoModel(
      id: json['id'] as String?,
      idSala: json['id_sala'] as String? ?? '',
      codItemRenem: json['cod_item_renem'] as String? ?? '',
      tipoQuantidade: json['tipo_quantidade'] as String? ?? 'fixo',
      quantidade: (json['quantidade'] as num?)?.toDouble() ?? 1,
      itemRenem: json['item_renem'] as String?,
      valorSugeridoRenem: (json['valor_sugerido_renem'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'id_sala': idSala,
      'cod_item_renem': codItemRenem,
      'tipo_quantidade': tipoQuantidade,
      'quantidade': quantidade,
    };
  }

  SalaEquipamentoPadraoModel copyWith({
    String? id,
    String? idSala,
    String? codItemRenem,
    String? tipoQuantidade,
    double? quantidade,
    String? itemRenem,
    double? valorSugeridoRenem,
  }) {
    return SalaEquipamentoPadraoModel(
      id: id ?? this.id,
      idSala: idSala ?? this.idSala,
      codItemRenem: codItemRenem ?? this.codItemRenem,
      tipoQuantidade: tipoQuantidade ?? this.tipoQuantidade,
      quantidade: quantidade ?? this.quantidade,
      itemRenem: itemRenem ?? this.itemRenem,
      valorSugeridoRenem: valorSugeridoRenem ?? this.valorSugeridoRenem,
    );
  }
}
