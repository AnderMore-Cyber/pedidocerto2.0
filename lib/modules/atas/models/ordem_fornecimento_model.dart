enum StatusOrdemFornecimento {
  pendente,
  enviada,
  recebidaParcial,
  concluida,
  cancelada,
}

extension StatusOrdemFornecimentoX on StatusOrdemFornecimento {
  String get dbValue {
    switch (this) {
      case StatusOrdemFornecimento.pendente:
        return 'Pendente';
      case StatusOrdemFornecimento.enviada:
        return 'Enviada';
      case StatusOrdemFornecimento.recebidaParcial:
        return 'Recebida Parcial';
      case StatusOrdemFornecimento.concluida:
        return 'Concluída';
      case StatusOrdemFornecimento.cancelada:
        return 'Cancelada';
    }
  }

  static StatusOrdemFornecimento fromDbValue(String? value) {
    switch ((value ?? '').trim().toLowerCase()) {
      case 'enviada':
        return StatusOrdemFornecimento.enviada;
      case 'recebida parcial':
        return StatusOrdemFornecimento.recebidaParcial;
      case 'concluída':
      case 'concluida':
        return StatusOrdemFornecimento.concluida;
      case 'cancelada':
        return StatusOrdemFornecimento.cancelada;
      case 'pendente':
      default:
        return StatusOrdemFornecimento.pendente;
    }
  }
}

class OrdemFornecimentoItemModel {
  OrdemFornecimentoItemModel({
    this.id,
    this.idOrdemFornecimento,
    required this.idProdutoAta,
    required this.quantidadeSolicitada,
    required this.valorUnitarioAta,
    required this.saldoRemanescenteAtaSnapshot,
    this.quantidadeRecebida = 0,
    this.unidadeMedidaAta,
  });

  final String? id;
  final String? idOrdemFornecimento;
  final String idProdutoAta;
  final double quantidadeSolicitada;
  final double valorUnitarioAta;
  final double saldoRemanescenteAtaSnapshot;
  final double quantidadeRecebida;
  final String? unidadeMedidaAta;

  double get saldoAberto => (quantidadeSolicitada - quantidadeRecebida).clamp(
        0,
        double.infinity,
      );

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'id_ordem_fornecimento': idOrdemFornecimento,
      'id_produto_ata': idProdutoAta,
      'quantidade_solicitada': quantidadeSolicitada,
      'valor_unitario_ata': valorUnitarioAta,
      'saldo_remanescente_ata_snapshot': saldoRemanescenteAtaSnapshot,
      'quantidade_recebida': quantidadeRecebida,
      'unidade_medida_ata': unidadeMedidaAta,
    };
  }

  factory OrdemFornecimentoItemModel.fromJson(Map<String, dynamic> json) {
    return OrdemFornecimentoItemModel(
      id: json['id'] as String?,
      idOrdemFornecimento: json['id_ordem_fornecimento'] as String?,
      idProdutoAta: json['id_produto_ata'] as String? ?? '',
      quantidadeSolicitada:
          (json['quantidade_solicitada'] as num?)?.toDouble() ?? 0,
      valorUnitarioAta: (json['valor_unitario_ata'] as num?)?.toDouble() ?? 0,
      saldoRemanescenteAtaSnapshot:
          (json['saldo_remanescente_ata_snapshot'] as num?)?.toDouble() ?? 0,
      quantidadeRecebida: (json['quantidade_recebida'] as num?)?.toDouble() ?? 0,
      unidadeMedidaAta: json['unidade_medida_ata'] as String?,
    );
  }
}

class OrdemFornecimentoModel {
  OrdemFornecimentoModel({
    this.id,
    required this.idAtaVinculada,
    required this.numeroOf,
    this.idEmpenho,
    this.status = StatusOrdemFornecimento.pendente,
    required this.dataEmissao,
    this.dataLimiteEntrega,
    required this.itens,
  });

  final String? id;
  final String idAtaVinculada;
  final String numeroOf;
  final String? idEmpenho;
  final StatusOrdemFornecimento status;
  final DateTime dataEmissao;
  final DateTime? dataLimiteEntrega;
  final List<OrdemFornecimentoItemModel> itens;

  double get valorTotal =>
      itens.fold<double>(0, (s, i) => s + (i.quantidadeSolicitada * i.valorUnitarioAta));

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'id_ata_vinculada': idAtaVinculada,
      'numero_of': numeroOf,
      'id_empenho': idEmpenho,
      'status_of': status.dbValue,
      'data_emissao': dataEmissao.toIso8601String(),
      'data_limite_entrega': dataLimiteEntrega?.toIso8601String(),
      'itens_of': itens.map((e) => e.toJson()).toList(),
    };
  }

  factory OrdemFornecimentoModel.fromJson(Map<String, dynamic> json) {
    final rawItens = (json['itens_of'] as List?) ?? const [];
    return OrdemFornecimentoModel(
      id: json['id'] as String?,
      idAtaVinculada: json['id_ata_vinculada'] as String? ?? '',
      numeroOf: json['numero_of'] as String? ?? '',
      idEmpenho: json['id_empenho'] as String?,
      status: StatusOrdemFornecimentoX.fromDbValue(json['status_of'] as String?),
      dataEmissao: DateTime.tryParse(json['data_emissao']?.toString() ?? '') ??
          DateTime.now(),
      dataLimiteEntrega:
          DateTime.tryParse(json['data_limite_entrega']?.toString() ?? ''),
      itens: rawItens
          .map((e) => OrdemFornecimentoItemModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
    );
  }
}
