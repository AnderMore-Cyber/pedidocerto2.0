import 'liminar_models.dart';

/// Indica se o alerta deve aparecer para o usuário atual.
bool alertaLiminarVisivelParaUsuario(
  AlertaLiminar a,
  String? usuarioId, {
  required bool verTodosOsAlertas,
}) {
  if (verTodosOsAlertas) return true;
  final d = a.destinatarioUsuarioId?.trim();
  if (d == null || d.isEmpty) return true;
  final u = usuarioId?.trim();
  if (u == null || u.isEmpty) return false;
  return d == u;
}

/// Conta alertas não lidos visíveis ao usuário.
int contarAlertasNaoLidosVisiveis(
  List<AlertaLiminar> alertas,
  String? usuarioId, {
  required bool verTodosOsAlertas,
}) {
  var n = 0;
  for (final a in alertas) {
    if (a.lido) continue;
    if (alertaLiminarVisivelParaUsuario(
      a,
      usuarioId,
      verTodosOsAlertas: verTodosOsAlertas,
    )) {
      n++;
    }
  }
  return n;
}
