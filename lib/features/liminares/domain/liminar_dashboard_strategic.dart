import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';
import 'liminar_rules.dart';

/// Nível da matriz de criticidade (metas de efetividade no prazo).
enum NivelCriticidadeLiminar {
  altissima,
  alta,
  media,
}

NivelCriticidadeLiminar nivelCriticidadeDeLiminar(Liminar l) {
  if (l.ligadaSecretarioSaudeMt ||
      l.prioridadeDpEstadual == PrioridadeDpEstadual.p0 ||
      l.prioridade == PrioridadeLiminar.emergencia) {
    return NivelCriticidadeLiminar.altissima;
  }
  if (l.prioridadeDpEstadual == PrioridadeDpEstadual.p1 ||
      l.prioridade == PrioridadeLiminar.urgencia ||
      l.classificacaoSituacao == ClassificacaoSituacaoTipo.depositoJudicial) {
    return NivelCriticidadeLiminar.alta;
  }
  return NivelCriticidadeLiminar.media;
}

/// Meta de efetividade no prazo (0–1) para o termômetro.
double metaEfetividadeNoPrazo(NivelCriticidadeLiminar n) {
  switch (n) {
    case NivelCriticidadeLiminar.altissima:
      return 1.0;
    case NivelCriticidadeLiminar.alta:
      return 0.98;
    case NivelCriticidadeLiminar.media:
      return 0.95;
  }
}

String labelNivelCriticidade(NivelCriticidadeLiminar n) {
  switch (n) {
    case NivelCriticidadeLiminar.altissima:
      return 'Altíssima (vida / P0 / Sec. Saúde)';
    case NivelCriticidadeLiminar.alta:
      return 'Alta (urgência / P1 / bloqueios)';
    case NivelCriticidadeLiminar.media:
      return 'Média (demais obrigações)';
  }
}

/// Cumprimento com protocolo até o último dia do prazo (eficiência).
bool liminarCumpridaNoPrazo(Liminar l) {
  if (!l.isCumprida) return false;
  final dc = l.dataProtocoloCumprimento;
  final pf = l.prazoFinal;
  if (dc == null || pf == null) return true;
  final ultimoDiaPrazo = DateTime(pf.year, pf.month, pf.day);
  final diaProt = DateTime(dc.year, dc.month, dc.day);
  return !diaProt.isAfter(ultimoDiaPrazo);
}

int diasLeadTimeCumprimento(Liminar l) {
  if (!l.isCumprida) return -1;
  final dc = l.dataProtocoloCumprimento;
  if (dc == null) return -1;
  final dr = l.dataRecebimento;
  return dc.difference(dr).inDays;
}

List<Liminar> filtrarAnoCompetenciaChegada(List<Liminar> items, int? ano) {
  if (ano == null) return items;
  return items.where((l) => l.dataRecebimento.year == ano).toList();
}

class _AccCritCriticidade {
  int tot = 0;
  int okPrazo = 0;
  int okFora = 0;
  final Map<StatusLiminar, int> aberto = {
    for (final s in StatusLiminar.values) s: 0,
  };
}

class TermometroCriticidade {
  const TermometroCriticidade({
    required this.nivel,
    required this.totalNoRecorte,
    required this.cumpridasNoPrazo,
    required this.cumpridasForaPrazo,
    required this.porStatusNaoCumprida,
  });

  final NivelCriticidadeLiminar nivel;
  final int totalNoRecorte;
  /// Liminares integralmente cumpridas com protocolo até o fim do prazo.
  final int cumpridasNoPrazo;
  /// Cumpridas (integralmente), mas com protocolo após o prazo.
  final int cumpridasForaPrazo;
  /// Situação operacional das liminares ainda não cumpridas integralmente.
  final Map<StatusLiminar, int> porStatusNaoCumprida;

  double get realizacao =>
      totalNoRecorte <= 0 ? 0 : cumpridasNoPrazo / totalNoRecorte;

  double get meta => metaEfetividadeNoPrazo(nivel);

