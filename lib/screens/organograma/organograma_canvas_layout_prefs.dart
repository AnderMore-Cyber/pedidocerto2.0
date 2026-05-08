import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistência local das posições dos nós no diagrama (por governo).
abstract final class OrganogramaCanvasLayoutPrefs {
  static const _prefix = 'organograma_canvas_layout_v1_';

  static Future<Map<String, Offset>> carregar(String governoId) async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('$_prefix$governoId');
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map(
        (k, v) => MapEntry(
          k,
          Offset(
            (v['dx'] as num).toDouble(),
            (v['dy'] as num).toDouble(),
          ),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> salvar(
      String governoId, Map<String, Offset> posicoes) async {
    final sp = await SharedPreferences.getInstance();
    final payload = {
      for (final e in posicoes.entries)
        e.key: {'dx': e.value.dx, 'dy': e.value.dy},
    };
    await sp.setString('$_prefix$governoId', jsonEncode(payload));
  }
}
