/// Equipamento em patrimônio (RENEM, importação LISTA ACOMPANHAMENTO ou manual).
class UnidadePatrimonioEquipamentoModel {
  final String? id;
  final String? unidadeId;
  final String? codItemRenem;
  final String? equipamentoNome;
  /// Texto original da coluna EQUIPAMENTO (importação).
  final String? equipamentoTextoOrigem;
  /// Compatibilidade com item RENEM (0–100).
  final double? compatibilidadePercentual;
  /// Coluna LOCALIZAÇÃO ATUAL (SIGLA).
  final String? localizacaoSigla;
  /// Coluna DESTINO (CNES).
  final String? destinoCnes;
  final String? importBatchId;
  /// manual | importacao_lista
  final String? origem;
  final String? marca;
  final String? numeroSerie;
  final DateTime? createdAt;

  UnidadePatrimonioEquipamentoModel({
    this.id,
    this.unidadeId,
    this.codItemRenem,
    this.equipamentoNome,
    this.equipamentoTextoOrigem,
    this.compatibilidadePercentual,
    this.localizacaoSigla,
    this.destinoCnes,
    this.importBatchId,
    this.origem,
    this.marca,
    this.numeroSerie,
    this.createdAt,
  });

  factory UnidadePatrimonioEquipamentoModel.fromJson(Map<String, dynamic> json) {
    return UnidadePatrimonioEquipamentoModel(
      id: json['id'] as String?,
      unidadeId: json['unidade_id'] as String?,
      codItemRenem: json['cod_item_renem'] as String?,
      equipamentoNome: json['equipamento_nome'] as String?,
      equipamentoTextoOrigem: json['equipamento_texto_origem'] as String?,
      compatibilidadePercentual: (json['compatibilidade_percentual'] as num?)?.toDouble(),
      localizacaoSigla: json['localizacao_sigla'] as String?,
      destinoCnes: json['destino_cnes'] as String?,
      importBatchId: json['import_batch_id'] as String?,
      origem: json['origem'] as String?,
      marca: json['marca'] as String?,
      numeroSerie: json['numero_serie'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (unidadeId != null) 'unidade_id': unidadeId,
      if (codItemRenem != null) 'cod_item_renem': codItemRenem,
      if (equipamentoNome != null) 'equipamento_nome': equipamentoNome,
      if (equipamentoTextoOrigem != null) 'equipamento_texto_origem': equipamentoTextoOrigem,
      if (compatibilidadePercentual != null) 'compatibilidade_percentual': compatibilidadePercentual,
      if (localizacaoSigla != null) 'localizacao_sigla': localizacaoSigla,
      if (destinoCnes != null) 'destino_cnes': destinoCnes,
      if (importBatchId != null) 'import_batch_id': importBatchId,
      if (origem != null) 'origem': origem,
      if (marca != null) 'marca': marca,
      if (numeroSerie != null) 'numero_serie': numeroSerie,
    };
  }
}
