/// Contagens do painel «da competência» na tela da pasta (sem filtro de status nos chips).
class LiminarPastaEquipeKpiContagens {
  const LiminarPastaEquipeKpiContagens({
    required this.totalRecorteExcetoStatus,
    required this.totalNaPastaCarregado,
    required this.atrasadas,
    required this.aCumprir,
    required this.emCumprimento,
    required this.cumpridas,
    required this.aguardandoManifestacao,
  });

  /// Após busca, prazo, natureza e direcionamento — **sem** o chip de status.
  final int totalRecorteExcetoStatus;

  /// Liminares com itens desta pasta no snapshot (antes dos filtros de texto/prazo).
  final int totalNaPastaCarregado;
  final int atrasadas;
  final int aCumprir;
  final int emCumprimento;
  final int cumpridas;
  final int aguardandoManifestacao;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'total_recorte_exceto_status': totalRecorteExcetoStatus,
        'total_na_pasta_carregado': totalNaPastaCarregado,
        'atrasadas': atrasadas,
        'a_cumprir': aCumprir,
        'em_cumprimento': emCumprimento,
        'cumpridas': cumpridas,
        'aguardando_manifestacao': aguardandoManifestacao,
      };
}
