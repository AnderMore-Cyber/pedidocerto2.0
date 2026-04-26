import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _tabela = 'usuario_fluxo_diagrama';
const _kVersao = 1;

String _chaveLocal(String? userId) {
  final u = userId?.trim();
  if (u == null || u.isEmpty) return 'fluxo_diagrama_local_anon';
  return 'fluxo_diagrama_local_$u';
}

/// Carrega e grava o JSON do diagrama: Supabase (se logado) com fallback em [SharedPreferences].
class FluxoDiagramaStorage {
  FluxoDiagramaStorage._();

  static final FluxoDiagramaStorage instance = FluxoDiagramaStorage._();

  String? get _uid => Supabase.instance.client.auth.currentUser?.id;

  /// Retorna o JSON do diagrama, ou `null` se nao houver nada salvo.
  Future<String?> carregar() async {
    final uid = _uid;
    final jNuvem = await _carregarSupabase(uid);
    if (jNuvem != null && jNuvem.trim().isNotEmpty) {
      await _salvarSoLocal(uid, jNuvem);
      return jNuvem;
    }
    return _carregarSoLocal(uid);
  }

  Future<String?> _carregarSupabase(String? uid) async {
    if (uid == null || uid.isEmpty) return null;
    try {
      final row = await Supabase.instance.client
          .from(_tabela)
          .select('diagrama_json')
          .eq('usuario_id', uid)
          .maybeSingle();
      if (row == null) return null;
      final raw = row['diagrama_json'];
      if (raw == null) return null;
      if (raw is String) return raw.trim().isEmpty ? null : raw;
      return jsonEncode(raw);
    } catch (e) {
      debugPrint('FluxoDiagramaStorage carregar Supabase: $e');
      return null;
    }
  }

  Future<String?> _carregarSoLocal(String? uid) async {
    try {
      final sp = await SharedPreferences.getInstance();
      return sp.getString(_chaveLocal(uid));
    } catch (e) {
      debugPrint('FluxoDiagramaStorage carregar local: $e');
      return null;
    }
  }

  Future<void> _salvarSoLocal(String? uid, String json) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_chaveLocal(uid), json);
  }

  /// Grava no Supabase (upsert) e no armazenamento local como copia.
  Future<void> salvar(String json) async {
    final uid = _uid;
    await _salvarSoLocal(uid, json);
    if (uid == null || uid.isEmpty) return;
    try {
      final map = jsonDecode(json);
      if (map is! Map) return;
      await Supabase.instance.client.from(_tabela).upsert(
        {
          'usuario_id': uid,
          'diagrama_json': map,
          'atualizado_em': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'usuario_id',
      );
    } catch (e) {
      debugPrint('FluxoDiagramaStorage salvar Supabase: $e');
    }
  }

  int get versaoExport => _kVersao;
}