  /// 0–1 quanto da meta foi atingida (limitado a 1.2 para não estourar UI).
  double get razaoVsMeta => meta <= 0 ? 0 : (realizacao / meta).clamp(0.0, 1.2);
}

class TermometroPastaCumprimento {
  const TermometroPastaCumprimento({
    required this.pasta,
    required this.liminaresComPasta,
    required this.cumpridasIntegralmente,
  });

  final PastaAssessoramentoRef pasta;
  final int liminaresComPasta;
  final int cumpridasIntegralmente;

  double get pctCumprimentoIntegral =>
      liminaresComPasta <= 0 ? 0 : cumpridasIntegralmente / liminaresComPasta;
}

class PessoaRankingKpi {
  const PessoaRankingKpi({
    required this.nome,
    required this.volumeCarteira,
    required this.cumpridas,
    required this.slaNoPrazoPct,
    required this.leadTimeMedioDias,
  });

  final String nome;
  final int volumeCarteira;
  final int cumpridas;
  final double slaNoPrazoPct;
  final double leadTimeMedioDias;
}

class LiminarStrategicSnapshot {
  const LiminarStrategicSnapshot({
    required this.total,
    required this.integralmenteCumpridas,
    required this.cumprimentoParcial,
    required this.emCumprimento,
    required this.liminaresNoPrazoSLA,
    required this.amostrasLeadTime,
    required this.slaNoPrazoPct,
    required this.leadTimeMedioDias,
    required this.indiceMitigacaoAstreintesPct,
    required this.termosCriticidade,
    required this.termosPastas,
    required this.rankingAssessores,
    required this.rankingSetores,
    required this.rankingAdministrativos,
  });

  final int total;
  final int integralmenteCumpridas;
  final int cumprimentoParcial;
  final int emCumprimento;

  /// Quantidade cumprindo o SLA (“no prazo”) no denominador estratégico.
  final int liminaresNoPrazoSLA;

  /// Liminares com lead time válido (protocolo − chegada) usado na média.
  final int amostrasLeadTime;

  /// Liminares cumpridas no prazo ÷ total no recorte (abertas contam como fora do SLA).
  final double slaNoPrazoPct;

  /// Média em dias (só liminares cumpridas com data de protocolo).
  final double leadTimeMedioDias;

  /// Proxy: mesmo SLA, interpretado como pressão sobre multas quando o cumprimento é tardio.
  final double indiceMitigacaoAstreintesPct;

  final List<TermometroCriticidade> termosCriticidade;
  final List<TermometroPastaCumprimento> termosPastas;
  final List<PessoaRankingKpi> rankingAssessores;
  final List<PessoaRankingKpi> rankingSetores;
  final List<PessoaRankingKpi> rankingAdministrativos;

  double pct(int count) => total <= 0 ? 0 : (100.0 * count / total);

  double get pctIntegralmente => pct(integralmenteCumpridas);
  double get pctParcial => pct(cumprimentoParcial);
  double get pctEmCumprimento => pct(emCumprimento);
}

