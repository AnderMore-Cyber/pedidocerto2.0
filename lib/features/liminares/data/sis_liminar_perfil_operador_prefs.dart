import 'package:shared_preferences/shared_preferences.dart';

import '../domain/sis_liminar_perfil_operador.dart';

/// Perfil operacional do usuário **apenas no módulo SisLiminar** (Gerente, Administrativo, Assessor, Responsável pelo setor).
class SisLiminarPerfilOperadorPrefs {
  static const _key = 'sis_liminar_perfil_operador';

  static Future<SisLiminarPerfilOperador?> getPerfil() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_key);
    return SisLiminarPerfilOperador.tryParse(s);
  }

  static Future<void> setPerfil(SisLiminarPerfilOperador? perfil) async {
    final prefs = await SharedPreferences.getInstance();
    if (perfil == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, perfil.dbValue);
    }
  }
}
