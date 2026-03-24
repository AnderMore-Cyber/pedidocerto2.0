enum StatusLoteEstoque {
  quarentena,
  disponivel,
  reprovado,
}

extension StatusLoteEstoqueX on StatusLoteEstoque {
  String get dbValue {
    switch (this) {
      case StatusLoteEstoque.quarentena:
        return 'Quarentena';
      case StatusLoteEstoque.disponivel:
        return 'Disponível';
      case StatusLoteEstoque.reprovado:
        return 'Reprovado';
    }
  }
}

class LoteEstoqueModel {
  LoteEstoqueModel({
    this.id,
    required this.idOrdemFornecimentoItem,
    required this.numeroLote,
    this.dataFabricacao,
    required this.dataValidade,
    this.fabricante,
    required this.quantidadeEntrada,
    this.quantidadeDisponivel,
    this.status = StatusLoteEstoque.quarentena,
    this.atestadoEm,
    this.atestadoPor,
  });

  final String? id;
  final String idOrdemFornecimentoItem;
  final String numeroLote;
  final DateTime? dataFabricacao;
  final DateTime dataValidade;
  final String? fabricante;
  final double quantidadeEntrada;
  final double? quantidadeDisponivel;
  final StatusLoteEstoque status;
  final DateTime? atestadoEm;
  final String? atestadoPor;

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'id_ordem_fornecimento_item': idOrdemFornecimentoItem,
      'numero_lote': numeroLote,
      'data_fabricacao': dataFabricacao?.toIso8601String(),
      'data_validade': dataValidade.toIso8601String(),
      'fabricante': fabricante,
      'quantidade_entrada': quantidadeEntrada,
      'quantidade_disponivel': quantidadeDisponivel ?? quantidadeEntrada,
      'status_lote': status.dbValue,
      'atestado_em': atestadoEm?.toIso8601String(),
      'atestado_por': atestadoPor,
    };
  }
}

class ConversaoUnidadeMedidaModel {
  ConversaoUnidadeMedidaModel({
    required this.unidadeOrigem,
    required this.unidadeDestino,
    required this.fatorMultiplicador,
  });

  final String unidadeOrigem;
  final String unidadeDestino;
  final double fatorMultiplicador;

  double converter(double quantidade) => quantidade * fatorMultiplicador;
}

class DivergenciaRecebimentoModel {
  DivergenciaRecebimentoModel({
    required this.codigo,
    required this.mensagem,
    this.bloqueante = false,
  });

  final String codigo;
  final String mensagem;
  final bool bloqueante;
}
