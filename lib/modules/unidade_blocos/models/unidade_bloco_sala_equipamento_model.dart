/// Equipamento adicionado apenas a uma instância de sala (não altera o padrão global).
class UnidadeBlocoSalaEquipamentoModel {
  final String? id;
  final String unidadeBlocoSalaId;
  final String codItemRenem;
  final String tipoQuantidade; // 'fixo' | 'por_leito'
  final double quantidade;

  UnidadeBlocoSalaEquipamentoModel({
    this.id,
    required this.unidadeBlocoSalaId,
    required this.codItemRenem,
    this.tipoQuantidade = 'fixo',
    this.quantidade = 1,
  });

  bool get isFixo => tipoQuantidade == 'fixo';
  bool get isPorLeito => tipoQuantidade == 'por_leito';

  factory UnidadeBlocoSalaEquipamentoModel.fromJson(Map<String, dynamic> json) {
    return UnidadeBlocoSalaEquipamentoModel(
      id: json['id'] as String?,
      unidadeBlocoSalaId: json['unidade_bloco_sala_id'] as String? ?? '',
      codItemRenem: json['cod_item_renem'] as String? ?? '',
      tipoQuantidade: json['tipo_quantidade'] as String? ?? 'fixo',
      quantidade: (json['quantidade'] as num?)?.toDouble() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'unidade_bloco_sala_id': unidadeBlocoSalaId,
        'cod_item_renem': codItemRenem,
        'tipo_quantidade': tipoQuantidade,
        'quantidade': quantidade,
      };
}
