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
    this.numParcelas = 1,
    this.quantidadesPorParcela = const [],
  });

  final String? id;
  final String? idOrdemFornecimento;
  final String idProdutoAta;
  final double quantidadeSolicitada;
  final double valorUnitarioAta;
  final double saldoRemanescenteAtaSnapshot;
  final double quantidadeRecebida;
  final String? unidadeMedidaAta;

  /// Parcelas deste item (1–5). Deve ser ≤ parcelas da OF.
  final int numParcelas;

  /// Quantidade em cada parcela; soma deve igualar [quantidadeSolicitada].
  final List<double> quantidadesPorParcela;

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
      'num_parcelas': numParcelas,
      'quantidades_por_parcela': quantidadesPorParcela,
    };
  }

  factory OrdemFornecimentoItemModel.fromJson(Map<String, dynamic> json) {
    final qSolic =
        (json['quantidade_solicitada'] as num?)?.toDouble() ?? 0;
    final rawQp = json['quantidades_por_parcela'];
    List<double> qParc = [];
    if (rawQp is List && rawQp.isNotEmpty) {
      qParc = rawQp.map((e) => (e as num).toDouble()).toList();
    }
    final nParc = (json['num_parcelas'] as int?) ??
        (qParc.isEmpty ? 1 : qParc.length);
    if (qParc.isEmpty && qSolic > 0) {
      qParc = [qSolic];
    }
    return OrdemFornecimentoItemModel(
      id: json['id'] as String?,
      idOrdemFornecimento: json['id_ordem_fornecimento'] as String?,
      idProdutoAta: json['id_produto_ata'] as String? ?? '',
      quantidadeSolicitada: qSolic,
      valorUnitarioAta: (json['valor_unitario_ata'] as num?)?.toDouble() ?? 0,
      saldoRemanescenteAtaSnapshot:
          (json['saldo_remanescente_ata_snapshot'] as num?)?.toDouble() ?? 0,
      quantidadeRecebida: (json['quantidade_recebida'] as num?)?.toDouble() ?? 0,
      unidadeMedidaAta: json['unidade_medida_ata'] as String?,
      numParcelas: nParc.clamp(1, 5),
      quantidadesPorParcela: qParc,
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
    this.parcelada = false,
    this.numParcelas = 1,
    this.datasEntregaParcelas = const [],
  });

  final String? id;
  final String idAtaVinculada;
  final String numeroOf;
  final String? idEmpenho;
  final StatusOrdemFornecimento status;
  final DateTime dataEmissao;
  final DateTime? dataLimiteEntrega;
  final List<OrdemFornecimentoItemModel> itens;

  /// OF com entregas parceladas (até 5).
  final bool parcelada;

  /// Total de parcelas da OF (1 = única entrega; 2–5 se [parcelada]).
  final int numParcelas;

  /// Data prevista de cada parcela (mesmo tamanho que [numParcelas] quando informado).
  final List<DateTime> datasEntregaParcelas;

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
      'parcelada': parcelada,
      'num_parcelas': numParcelas,
      'datas_entrega_parcelas': datasEntregaParcelas
          .map((d) => d.toIso8601String())
          .toList(),
      'itens_of': itens.map((e) => e.toJson()).toList(),
    };
  }

  factory OrdemFornecimentoModel.fromJson(Map<String, dynamic> json) {
    final rawItens = (json['itens_of'] as List?) ?? const [];
    final rawDatas = json['datas_entrega_parcelas'];
    List<DateTime> datas = [];
    if (rawDatas is List) {
      for (final e in rawDatas) {
        final d = DateTime.tryParse(e.toString());
        if (d != null) datas.add(d);
      }
    }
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
      parcelada: json['parcelada'] as bool? ?? false,
      numParcelas: (json['num_parcelas'] as int?) ?? 1,
      datasEntregaParcelas: datas,
      itens: rawItens
          .map((e) => OrdemFornecimentoItemModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
    );
  }
}
