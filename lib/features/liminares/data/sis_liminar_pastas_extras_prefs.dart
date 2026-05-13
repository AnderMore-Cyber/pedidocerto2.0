import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/liminar_assessoramento_pastas.dart';

/// Pastas adicionais (número ≥ 6) cadastradas em Configurações — persistência local.
class SisLiminarPastasExtrasPrefs {
  static const _key = 'sis_liminar_pastas_extras_v1';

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
        if (ex.numero >= 6 && ex.titulo.trim().isNotEmpty) {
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
        .where((e) => e.numero >= 6 && e.titulo.trim().isNotEmpty)
        .toList()
      ..sort((a, b) => a.numero.compareTo(b.numero));
    await p.setString(
      _key,
      jsonEncode([for (final e in ok) e.toJson()]),
    );
    LiminarPastasCatalog.setExtras(ok);
  }

  /// Mesmas pastas (número + título + sigla), ordem irrelevante.
  static bool listasEquivalentes(
    List<LiminarPastaExtra> a,
    List<LiminarPastaExtra> b,
  ) {
    if (a.length != b.length) return false;
    final ma = {for (final e in a) e.numero: e};
    final mb = {for (final e in b) e.numero: e};
    if (ma.length != mb.length) return false;
    for (final n in ma.keys) {
      final x = ma[n]!;
      final y = mb[n];
      if (y == null) return false;
      if (x.titulo != y.titulo || x.sigla != y.sigla) return false;
    }
    return true;
  }
}
