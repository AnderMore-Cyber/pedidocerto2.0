import 'liminar_dashboard_metrics.dart';
import 'liminar_dashboard_strategic.dart';
import 'liminar_models.dart';

/// Núcleo de KPIs do dashboard Sis Liminar (visão geral), calculado uma vez por recorte/ano.
///
/// [toJson] expõe o mesmo recorte em JSON para integrações, cache ou cópia na UI — sem percorrer
/// de novo a lista de liminares no cliente.
class SisLiminarDashboardKpisDto {
  SisLiminarDashboardKpisDto._({
    required this.liminaresNoRecorte,
    required this.anosDisponiveis,
    required this.anoCompetencia,
    required this.metrics,
    required this.strategic,
    required this.geradoEm,
  });

  /// Recorte já filtrado por [anoCompetencia] (chegada).
  final List<Liminar> liminaresNoRecorte;

  /// Anos distintos em [dataRecebimento] de todo o repositório (dropdown «Ano de chegada»).
  final List<int> anosDisponiveis;

  /// Filtro de ano aplicado a [liminaresNoRecorte]; `null` = todos os anos.
  final int? anoCompetencia;

  final DashboardMetrics metrics;
  final LiminarStrategicSnapshot strategic;
  final DateTime geradoEm;

  factory SisLiminarDashboardKpisDto.compute({
    required List<Liminar> todosRepo,
    required int? anoCompetencia,
    required DateTime agora,
  }) {
    final liminaresNoRecorte =
        filtrarAnoCompetenciaChegada(todosRepo, anoCompetencia);
    final anosDisponiveis = <int>{
      for (final l in todosRepo) l.dataRecebimento.year,
    }.toList()
      ..sort();
    final metrics = computeDashboardMetrics(liminaresNoRecorte, agora);
    final strategic = computeStrategicSnapshot(liminaresNoRecorte, agora);
    return SisLiminarDashboardKpisDto._(
      liminaresNoRecorte: liminaresNoRecorte,
      anosDisponiveis: anosDisponiveis,
      anoCompetencia: anoCompetencia,
      metrics: metrics,
      strategic: strategic,
      geradoEm: agora,
    );
  }

  int get totalNoRecorte => liminaresNoRecorte.length;

  int get cumpridas => metrics.porStatus[StatusLiminar.cumprida] ?? 0;

  int get atrasadas => metrics.emAtraso;

  /// Mapa serializável (apenas tipos JSON) para APIs / clipboard.
  Map<String, dynamic> toJson() {
    final m = metrics;
    final s = strategic;
    return <String, dynamic>{
      'gerado_em': geradoEm.toIso8601String(),
      'ano_competencia_chegada': anoCompetencia,
      'anos_disponiveis_chegada': anosDisponiveis,
      'total_no_recorte': totalNoRecorte,
      'cartoes_principais': <String, dynamic>{
        'total': totalNoRecorte,
        'cumpridas': cumpridas,
        'atrasadas': atrasadas,
        'em_cumprimento': s.emCumprimento,
      },
      'cartoes_secundarios': <String, dynamic>{
        'cumprimento_parcial': s.cumprimentoParcial,
        'pct_cumprimento_parcial_sobre_total': s.pctParcial,
        'sobrestado_preliminar': m.sobrestadosPreliminar,
        'prioridade_secretario_saude_mt': m.ativasLigadasSecretarioSaudeMt,
      },
      'sla_global_pct': s.slaNoPrazoPct,
      'lead_time_medio_dias': s.leadTimeMedioDias,
      'valores_causa': <String, dynamic>{
        'total_recorte': m.valorCausaTotalRecorte,
        'carteira_em_litigio': m.valorEmRisco,
        'quitado_cumpridas': m.valorCausaCumpridas,
        'cumpridas_no_prazo': m.valorCausaCumpridasNoPrazo,
        'cumpridas_fora_prazo': m.valorCausaCumpridasForaPrazo,
        'quantidade_cumpridas': m.quantidadeLiminaresCumpridas,
        'total_ativas': m.totalAtivas,
      },
      'por_situacao_processual': <String, int>{
        for (final e in m.porStatus.entries) e.key.name: e.value,
      },
      'valor_causa_por_situacao_aberto': <String, double>{
        for (final e in m.valorCausaPorStatusAberto.entries)
          e.key.name: e.value,
      },
    };
  }
}
