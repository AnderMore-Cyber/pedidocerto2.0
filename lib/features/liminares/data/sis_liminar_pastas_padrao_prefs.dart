import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/liminar_assessoramento_pastas.dart';

/// Títulos/siglas personalizados das pastas 1–5 — persistência local.
class SisLiminarPastasPadraoPrefs {
  static const _key = 'sis_liminar_pastas_padrao_v1';

  static Future<List<LiminarPastaExtra>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final out = <LiminarPastaExtra>[];
      for (final e in decoded) {
        if (e is! Map) continue;
        final ex = LiminarPastaExtra.fromJson(Map<String, dynamic>.from(e));
        if (ex.numero >= 1 &&
            ex.numero <= 5 &&
            ex.titulo.trim().isNotEmpty) {
          out.add(ex);
        }
      }
      out.sort((a, b) => a.numero.compareTo(b.numero));
      return out;
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<LiminarPastaExtra> list) async {
    final p = await SharedPreferences.getInstance();
    final ok = list
        .where(
          (e) =>
              e.numero >= 1 &&
              e.numero <= 5 &&
              e.titulo.trim().isNotEmpty,
        )
        .toList()
      ..sort((a, b) => a.numero.compareTo(b.numero));
    await p.setString(
      _key,
      jsonEncode([for (final e in ok) e.toJson()]),
    );
    LiminarPastasCatalog.setPadraoOverrides(ok);
  }
}
