import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'relatorio_custos_excel_snapshot_local_v1';

Future<String?> loadRawJson() async {
  final p = await SharedPreferences.getInstance();
  return p.getString(_prefsKey);
}

Future<void> saveRawJson(String json) async {
  final p = await SharedPreferences.getInstance();
  await p.setString(_prefsKey, json);
}

Future<void> clearRaw() async {
  final p = await SharedPreferences.getInstance();
  await p.remove(_prefsKey);
}
