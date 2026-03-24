/// Valores financeiros agregados das OF (por item: qtd × valor unitário da ata).
class AtaUsoMetricas {
  const AtaUsoMetricas({
    required this.valorComprometidoTotal,
    required this.valorRecebidoTotal,
    required this.valorComprometidoPorCredor,
    required this.valorRecebidoPorCredor,
  });

  /// Soma das linhas das OF (exceto canceladas): quantidade solicitada × valor unitário.
  final double valorComprometidoTotal;

  /// Soma do já recebido (financeiro): quantidade recebida × valor unitário.
  final double valorRecebidoTotal;

  /// `ata_credores.id` → valor comprometido em OF.
  final Map<String, double> valorComprometidoPorCredor;

  /// `ata_credores.id` → valor já recebido.
  final Map<String, double> valorRecebidoPorCredor;

  static const AtaUsoMetricas empty = AtaUsoMetricas(
    valorComprometidoTotal: 0,
    valorRecebidoTotal: 0,
    valorComprometidoPorCredor: {},
    valorRecebidoPorCredor: {},
  );
}
