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
  /// Número de patrimônio (tombamento / planilha).
  final String? numeroPatrimonio;
  final String? numeroSerie;
  final DateTime? createdAt;
  /// FK para [galpoes] (CELAD). Preenchido na importação quando LOCALIZAÇÃO indica CELAD.
  final String? galpaoId;
  /// Preenchido via join (select embutido) para exibição.
  final String? galpaoNumero;
  final String? galpaoTipoArmazenamento;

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
    this.numeroPatrimonio,
    this.numeroSerie,
    this.createdAt,
    this.galpaoId,
    this.galpaoNumero,
    this.galpaoTipoArmazenamento,
  });

  /// Texto exibido: CELAD - GALPÃO {n} · {tipo}
  String? get labelCeladGalpao {
    if (galpaoNumero == null || galpaoNumero!.trim().isEmpty) return null;
    final t = galpaoTipoArmazenamento?.trim();
    if (t != null && t.isNotEmpty) {
      return 'CELAD - GALPÃO $galpaoNumero · $t';
    }
    return 'CELAD - GALPÃO $galpaoNumero';
  }

  factory UnidadePatrimonioEquipamentoModel.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? galpaoEmbutido;
    final g = json['galpoes'];
    if (g is Map) {
      galpaoEmbutido = Map<String, dynamic>.from(g);
    }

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
      numeroPatrimonio: json['numero_patrimonio'] as String?,
      numeroSerie: json['numero_serie'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      galpaoId: json['galpao_id'] as String?,
      galpaoNumero: galpaoEmbutido?['numero'] as String?,
      galpaoTipoArmazenamento:
          galpaoEmbutido?['tipo_armazenamento'] as String?,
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
      if (numeroPatrimonio != null) 'numero_patrimonio': numeroPatrimonio,
      if (numeroSerie != null) 'numero_serie': numeroSerie,
      if (galpaoId != null) 'galpao_id': galpaoId,
    };
  }
}
