import 'package:shared_preferences/shared_preferences.dart';

/// Última revisão do aviso global que o usuário dispensou (ISO 8601 UTC do [updated_at]).
class SistemaAvisoGlobalPrefs {
  static const _key = 'sistema_aviso_global_ultima_revisao_v1';

  static Future<String?> carregarUltimaRevisaoDispensada() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_key);
  }

  static Future<void> registrarDispensa(String updatedAtIsoUtc) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, updatedAtIsoUtc);
  }
}
