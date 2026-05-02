import 'package:shared_preferences/shared_preferences.dart';

/// Quando o utilizador escolhe «Parar avisos», não volta a mostrar pop-ups de
/// alerta **neste mesmo dia civil local**. No dia seguinte os pop-ups voltam.
class SisLiminarAlertasPopupSilencioPrefs {
  static String _uidKey(String? usuarioId) {
    final u = usuarioId?.trim();
    return 'sis_liminar_popup_alertas_silencio_dia_${u != null && u.isNotEmpty ? u : 'anon'}';
  }

  static String diaLocal(DateTime local) =>
      '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';

  static String diaLocalHoje([DateTime? agora]) =>
      diaLocal(agora ?? DateTime.now());

  /// Valor gravado (`yyyy-MM-dd`) ou null se não há silêncio.
  static Future<String?> getDiaSilenciado(String? usuarioId) async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_uidKey(usuarioId));
  }

  static Future<void> silenciarRestanteDoDiaLocal({
    required String? usuarioId,
    DateTime? agora,
  }) async {
    final dia = diaLocalHoje(agora);
    final p = await SharedPreferences.getInstance();
    await p.setString(_uidKey(usuarioId), dia);
  }

  /// [diaSalvo] é o valor lido dos prefs.
  static bool diaSalvoEhHoje(String? diaSalvo, [DateTime? agora]) {
    if (diaSalvo == null || diaSalvo.isEmpty) return false;
    return diaSalvo == diaLocalHoje(agora);
  }
}
