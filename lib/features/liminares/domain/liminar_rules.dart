import 'dart:math' as math;

import 'liminar_models.dart';

/// Prazo final a partir da **data e hora de recebimento**, prioridade clínica (SUS) e DP estadual.
/// Nas escalas DP **P1–P3** usam-se **dias corridos** no calendário; em **P0**, o Estado pode operar por
/// **horas corridas** (2 / 6 / 12 / 24). Prevalece o instante mais restritivo (o primeiro a ocorrer).
DateTime calcularPrazoFinalPorClassificacao(
  DateTime dataRecebimento,
  PrioridadeLiminar prioridadeClinica,
  PrioridadeDpEstadual prioridadeDp, {
  int? prioridadeDpP0Horas,
}) {
  final deadlineClin =
      addCalendarDays(dataRecebimento, prioridadeClinica.diasUteisPadrao);

  final DateTime deadlineDp;
  if (prioridadeDp == PrioridadeDpEstadual.p0) {
    var h = prioridadeDpP0Horas ?? 24;
    if (h != 2 && h != 6 && h != 12 && h != 24) h = 24;
    deadlineDp = dataRecebimento.add(Duration(hours: h));
  } else {
    deadlineDp = addCalendarDays(
        dataRecebimento, prioridadeDp.diasUteisPadraoOperacional);
  }

  return deadlineClin.isBefore(deadlineDp) ? deadlineClin : deadlineDp;
}

/// Quantidade de dias corridos efetiva no cálculo (exibir no cadastro / resumo).
int diasCorridosPrazoFinalEfetivos(
  PrioridadeLiminar prioridadeClinica,
  PrioridadeDpEstadual prioridadeDp,
) =>
    math.min(prioridadeClinica.diasUteisPadrao, prioridadeDp.diasUteisPadraoOperacional);

/// Soma [dias] dias **corridos** à data de recebimento (inclui sábados e domingos).
DateTime addCalendarDays(DateTime inicio, int dias) {
  if (dias <= 0) return _normalizeDate(inicio);
  return _normalizeDate(inicio).add(Duration(days: dias));
}

/// Equivalente a [calcularPrazoFinalPorClassificacao] com DP **P3** (compatível com fluxos antigos).
DateTime calcularPrazoFinalPorPrioridade(DateTime dataRecebimento, PrioridadeLiminar p) {
  return calcularPrazoFinalPorClassificacao(dataRecebimento, p, PrioridadeDpEstadual.p3);
}

/// Adiciona [diasUteis] dias úteis à data (ignora sáb/dom). Não usado no prazo final da liminar.
DateTime addBusinessDays(DateTime inicio, int diasUteis) {
  if (diasUteis <= 0) return _normalizeDate(inicio);
  var d = _normalizeDate(inicio);
  var rest = diasUteis;
  while (rest > 0) {
    d = d.add(const Duration(days: 1));
    final wd = d.weekday;
    if (wd != DateTime.saturday && wd != DateTime.sunday) {
      rest--;
    }
  }
  return d;
}

DateTime _normalizeDate(DateTime dt) =>
    DateTime(dt.year, dt.month, dt.day);

/// Atualiza status conforme datas atuais e fluxo (regra simplificada).
StatusLiminar calcularStatusAutomatico(Liminar l, DateTime agora) {
  if (l.dataProtocoloCumprimento != null) {
    return StatusLiminar.cumprida;
  }
  final pf = l.prazoFinal;
  if (pf != null) {
    final fimDia = DateTime(pf.year, pf.month, pf.day);
    final hoje = DateTime(agora.year, agora.month, agora.day);
    if (hoje.isAfter(fimDia)) {
      return StatusLiminar.atrasada;
    }
  }
  if (l.dataEncaminhamentoSetor != null && l.dataRetornoSetor == null) {
    return StatusLiminar.emCumprimento;
  }
  if (l.status == StatusLiminar.aguardandoManifestacao) {
    return StatusLiminar.aguardandoManifestacao;
  }
  return StatusLiminar.aCumprir;
}

bool _todasPastasComCumprimentoInformado(Liminar l) {
  if (l.fluxoPastas.isEmpty) return true;
  for (final t in l.fluxoPastas) {
    if (t.situacaoCumprimento != SituacaoGeralLiminar.cumprido) {
      return false;
    }
  }
  return true;
}

