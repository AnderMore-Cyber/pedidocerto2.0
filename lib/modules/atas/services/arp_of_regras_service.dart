import '../models/ordem_fornecimento_model.dart';
import '../models/recebimento_estoque_model.dart';

class ArpOfRegrasService {
  ArpOfRegrasService._();

  /// Segurança de saldo:
  /// impede que (qtdSolicitada + qtdJaEntregue) ultrapasse a quantidade pactuada da ata.
  static DivergenciaRecebimentoModel? validarSaldoAta({
    required double quantidadeAta,
    required double quantidadeJaEntregue,
    required double quantidadeSolicitadaNova,
  }) {
    final totalComprometido = quantidadeJaEntregue + quantidadeSolicitadaNova;
    if (totalComprometido > quantidadeAta) {
      return DivergenciaRecebimentoModel(
        codigo: 'ATA_SALDO_EXCEDIDO',
        mensagem:
            'Quantidade solicitada excede o saldo da ata. Pactuado: $quantidadeAta, já entregue: $quantidadeJaEntregue, nova OF: $quantidadeSolicitadaNova.',
        bloqueante: true,
      );
    }
    return null;
  }

  /// Validação NF-e x OF:
  /// bloqueia recebimento quando a quantidade fiscal excede o saldo da OF.
  static DivergenciaRecebimentoModel? validarRecebimentoExcedente({
    required double quantidadeNfConvertida,
    required OrdemFornecimentoItemModel itemOf,
  }) {
    if (quantidadeNfConvertida > itemOf.saldoAberto) {
      return DivergenciaRecebimentoModel(
        codigo: 'RECEBIMENTO_EXCEDENTE',
        mensagem:
            'Recebimento excedente. NF: $quantidadeNfConvertida, saldo aberto OF: ${itemOf.saldoAberto}.',
        bloqueante: true,
      );
    }
    return null;
  }

  /// Integridade mínima do lote em saúde pública/hospitalar.
  static DivergenciaRecebimentoModel? validarIntegridadeLote({
    required String? numeroLote,
    required DateTime? dataValidade,
  }) {
    if ((numeroLote ?? '').trim().isEmpty) {
      return DivergenciaRecebimentoModel(
        codigo: 'LOTE_OBRIGATORIO',
        mensagem: 'Entrada de estoque sem número de lote.',
        bloqueante: true,
      );
    }
    if (dataValidade == null) {
      return DivergenciaRecebimentoModel(
        codigo: 'VALIDADE_OBRIGATORIA',
        mensagem: 'Entrada de estoque sem data de validade.',
        bloqueante: true,
      );
    }
    return null;
  }

  /// Produto de saúde entra em quarentena por padrão.
  static StatusLoteEstoque statusInicialLote() => StatusLoteEstoque.quarentena;

  /// Converte quantidade da NF para unidade operacional da OF.
  static double converterQuantidadeNf({
    required double quantidadeNf,
    required ConversaoUnidadeMedidaModel conversao,
  }) {
    return conversao.converter(quantidadeNf);
  }
}
