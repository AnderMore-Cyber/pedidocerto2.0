import 'liminar_models.dart';

/// Regras de prazo em dias úteis (seg–sex, sem feriados — v1).
DateTime calcularPrazoFinalPorPrioridade(DateTime dataRecebimento, PrioridadeLiminar p) {
  return addBusinessDays(dataRecebimento, p.diasUteisPadrao);
}

/// Adiciona [diasUteis] dias úteis à data (ignora sáb/dom).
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

/// Semáforo visual pelo tempo até o prazo final.
/// Vermelho: vencido ou < 24h; Amarelo: 24h–72h; Verde: > 72h.
String semaforoPrazo(DateTime? prazoFinal, DateTime agora) {
  if (prazoFinal == null) return 'verde';
  final fim = DateTime(prazoFinal.year, prazoFinal.month, prazoFinal.day);
  final hoje = DateTime(agora.year, agora.month, agora.day);
  if (hoje.isAfter(fim)) return 'vermelho';
  final diff = fim.difference(hoje).inHours;
  if (diff < 24) return 'vermelho';
  if (diff < 72) return 'amarelo';
  return 'verde';
}

/// Horas até o prazo (negativo se vencido).
Duration? duracaoAtePrazo(DateTime? prazoFinal, DateTime agora) {
  if (prazoFinal == null) return null;
  final fim = DateTime(prazoFinal.year, prazoFinal.month, prazoFinal.day, 23, 59, 59);
  return fim.difference(agora);
}