int _quantidadePastasSituacaoEmCumprimento(Liminar l) {
  var n = 0;
  for (final t in l.fluxoPastas) {
    if (t.situacaoCumprimento == SituacaoGeralLiminar.emCumprimento) n++;
  }
  return n;
}

/// Status para lista e ficha: **Cumprida** só quando todas as pastas citadas tiverem
/// [LiminarTrilhaPasta.situacaoCumprimento] == [SituacaoGeralLiminar.cumprido].
/// Com protocolo global ou [StatusLiminar.cumprida] nos dados, mas pastas pendentes,
/// exibe **Em cumprimento** (ou **Atrasada** se o prazo judicial tiver vencido).
///
/// Quando há **uma única pasta** citada em [SituacaoGeralLiminar.emCumprimento], o status
/// não deve ser **Atrasada** só pelo prazo vencido — permanece **Em cumprimento**.
/// Com **várias pastas** citadas e **exatamente uma** em [SituacaoGeralLiminar.emCumprimento],
/// exibe **Em cumprimento parcial**.
StatusLiminar statusParaExibicao(Liminar l, DateTime agora) {
  if (l.fluxoPastas.isEmpty) {
    return calcularStatusAutomatico(l, agora);
  }
  if (_todasPastasComCumprimentoInformado(l)) {
    return StatusLiminar.cumprida;
  }

  final nCited = l.fluxoPastas.length;
  final nEm = _quantidadePastasSituacaoEmCumprimento(l);

  if (nCited > 1 && nEm == 1) {
    return StatusLiminar.emCumprimentoParcial;
  }

  if (nCited == 1 && nEm == 1) {
    final base = calcularStatusAutomatico(l, agora);
    if (base == StatusLiminar.cumprida) return StatusLiminar.cumprida;
    if (base == StatusLiminar.atrasada) return StatusLiminar.emCumprimento;
    return base;
  }

  final base = calcularStatusAutomatico(l, agora);
  if (base == StatusLiminar.cumprida) {
    final pf = l.prazoFinal;
    if (pf != null) {
      final fimDia = DateTime(pf.year, pf.month, pf.day);
      final hoje = DateTime(agora.year, agora.month, agora.day);
      if (hoje.isAfter(fimDia)) return StatusLiminar.atrasada;
    }
    return StatusLiminar.emCumprimento;
  }
  return base;
}

/// Semáforo visual pelo tempo até o **fim do dia** do prazo final (alinhado ao dashboard).
/// Usa horas reais restantes, não só “dias corridos” entre meias-noites (evita “72h” com prazo amanhã).
/// Vermelho: vencido ou ≤24h; Amarelo: 25h–72h; Verde: >72h.
String semaforoPrazo(DateTime? prazoFinal, DateTime agora) {
  if (prazoFinal == null) return 'verde';
  final fimDia = DateTime(
    prazoFinal.year,
    prazoFinal.month,
    prazoFinal.day,
    23,
    59,
    59,
  );
  final h = fimDia.difference(agora).inHours;
  if (h < 0) return 'vermelho';
  if (h <= 24) return 'vermelho';
  if (h <= 72) return 'amarelo';
  return 'verde';
}

/// Texto curto para exibir junto à data do prazo (não usa “72h” fixo quando faltam menos horas).
String rotuloPrazoSemaforoExibicao(DateTime? prazoFinal, DateTime agora) {
  if (prazoFinal == null) return '—';
  final dur = duracaoAtePrazo(prazoFinal, agora);
  if (dur == null) return '—';
  if (dur.isNegative) return 'Risco / vencido';
  final s = semaforoPrazo(prazoFinal, agora);
  if (s == 'verde') return 'Dentro do prazo';
  if (s == 'vermelho') {
    return 'Urgente (≤24h até o fim do prazo)';
  }
  final h = dur.inHours;
  return 'Atenção (~${h}h restantes)';
}

/// Horas até o prazo (negativo se vencido).
Duration? duracaoAtePrazo(DateTime? prazoFinal, DateTime agora) {
  if (prazoFinal == null) return null;
  final fim = DateTime(prazoFinal.year, prazoFinal.month, prazoFinal.day, 23, 59, 59);
  return fim.difference(agora);
}
