import 'package:shared_preferences/shared_preferences.dart';

import '../domain/sis_liminar_simulacao_perfil.dart';

/// Preferência local: simulação de perfil (somente útil quando o usuário é administrador global).
class SisLiminarSimulacaoPrefs {
  static const _key = 'sis_liminar_simulacao_perfil';

  static Future<SisLiminarSimulacaoPerfil> getModo() async {
    final p = await SharedPreferences.getInstance();
    return SisLiminarSimulacaoPerfilX.parseStored(p.getString(_key));
  }

  static Future<void> setModo(SisLiminarSimulacaoPerfil modo) async {
    final prefs = await SharedPreferences.getInstance();
    if (modo == SisLiminarSimulacaoPerfil.nenhum) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, modo.storageValue);
    }
  }
}
