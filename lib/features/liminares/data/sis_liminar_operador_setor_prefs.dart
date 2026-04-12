import 'package:shared_preferences/shared_preferences.dart';

/// Setor competente do operador no SisLiminar (obrigatório para rastrear aberturas pelo setor).
class SisLiminarOperadorSetorPrefs {
  static const _key = 'sis_liminar_meu_setor_id';

  static Future<String?> getSetorId() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_key);
  }

  static Future<void> setSetorId(String? id) async {
    final p = await SharedPreferences.getInstance();
    if (id == null || id.isEmpty) {
      await p.remove(_key);
    } else {
      await p.setString(_key, id);
    }
  }
}
