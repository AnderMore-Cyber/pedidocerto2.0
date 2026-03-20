import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/galpao_model.dart';

class GalpaoRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'galpoes';

  /// Todos os galpões (importação de patrimônio / visão geral).
  Future<List<GalpaoModel>> getAll() async {
    final res = await _supabase
        .from(_table)
        .select()
        .order('numero', ascending: true);
    return (res as List)
        .map((e) => GalpaoModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<GalpaoModel>> getBySecretariaId(String secretariaId) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('secretaria_id', secretariaId)
        .order('numero', ascending: true);
    return (res as List)
        .map((e) => GalpaoModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<GalpaoModel> insert(GalpaoModel m) async {
    final json = m.toJson()..remove('id');
    final res = await _supabase.from(_table).insert(json).select().single();
    return GalpaoModel.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<GalpaoModel> update(GalpaoModel m) async {
    if (m.id == null) throw Exception('ID obrigatório para atualizar galpão');
    final json = m.toJson();
    json.remove('id');
    json['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final res = await _supabase
        .from(_table)
        .update(json)
        .eq('id', m.id!)
        .select()
        .single();
    return GalpaoModel.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> delete(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }
}
