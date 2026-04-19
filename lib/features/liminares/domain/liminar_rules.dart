import 'dart:math' as math;

import 'liminar_models.dart';

/// Prazo final a partir da **data de recebimento**, usando prioridade clínica (SUS) e DP estadual.
/// Contam-se **dias corridos** (calendário); prevalece o prazo **mais restritivo** (menor quantidade de dias).
DateTime calcularPrazoFinalPorClassificacao(
  DateTime dataRecebimento,
  PrioridadeLiminar prioridadeClinica,
  PrioridadeDpEstadual prioridadeDp,
) {
  final dias = diasCorridosPrazoFinalEfetivos(prioridadeClinica, prioridadeDp);
  return addCalendarDays(dataRecebimento, dias);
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

/// Status para lista e ficha: **Cumprida** só quando todas as pastas citadas tiverem
/// [LiminarTrilhaPasta.situacaoCumprimento] == [SituacaoGeralLiminar.cumprido].
/// Com protocolo global ou [StatusLiminar.cumprida] nos dados, mas pastas pendentes,
/// exibe **Em cumprimento** (ou **Atrasada** se o prazo judicial tiver vencido).
StatusLiminar statusParaExibicao(Liminar l, DateTime agora) {
  if (l.fluxoPastas.isNotEmpty) {
    if (!_todasPastasComCumprimentoInformado(l)) {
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
    return StatusLiminar.cumprida;
  }
  return calcularStatusAutomatico(l, agora);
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