LiminarStrategicSnapshot computeStrategicSnapshot(
  List<Liminar> items, [
  DateTime? agora,
]) {
  final ref = agora ?? DateTime.now();
  final total = items.length;
  var integral = 0;
  var parcial = 0;
  var emCump = 0;
  var noPrazo = 0;
  var somaLead = 0;
  var nLead = 0;

  final porNivel = <NivelCriticidadeLiminar, _AccCritCriticidade>{
    for (final n in NivelCriticidadeLiminar.values) n: _AccCritCriticidade(),
  };

  for (final l in items) {
    final st = statusParaExibicao(l, ref);
    if (l.isCumprida && !l.cumprimentoParcial) integral++;
    if (l.cumprimentoParcial) parcial++;
    if (!l.isCumprida && st == StatusLiminar.emCumprimento) emCump++;
    if (liminarCumpridaNoPrazo(l)) noPrazo++;

    final niv = nivelCriticidadeDeLiminar(l);
    final acc = porNivel[niv]!;
    acc.tot++;
    if (liminarCumpridaNoPrazo(l)) {
      acc.okPrazo++;
    } else if (l.isCumprida) {
      acc.okFora++;
    } else {
      acc.aberto[st] = (acc.aberto[st] ?? 0) + 1;
    }

    final lt = diasLeadTimeCumprimento(l);
    if (lt >= 0) {
      somaLead += lt;
      nLead++;
    }
  }

  final slaPct = total <= 0 ? 0.0 : (100.0 * noPrazo / total);
  final leadMed = nLead <= 0 ? 0.0 : somaLead / nLead;

  final termosCrit = [
    for (final n in NivelCriticidadeLiminar.values)
      TermometroCriticidade(
        nivel: n,
        totalNoRecorte: porNivel[n]!.tot,
        cumpridasNoPrazo: porNivel[n]!.okPrazo,
        cumpridasForaPrazo: porNivel[n]!.okFora,
        porStatusNaoCumprida: Map<StatusLiminar, int>.from(porNivel[n]!.aberto),
      ),
  ];

  final termosPastas = <TermometroPastaCumprimento>[
    for (final pasta in LiminarPastasCatalog.todasOrdenadas())
      () {
        var com = 0;
        var ok = 0;
        for (final l in items) {
          if (!pastasAssessoramentoParaLiminar(l).contains(pasta)) continue;
          com++;
          if (l.isCumprida && !l.cumprimentoParcial) ok++;
        }
        return TermometroPastaCumprimento(
          pasta: pasta,
          liminaresComPasta: com,
          cumpridasIntegralmente: ok,
        );
      }(),
  ];

  String keyAssessor(Liminar l) {
    final n = l.assessorJuridicoNome.trim();
    if (n.isEmpty || n == '—') return '—';
    return n;
  }

  String keySetor(Liminar l) {
    final n = (l.setorCompetente ?? '').trim();
    if (n.isEmpty) return '—';
    return n;
  }

  String keyAdm(Liminar l) {
    final n = (l.tecnicoResponsavelNome ?? '').trim();
    if (n.isEmpty) return '—';
    return n;
  }

  List<PessoaRankingKpi> buildRank(
    String Function(Liminar) keyFn,
  ) {
    final map = <String, List<Liminar>>{};
    for (final l in items) {
      final k = keyFn(l);
      map.putIfAbsent(k, () => []).add(l);
    }
    map.removeWhere((k, v) => k == '—' || v.isEmpty);
    final out = <PessoaRankingKpi>[];
    for (final e in map.entries) {
      final list = e.value;
      final vol = list.length;
      var cumpr = 0;
      var noP = 0;
      var sLt = 0;
      var nL = 0;
      for (final x in list) {
        if (x.isCumprida) cumpr++;
        if (liminarCumpridaNoPrazo(x)) noP++;
        final lt = diasLeadTimeCumprimento(x);
        if (lt >= 0) {
          sLt += lt;
          nL++;
        }
      }
      out.add(
        PessoaRankingKpi(
          nome: e.key,
          volumeCarteira: vol,
          cumpridas: cumpr,
          slaNoPrazoPct: vol <= 0 ? 0 : 100.0 * noP / vol,
          leadTimeMedioDias: nL <= 0 ? 0 : sLt / nL,
        ),
      );
    }
    out.sort((a, b) => b.cumpridas.compareTo(a.cumpridas));
    return out;
  }

  return LiminarStrategicSnapshot(
    total: total,
    integralmenteCumpridas: integral,
    cumprimentoParcial: parcial,
    emCumprimento: emCump,
    liminaresNoPrazoSLA: noPrazo,
    amostrasLeadTime: nLead,
    slaNoPrazoPct: slaPct,
    leadTimeMedioDias: leadMed,
    indiceMitigacaoAstreintesPct: slaPct,
    termosCriticidade: termosCrit,
    termosPastas: termosPastas,
    rankingAssessores: buildRank(keyAssessor),
    rankingSetores: buildRank(keySetor),
    rankingAdministrativos: buildRank(keyAdm),
  );
}

