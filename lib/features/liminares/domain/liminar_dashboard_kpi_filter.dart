import 'liminar_alertas_visibilidade.dart';
import 'liminar_models.dart';

/// KPI tocável no dashboard: ao selecionar, pastas e painéis usam só liminares deste recorte.
enum DashboardKpiFiltro {
  nenhum,
  ativas,
  alertasNaoLidos,
  vencendo24h,
  vencendo72h,
  cumpridasSemana,
  emAtrasoPrazo,
  aguardandoManifestacao,
  valorEmCarteira,
  ligadasSecretarioSaudeMt,
}

/// Índice do cartão na grade (0..8) ↔ filtro (exceto [nenhum]).
DashboardKpiFiltro dashboardKpiFiltroPorIndiceCartao(int i) {
  switch (i) {
    case 0:
      return DashboardKpiFiltro.ativas;
    case 1:
      return DashboardKpiFiltro.alertasNaoLidos;
    case 2:
      return DashboardKpiFiltro.vencendo24h;
    case 3:
      return DashboardKpiFiltro.vencendo72h;
    case 4:
      return DashboardKpiFiltro.cumpridasSemana;
    case 5:
      return DashboardKpiFiltro.emAtrasoPrazo;
    case 6:
      return DashboardKpiFiltro.aguardandoManifestacao;
    case 7:
      return DashboardKpiFiltro.valorEmCarteira;
    case 8:
      return DashboardKpiFiltro.ligadasSecretarioSaudeMt;
    default:
      return DashboardKpiFiltro.nenhum;
  }
}

int? _horasAteFimDoDiaPrazo(Liminar l, DateTime agora) {
  final pf = l.prazoFinal;
  if (pf == null) return null;
  final fim = DateTime(pf.year, pf.month, pf.day, 23, 59, 59);
  return fim.difference(agora).inHours;
}

bool _cumpridaNaSemanaAtual(Liminar l, DateTime agora) {
  if (!l.isCumprida) return false;
  final dp = l.dataProtocoloCumprimento;
  if (dp == null) return false;
  final inicioSemana = agora.subtract(Duration(days: agora.weekday - 1));
  final fimSemana = inicioSemana.add(const Duration(days: 7));
  return !dp.isBefore(inicioSemana) && dp.isBefore(fimSemana);
}

/// Recorte de liminares conforme o KPI selecionado (mesma lógica dos contadores do dashboard).
List<Liminar> liminaresAposFiltroKpi(
  List<Liminar> todos,
  DashboardKpiFiltro filtro,
  DateTime agora,
  List<AlertaLiminar> alertas, {
  String? usuarioIdAlertas,
  bool administradorVeTodasPastasAlertas = false,
}) {
  if (filtro == DashboardKpiFiltro.nenhum) return todos;

  final idsComAlertaNaoLido = <String>{
    for (final a in alertas)
      if (!a.lido &&
          a.liminarId != null &&
          a.liminarId!.trim().isNotEmpty &&
          alertaLiminarVisivelParaUsuario(
            a,
            usuarioIdAlertas,
            verTodosOsAlertas: administradorVeTodasPastasAlertas,
          ))
        a.liminarId!.trim(),
  };

  return todos.where((l) {
    switch (filtro) {
      case DashboardKpiFiltro.nenhum:
        return true;
      case DashboardKpiFiltro.ativas:
        return !l.isCumprida;
      case DashboardKpiFiltro.alertasNaoLidos:
        return idsComAlertaNaoLido.contains(l.id);
      case DashboardKpiFiltro.vencendo24h:
        if (l.isCumprida) return false;
        final h = _horasAteFimDoDiaPrazo(l, agora);
        return h != null && h >= 0 && h <= 24;
      case DashboardKpiFiltro.vencendo72h:
        if (l.isCumprida) return false;
        final h = _horasAteFimDoDiaPrazo(l, agora);
        return h != null && h > 24 && h <= 72;
      case DashboardKpiFiltro.cumpridasSemana:
        return _cumpridaNaSemanaAtual(l, agora);
      case DashboardKpiFiltro.emAtrasoPrazo:
        if (l.isCumprida) return false;
        final h = _horasAteFimDoDiaPrazo(l, agora);
        return h != null && h < 0;
      case DashboardKpiFiltro.aguardandoManifestacao:
        return l.status == StatusLiminar.aguardandoManifestacao;
      case DashboardKpiFiltro.valorEmCarteira:
        return !l.isCumprida && (l.valorCausa ?? 0) > 0;
      case DashboardKpiFiltro.ligadasSecretarioSaudeMt:
        return !l.isCumprida && l.ligadaSecretarioSaudeMt;
    }
  }).toList();
}

String legendaFiltroKpi(DashboardKpiFiltro f) {
  switch (f) {
    case DashboardKpiFiltro.nenhum:
      return '';
    case DashboardKpiFiltro.ativas:
      return 'Liminares ativas';
    case DashboardKpiFiltro.alertasNaoLidos:
      return 'Com alerta não lido';
    case DashboardKpiFiltro.vencendo24h:
      return 'Vencendo em até 24h (fim do dia do prazo)';
    case DashboardKpiFiltro.vencendo72h:
      return 'Vencendo em 25h a 72h';
    case DashboardKpiFiltro.cumpridasSemana:
      return 'Cumpridas na semana corrente';
    case DashboardKpiFiltro.emAtrasoPrazo:
      return 'Prazo final vencido (calendário)';
    case DashboardKpiFiltro.aguardandoManifestacao:
      return 'Aguardando manifestação';
    case DashboardKpiFiltro.valorEmCarteira:
      return 'Ativas com valor da causa informado';
    case DashboardKpiFiltro.ligadasSecretarioSaudeMt:
      return 'Prioridade máxima — ligadas ao Secretário de Saúde (MT)';
  }
}
