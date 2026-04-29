import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';
import 'sis_liminar_perfil_operador.dart';
import 'sis_liminar_visibilidade.dart';

/// Indica se o alerta deve aparecer para o usuário atual.
///
/// Gerentes/alta gestão/administradores usam [verTodosOsAlertas].
/// Caso contrário: destinatário explícito, ou âncoras por liminar (`[liminarPorId]` + [perfilOperador]),
/// ou pela pasta ([tipoBadge]) cruzando [setores].
bool alertaLiminarVisivelParaUsuario(
  AlertaLiminar a,
  String? usuarioId, {
  required bool verTodosOsAlertas,
  List<LiminarSetor> setores = const [],
  SisLiminarPerfilOperador? perfilOperador,
  Set<int>? pastasPermitidasOverride,
  Liminar? Function(String id)? liminarPorId,
}) {
  if (verTodosOsAlertas) return true;
  final u = usuarioId?.trim();
  if (u == null || u.isEmpty) return false;

  final d = a.destinatarioUsuarioId?.trim();
  if (d != null && d.isNotEmpty) {
    return d == u;
  }

  Liminar? lim;
  final lid = a.liminarId?.trim();
  if (lid != null && lid.isNotEmpty && liminarPorId != null) {
    lim = liminarPorId(lid);
  }

  if (lim != null && perfilOperador != null) {
    if (liminarVisivelParaPerfilOperador(
      perfil: perfilOperador,
      usuarioId: u,
      liminar: lim,
      setores: setores,
      pastasPermitidasOverride: pastasPermitidasOverride,
    )) {
      return true;
    }
  }

  final nPast = numeroPastaPorTipoBadge(a.tipoBadge);
  if (setores.isNotEmpty && nPast != null) {
    return pastasVinculoDiretoUsuario(u, setores).contains(nPast);
  }

  /// Sem vínculos de setores no cliente: não presume escopo — evita vazar alerta geral.
  return false;
}

/// Conta alertas não lidos visíveis ao usuário.
int contarAlertasNaoLidosVisiveis(
  List<AlertaLiminar> alertas,
  String? usuarioId, {
  required bool verTodosOsAlertas,
  List<LiminarSetor> setores = const [],
  SisLiminarPerfilOperador? perfilOperador,
  Set<int>? pastasPermitidasOverride,
  Liminar? Function(String id)? liminarPorId,
}) {
  var n = 0;
  for (final a in alertas) {
    if (a.lido) continue;
    if (alertaLiminarVisivelParaUsuario(
      a,
      usuarioId,
      verTodosOsAlertas: verTodosOsAlertas,
      setores: setores,
      perfilOperador: perfilOperador,
      pastasPermitidasOverride: pastasPermitidasOverride,
      liminarPorId: liminarPorId,
    )) {
      n++;
    }
  }
  return n;
}