// --- Série temporal (chegada / protocolo de cumprimento) ---

enum SerieTemporalGranularidade {
  ano,
  semestre,
  trimestre,
  bimestre,
  mes,
  semana,
  dia,
}

class PontoSerieTemporal {
  const PontoSerieTemporal({
    required this.inicio,
    required this.fim,
    required this.recebidas,
    required this.cumpridas,
    required this.rotulo,
  });

  final DateTime inicio;
  final DateTime fim;
  final int recebidas;
  final int cumpridas;
  final String rotulo;
}

DateTime _inicioDia(DateTime d) => DateTime(d.year, d.month, d.day);

bool _dataEmIntervaloInclusivo(DateTime d, DateTime ini, DateTime fim) {
  final x = _inicioDia(d);
  final a = _inicioDia(ini);
  final b = _inicioDia(fim);
  return !x.isBefore(a) && !x.isAfter(b);
}

List<PontoSerieTemporal> computeSerieTemporalLiminares({
  required List<Liminar> items,
  required SerieTemporalGranularidade granularidade,
}) {
  if (items.isEmpty) return [];

  var min = _inicioDia(items.first.dataRecebimento);
  var max = min;
  for (final l in items) {
    final dr = _inicioDia(l.dataRecebimento);
    if (dr.isBefore(min)) min = dr;
    if (dr.isAfter(max)) max = dr;
    final dc = l.dataProtocoloCumprimento;
    if (dc != null) {
      final dcp = _inicioDia(dc);
      if (dcp.isBefore(min)) min = dcp;
      if (dcp.isAfter(max)) max = dcp;
    }
  }
  final hoje = _inicioDia(DateTime.now());
  if (max.isBefore(hoje)) max = hoje;

  final df = DateFormat('dd/MM/yyyy', 'pt_BR');
  final out = <PontoSerieTemporal>[];

  void pushBucket(DateTime ini, DateTime fim, String rotulo) {
    var rec = 0;
    var cum = 0;
    for (final l in items) {
      if (_dataEmIntervaloInclusivo(l.dataRecebimento, ini, fim)) rec++;
      final dc = l.dataProtocoloCumprimento;
      if (dc != null && _dataEmIntervaloInclusivo(dc, ini, fim)) cum++;
    }
    out.add(
      PontoSerieTemporal(
        inicio: ini,
        fim: fim,
        recebidas: rec,
        cumpridas: cum,
        rotulo: rotulo,
      ),
    );
  }

  switch (granularidade) {
    case SerieTemporalGranularidade.ano:
      for (var y = min.year; y <= max.year; y++) {
        final ini = DateTime(y, 1, 1);
        final fim = DateTime(y, 12, 31);
        pushBucket(ini, fim, '$y');
      }
      break;
    case SerieTemporalGranularidade.semestre:
      for (var y = min.year; y <= max.year; y++) {
        for (final s in <int>[1, 2]) {
          final ini = DateTime(y, s == 1 ? 1 : 7, 1);
          final fim = DateTime(y, s == 1 ? 6 : 12, s == 1 ? 30 : 31);
          if (fim.isBefore(min) || ini.isAfter(max)) continue;
          pushBucket(
            ini,
            fim,
            'S$s $y · ${df.format(ini)}–${df.format(fim)}',
          );
        }
      }
      break;
    case SerieTemporalGranularidade.trimestre:
      for (var y = min.year; y <= max.year; y++) {
        for (var q = 0; q < 4; q++) {
          final m0 = q * 3 + 1;
          final ini = DateTime(y, m0, 1);
          final fim = DateTime(y, m0 + 3, 0);
          if (fim.isBefore(min) || ini.isAfter(max)) continue;
          pushBucket(ini, fim, 'T${q + 1}/$y · ${df.format(ini)}–${df.format(fim)}');
        }
      }
      break;
    case SerieTemporalGranularidade.bimestre:
      for (var y = min.year; y <= max.year; y++) {
        for (var b = 0; b < 6; b++) {
          final m0 = b * 2 + 1;
          final ini = DateTime(y, m0, 1);
          final fim = DateTime(y, m0 + 2, 0);
          if (fim.isBefore(min) || ini.isAfter(max)) continue;
          pushBucket(ini, fim, 'B${b + 1}/$y · ${df.format(ini)}–${df.format(fim)}');
        }
      }
      break;
    case SerieTemporalGranularidade.mes:
      var cy = min.year;
      var cm = min.month;
      while (true) {
        final ini = DateTime(cy, cm, 1);
        final fim = DateTime(cy, cm + 1, 0);
        if (!fim.isBefore(min) && !ini.isAfter(max)) {
          pushBucket(
            ini,
            fim,
            '${df.format(ini)}–${df.format(fim)}',
          );
        }
        cm++;
        if (cm > 12) {
          cm = 1;
          cy++;
        }
        if (cy > max.year || (cy == max.year && cm > max.month)) break;
      }
      break;
    case SerieTemporalGranularidade.semana:
      DateTime segunda(DateTime d) {
        final wd = d.weekday;
        return _inicioDia(d.subtract(Duration(days: wd - 1)));
      }
      var cur = segunda(min);
      final endW = segunda(max);
      while (!cur.isAfter(endW)) {
        final f = cur.add(const Duration(days: 6));
        if (!f.isBefore(min) && !cur.isAfter(max)) {
          pushBucket(cur, f, '${df.format(cur)}–${df.format(f)}');
        }
        cur = cur.add(const Duration(days: 7));
      }
      break;
    case SerieTemporalGranularidade.dia:
      var cur = min;
      while (!cur.isAfter(max)) {
        pushBucket(cur, cur, df.format(cur));
        cur = cur.add(const Duration(days: 1));
      }
      break;
  }

  return out;
}

