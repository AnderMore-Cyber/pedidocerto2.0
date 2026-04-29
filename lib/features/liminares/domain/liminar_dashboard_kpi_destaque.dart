import 'liminar_alertas_visibilidade.dart';
import 'liminar_models.dart';
import 'sis_liminar_perfil_operador.dart';

/// Qual KPI do dashboard está em evidência; o recorte interage com os painéis abaixo.
enum DashboardKpiDestaque {
  nenhum,
  ativas,
  alertasNaoLidos,
  integralmenteCumpridas,
  cumprimentoParcial,
  emCumprimentoAndamento,
  emAtrasoPrazo,
  aguardandoManifestacao,
  valorEmCarteira,
  ligadasSecretarioSaudeMt,
  sobrestadoPreliminar,
}

/// Índice do cartão na grade (0..9) ↔ critério de destaque (exceto [nenhum]).
DashboardKpiDestaque dashboardKpiDestaquePorIndiceCartao(int i) {
  switch (i) {
    case 0:
      return DashboardKpiDestaque.ativas;
    case 1:
      return DashboardKpiDestaque.alertasNaoLidos;
    case 2:
      return DashboardKpiDestaque.integralmenteCumpridas;
    case 3:
      return DashboardKpiDestaque.cumprimentoParcial;
    case 4:
      return DashboardKpiDestaque.emCumprimentoAndamento;
    case 5:
      return DashboardKpiDestaque.emAtrasoPrazo;
    case 6:
      return DashboardKpiDestaque.aguardandoManifestacao;
    case 7:
      return DashboardKpiDestaque.valorEmCarteira;
    case 8:
      return DashboardKpiDestaque.ligadasSecretarioSaudeMt;
    case 9:
      return DashboardKpiDestaque.sobrestadoPreliminar;
    default:
      return DashboardKpiDestaque.nenhum;
  }
}

int? _horasAteFimDoDiaPrazo(Liminar l, DateTime agora) {
  final pf = l.prazoFinal;
  if (pf == null) return null;
  final fim = DateTime(pf.year, pf.month, pf.day, 23, 59, 59);
  return fim.difference(agora).inHours;
}

/// Subconjunto de liminares que satisfazem o mesmo critério do cartão KPI (métricas / listagens).
List<Liminar> liminaresPorCriterioDestaqueKpi(
  List<Liminar> todos,
  DashboardKpiDestaque criterio,
  DateTime agora,
  List<AlertaLiminar> alertas, {
  String? usuarioIdAlertas,
  bool administradorVeTodasPastasAlertas = false,
  List<LiminarSetor> setoresAlertas = const [],
  SisLiminarPerfilOperador? perfilAlertas,
  Set<int>? pastasPermitidasOverrideAlertas,
}) {
  if (criterio == DashboardKpiDestaque.nenhum) return todos;

  final mapLim = {for (final l in todos) l.id: l};
  final idsComAlertaNaoLido = <String>{
    for (final a in alertas)
      if (!a.lido &&
          a.liminarId != null &&
          a.liminarId!.trim().isNotEmpty &&
          alertaLiminarVisivelParaUsuario(
            a,
            usuarioIdAlertas,
            verTodosOsAlertas: administradorVeTodasPastasAlertas,
            setores: setoresAlertas,
            perfilOperador: perfilAlertas,
            pastasPermitidasOverride: pastasPermitidasOverrideAlertas,
            liminarPorId: (id) => mapLim[id],
          ))
        a.liminarId!.trim(),
  };

  return todos.where((l) {
    switch (criterio) {
      case DashboardKpiDestaque.nenhum:
        return true;
      case DashboardKpiDestaque.ativas:
        return !l.isCumprida;
      case DashboardKpiDestaque.alertasNaoLidos:
        return idsComAlertaNaoLido.contains(l.id);
      case DashboardKpiDestaque.integralmenteCumpridas:
        return l.isCumprida && !l.cumprimentoParcial;
      case DashboardKpiDestaque.cumprimentoParcial:
        return l.cumprimentoParcial;
      case DashboardKpiDestaque.emCumprimentoAndamento:
        return !l.isCumprida && l.status == StatusLiminar.emCumprimento;
      case DashboardKpiDestaque.emAtrasoPrazo:
        if (l.isCumprida) return false;
        final h = _horasAteFimDoDiaPrazo(l, agora);
        return h != null && h < 0;
      case DashboardKpiDestaque.aguardandoManifestacao:
        return l.status == StatusLiminar.aguardandoManifestacao;
      case DashboardKpiDestaque.valorEmCarteira:
        return !l.isCumprida && (l.valorCausa ?? 0) > 0;
      case DashboardKpiDestaque.ligadasSecretarioSaudeMt:
        return !l.isCumprida && l.ligadaSecretarioSaudeMt;
      case DashboardKpiDestaque.sobrestadoPreliminar:
        return !l.isCumprida && l.isPreliminar;
    }
  }).toList();
}

String legendaDestaqueKpi(DashboardKpiDestaque d) {
  switch (d) {
    case DashboardKpiDestaque.nenhum:
      return '';
    case DashboardKpiDestaque.ativas:
      return 'Liminares ativas';
    case DashboardKpiDestaque.alertasNaoLidos:
      return 'Com alerta não lido';
    case DashboardKpiDestaque.integralmenteCumpridas:
      return 'Cumpridas integralmente (todas as pastas / protocolo)';
    case DashboardKpiDestaque.cumprimentoParcial:
      return 'Cumprimento parcial (pastas mistas)';
    case DashboardKpiDestaque.emCumprimentoAndamento:
      return 'Em cumprimento (status operacional)';
    case DashboardKpiDestaque.emAtrasoPrazo:
      return 'Prazo final vencido (calendário)';
    case DashboardKpiDestaque.aguardandoManifestacao:
      return 'Aguardando manifestação';
    case DashboardKpiDestaque.valorEmCarteira:
      return 'Ativas com valor da causa informado';
    case DashboardKpiDestaque.ligadasSecretarioSaudeMt:
      return 'Prioridade máxima — ligadas ao Secretário de Saúde (MT)';
    case DashboardKpiDestaque.sobrestadoPreliminar:
      return 'Cadastro Sobrestado (pré-liminar)';
  }
}
