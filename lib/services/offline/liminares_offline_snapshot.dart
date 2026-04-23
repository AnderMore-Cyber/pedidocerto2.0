import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'pedido_certo_offline_idb.dart';

/// Snapshot bruto das tabelas `liminares` e `liminar_alertas` (linhas como no Supabase).
abstract final class LiminaresOfflineSnapshot {
  static Future<void> save({
    required List<Map<String, dynamic>> liminares,
    required List<Map<String, dynamic>> alertas,
  }) async {
    if (!kIsWeb) return;
    final payload = jsonEncode({
      'v': 1,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'liminares': liminares,
      'alertas': alertas,
    });
    await offlineKvPut(kvKeyLiminaresSnapshot, payload);
  }

  static Future<
      ({
        List<Map<String, dynamic>> liminares,
        List<Map<String, dynamic>> alertas,
      })?> load() async {
    if (!kIsWeb) return null;
    final raw = await offlineKvGet(kvKeyLiminaresSnapshot);
    if (raw == null || raw.isEmpty) return null;
    try {
      final dec = jsonDecode(raw) as Map<String, dynamic>;
      final L = dec['liminares'];
      final A = dec['alertas'];
      if (L is! List || A is! List) return null;
      return (
        liminares: L.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
        alertas: A.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );
    } catch (_) {
      return null;
    }
  }
}