/// Ponto para gráfico «cumpridas × atrasadas × em cumprimento» no dashboard.
class DashboardLinhaTempoPonto {
  const DashboardLinhaTempoPonto({
    required this.rotulo,
    required this.inicio,
    required this.fim,
    required this.cumpridasNoPeriodo,
    required this.atrasadasSaldoFim,
    required this.emCumprimentoSaldoFim,
    this.projecao = false,
  });

  final String rotulo;
  final DateTime inicio;
  final DateTime fim;

  /// Protocolos registrados no intervalo [inicio, fim].
  final int cumpridasNoPeriodo;

  /// Saldo ao fim do período: liminares abertas com [statusParaExibicao] == atrasada
  /// na data de referência (mesma regra da lista). Para buckets que ainda não fecharam,
  /// usa-se o dia atual como teto.
  final int atrasadasSaldoFim;

  /// Saldo em cumprimento operacional ao fim do período ([statusParaExibicao] em
  /// cumprimento — não o campo persistido).
  final int emCumprimentoSaldoFim;

  /// Valores projetados pela tendência (MMQ dos pontos reais do mês de hoje),
  /// continuando a partir do último dia registado; não são saldos reais futuros.
  final bool projecao;
}

bool _carteiraAbertaNoFimDoDia(Liminar l, DateTime diaFim) {
  if (_inicioDia(l.dataRecebimento).isAfter(_inicioDia(diaFim))) return false;
  final dc = l.dataProtocoloCumprimento;
  if (dc != null && !_inicioDia(dc).isAfter(_inicioDia(diaFim))) return false;
  return true;
}

