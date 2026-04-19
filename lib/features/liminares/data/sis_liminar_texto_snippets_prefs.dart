import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Textos usados recentemente em comunicação assessor/setor (sugestões locais no dispositivo).
abstract final class SisLiminarTextoSnippetsPrefs {
  static const _kAssessor = 'sisliminar_snippets_com_assessor_v1';
  static const _kSetor = 'sisliminar_snippets_com_setor_v1';
  static const _max = 24;

  static Future<List<String>> getAssessor() async => _get(_kAssessor);

  static Future<List<String>> getSetor() async => _get(_kSetor);

  static Future<void> registrarAssessor(String texto) async =>
      _add(_kAssessor, texto);

  static Future<void> registrarSetor(String texto) async => _add(_kSetor, texto);

  static Future<List<String>> _get(String key) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final d = jsonDecode(raw);
      if (d is List) {
        return d.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> _add(String key, String texto) async {
    final t = texto.trim();
    if (t.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    var list = await _get(key);
    list = [t, ...list.where((e) => e.trim() != t)];
    if (list.length > _max) {
      list = list.sublist(0, _max);
    }
    await p.setString(key, jsonEncode(list));
  }
}
