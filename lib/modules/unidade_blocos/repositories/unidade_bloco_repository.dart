import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/unidade_bloco_model.dart';

class UnidadeBlocoRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'unidade_blocos';

  Future<List<UnidadeBlocoModel>> getByUnidadeId(String unidadeId) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('unidade_id', unidadeId)
        .order('ordem');
    return (res as List)
        .map((row) => UnidadeBlocoModel.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<UnidadeBlocoModel?> getById(String id) async {
    final res = await _supabase.from(_table).select().eq('id', id).maybeSingle();
    return res == null
        ? null
        : UnidadeBlocoModel.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<UnidadeBlocoModel?> getByUnidadeAndBloco(
      String unidadeId, String blocoId) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('unidade_id', unidadeId)
        .eq('bloco_id', blocoId)
        .maybeSingle();
    return res == null
        ? null
        : UnidadeBlocoModel.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<UnidadeBlocoModel> insert(UnidadeBlocoModel m) async {
    final json = m.toJson();
    json.remove('id');
    json.remove('bloco');
    final res = await _supabase.from(_table).insert(json).select().single();
    return UnidadeBlocoModel.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> delete(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }

  Future<void> updateOrdem(String id, int ordem) async {
    await _supabase.from(_table).update({'ordem': ordem}).eq('id', id);
  }
}