/// Um bucket (dia, semana, mês…) para o gráfico do dashboard — mesma regra que [computeSerieTemporalDashboardLinhas].
DashboardLinhaTempoPonto computeDashboardLinhaTempoBucket({
  required List<Liminar> items,
  required DateTime ini,
  required DateTime fim,
  required String rotulo,
  required DateTime hoje,
}) {
  var cum = 0;
  for (final l in items) {
    final dc = l.dataProtocoloCumprimento;
    if (dc != null && _dataEmIntervaloInclusivo(dc, ini, fim)) cum++;
  }
  final fimEfetivo = _inicioDia(fim).isAfter(hoje) ? hoje : _inicioDia(fim);
  final refStatus =
      DateTime(fimEfetivo.year, fimEfetivo.month, fimEfetivo.day);
  var atras = 0;
  var emAnd = 0;
  for (final l in items) {
    if (!_carteiraAbertaNoFimDoDia(l, fimEfetivo)) continue;
    final st = statusParaExibicao(l, refStatus);
    if (st == StatusLiminar.atrasada) atras++;
    if (st == StatusLiminar.emCumprimento) emAnd++;
  }
  return DashboardLinhaTempoPonto(
    rotulo: rotulo,
    inicio: ini,
    fim: fim,
    cumpridasNoPeriodo: cum,
    atrasadasSaldoFim: atras,
    emCumprimentoSaldoFim: emAnd,
    projecao: false,
  );
}

/// Regressão linear mínimos quadrados (y ≈ α + βx). Um só ponto → β=0.
/// Se todos os x forem iguais, β=0 (linha horizontal na média de y).
(double, double) _regressaoMinimosQuadrados(List<double> xs, List<double> ys) {
  final n = xs.length;
  assert(n == ys.length);
  if (n == 0) return (0, 0);
  if (n == 1) return (ys[0], 0);
  var sumX = 0.0, sumY = 0.0, sumXY = 0.0, sumXX = 0.0;
  for (var i = 0; i < n; i++) {
    sumX += xs[i];
    sumY += ys[i];
    sumXY += xs[i] * ys[i];
    sumXX += xs[i] * xs[i];
  }
  final denom = n * sumXX - sumX * sumX;
  if (denom.abs() < 1e-12) {
    return (sumY / n, 0);
  }
  final beta = (n * sumXY - sumX * sumY) / denom;
  final alpha = (sumY - beta * sumX) / n;
  return (alpha, beta);
}

/// Extrapola a partir do último ponto ([xUltimo], [yUltimo]) mantendo o declive β
/// estimado em [xs]/[ys] (continuação coerente com a tendência já vista).
double _extrapolarComTendencia(
  List<double> xs,
  List<double> ys,
  double xUltimo,
  double yUltimo,
  double xDestino,
) {
  if (xs.isEmpty) return yUltimo;
  final beta = _regressaoMinimosQuadrados(xs, ys).$2;
  if (beta.isNaN || beta.isInfinite) return yUltimo;
  final y = yUltimo + beta * (xDestino - xUltimo);
  if (y.isNaN || y.isInfinite) return yUltimo;
  return y;
}

double _maiorOuUm(List<double> ys) {
  if (ys.isEmpty) return 1;
  return ys.reduce(math.max);
}

int _arredondaEClampaExtr(int v, List<double> ysHistory) {
  final mx = _maiorOuUm(ysHistory);
  final lim = math.max((mx * 12).ceil(), mx + 100);
  return v.clamp(0, lim).toInt();
}

/// Série **diária** para o mês indicado (eixo X = dias 1…último).
///
/// • Meses **já encerrados**: só valores reais (bucket por dia).
/// • Dias **após hoje** (ou mês ainda no futuro): [DashboardLinhaTempoPonto.projecao]
///   com extrapolação pela **tendência** (MMQ) dos valores reais do **mês corrente**
///   de hoje (dias 1…hoje), continuando a partir do saldo do último dia registado.
List<DashboardLinhaTempoPonto> computeSerieTemporalDashboardMes({
  required List<Liminar> items,
  required int ano,
  required int mes,
}) {
  if (items.isEmpty || mes < 1 || mes > 12) return [];
  final hoje = _inicioDia(DateTime.now());
  final df = DateFormat('dd/MM', 'pt_BR');
  final ultimoDia = DateTime(ano, mes + 1, 0).day;
  final ultimoDiaMes = DateTime(ano, mes, ultimoDia);

  final mesPassadoEncerrado = ultimoDiaMes.isBefore(hoje);

  final treinoPrimeiro = DateTime(hoje.year, hoje.month, 1);
  final xs = <double>[];
  final yAtr = <double>[];
  final yEm = <double>[];
  final yCum = <double>[];

  for (var d = 1; d <= hoje.day; d++) {
    final ini = DateTime(hoje.year, hoje.month, d);
    final p = computeDashboardLinhaTempoBucket(
      items: items,
      ini: ini,
      fim: ini,
      rotulo: '',
      hoje: hoje,
    );
    xs.add(ini.difference(treinoPrimeiro).inDays.toDouble());
    yAtr.add(p.atrasadasSaldoFim.toDouble());
    yEm.add(p.emCumprimentoSaldoFim.toDouble());
    yCum.add(p.cumpridasNoPeriodo.toDouble());
  }

  final xUltimo = hoje.difference(treinoPrimeiro).inDays.toDouble();
  final pUltimo = computeDashboardLinhaTempoBucket(
    items: items,
    ini: hoje,
    fim: hoje,
    rotulo: '',
    hoje: hoje,
  );
  final atrU = pUltimo.atrasadasSaldoFim.toDouble();
  final emU = pUltimo.emCumprimentoSaldoFim.toDouble();
  final cumU = pUltimo.cumpridasNoPeriodo.toDouble();

  final out = <DashboardLinhaTempoPonto>[];

  for (var d = 1; d <= ultimoDia; d++) {
    final ini = DateTime(ano, mes, d);
    final dia = _inicioDia(ini);

    if (mesPassadoEncerrado) {
      out.add(
        computeDashboardLinhaTempoBucket(
          items: items,
          ini: ini,
          fim: ini,
          rotulo: df.format(ini),
          hoje: hoje,
        ),
      );
      continue;
    }

    if (!dia.isAfter(hoje)) {
      out.add(
        computeDashboardLinhaTempoBucket(
          items: items,
          ini: ini,
          fim: ini,
          rotulo: df.format(ini),
          hoje: hoje,
        ),
      );
      continue;
    }

    final xDest = ini.difference(treinoPrimeiro).inDays.toDouble();

    final atrP = _arredondaEClampaExtr(
      _extrapolarComTendencia(xs, yAtr, xUltimo, atrU, xDest).round(),
      yAtr,
    );

    final emP = _arredondaEClampaExtr(
      _extrapolarComTendencia(xs, yEm, xUltimo, emU, xDest).round(),
      yEm,
    );

    final cumP = _arredondaEClampaExtr(
      _extrapolarComTendencia(xs, yCum, xUltimo, cumU, xDest).round(),
      yCum,
    );

    out.add(
      DashboardLinhaTempoPonto(
        rotulo: df.format(ini),
        inicio: ini,
        fim: ini,
        cumpridasNoPeriodo: cumP,
        atrasadasSaldoFim: atrP,
        emCumprimentoSaldoFim: emP,
        projecao: true,
      ),
    );
  }

  return out;
}

/// Série alinhada aos mesmos buckets de [computeSerieTemporalLiminares], com três séries para o painel executivo.
List<DashboardLinhaTempoPonto> computeSerieTemporalDashboardLinhas({
  required List<Liminar> items,
  required SerieTemporalGranularidade granularidade,
}) {
  if (items.isEmpty) return [];

  var min = _inicioDia(items.first.dataRecebimento);
  var max = min;
  for (final l in items) {
    final dr = _inicioDia(l.dataRecebimento);
    if (dr.isBefore(min)) min = dr;
    if (dr.isAfter(max)) max = dr;
    final dc = l.dataProtocoloCumprimento;
    if (dc != null) {
      final dcp = _inicioDia(dc);
      if (dcp.isBefore(min)) min = dcp;
      if (dcp.isAfter(max)) max = dcp;
    }
  }
  final hoje = _inicioDia(DateTime.now());
  if (max.isBefore(hoje)) max = hoje;

  final df = DateFormat('dd/MM', 'pt_BR');
  final out = <DashboardLinhaTempoPonto>[];

  void pushBucket(DateTime ini, DateTime fim, String rotulo) {
    out.add(
      computeDashboardLinhaTempoBucket(
        items: items,
        ini: ini,
        fim: fim,
        rotulo: rotulo,
        hoje: hoje,
      ),
    );
  }

  switch (granularidade) {
    case SerieTemporalGranularidade.ano:
      for (var y = min.year; y <= max.year; y++) {
        final ini = DateTime(y, 1, 1);
        final fim = DateTime(y, 12, 31);
        pushBucket(ini, fim, '$y');
      }
      break;
    case SerieTemporalGranularidade.semestre:
      for (var y = min.year; y <= max.year; y++) {
        for (final s in <int>[1, 2]) {
          final ini = DateTime(y, s == 1 ? 1 : 7, 1);
          final fim = DateTime(y, s == 1 ? 6 : 12, s == 1 ? 30 : 31);
          if (fim.isBefore(min) || ini.isAfter(max)) continue;
          pushBucket(ini, fim, 'S$s/$y');
        }
      }
      break;
    case SerieTemporalGranularidade.trimestre:
      for (var y = min.year; y <= max.year; y++) {
        for (var q = 0; q < 4; q++) {
          final m0 = q * 3 + 1;
          final ini = DateTime(y, m0, 1);
          final fim = DateTime(y, m0 + 3, 0);
          if (fim.isBefore(min) || ini.isAfter(max)) continue;
          pushBucket(ini, fim, 'T${q + 1}/$y');
        }
      }
      break;
    case SerieTemporalGranularidade.bimestre:
      for (var y = min.year; y <= max.year; y++) {
        for (var b = 0; b < 6; b++) {
          final m0 = b * 2 + 1;
          final ini = DateTime(y, m0, 1);
          final fim = DateTime(y, m0 + 2, 0);
          if (fim.isBefore(min) || ini.isAfter(max)) continue;
          pushBucket(ini, fim, 'B${b + 1}/$y');
        }
      }
      break;
    case SerieTemporalGranularidade.mes:
      var cy = min.year;
      var cm = min.month;
      while (true) {
        final ini = DateTime(cy, cm, 1);
        final fim = DateTime(cy, cm + 1, 0);
        if (!fim.isBefore(min) && !ini.isAfter(max)) {
          pushBucket(ini, fim, df.format(ini));
        }
        cm++;
        if (cm > 12) {
          cm = 1;
          cy++;
        }
        if (cy > max.year || (cy == max.year && cm > max.month)) break;
      }
      break;
    case SerieTemporalGranularidade.semana:
      DateTime segunda(DateTime d) {
        final wd = d.weekday;
        return _inicioDia(d.subtract(Duration(days: wd - 1)));
      }

      var cur = segunda(min);
      final endW = segunda(max);
      while (!cur.isAfter(endW)) {
        final f = cur.add(const Duration(days: 6));
        if (!f.isBefore(min) && !cur.isAfter(max)) {
          pushBucket(cur, f, df.format(cur));
        }
        cur = cur.add(const Duration(days: 7));
      }
      break;
    case SerieTemporalGranularidade.dia:
      var cur = min;
      while (!cur.isAfter(max)) {
        pushBucket(cur, cur, df.format(cur));
        cur = cur.add(const Duration(days: 1));
      }
      break;
  }

  return out;
}

String labelGranularidadePt(SerieTemporalGranularidade g) {
  switch (g) {
    case SerieTemporalGranularidade.ano:
      return 'Ano';
    case SerieTemporalGranularidade.semestre:
      return 'Semestre';
    case SerieTemporalGranularidade.trimestre:
      return 'Trimestre';
    case SerieTemporalGranularidade.bimestre:
      return 'Bimestre';
    case SerieTemporalGranularidade.mes:
      return 'Mês';
    case SerieTemporalGranularidade.semana:
      return 'Semana';
    case SerieTemporalGranularidade.dia:
      return 'Dia';
  }
}
