import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/unidade_bloco_sala_equipamento_model.dart';

class UnidadeBlocoSalaEquipamentoRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'unidade_bloco_sala_equipamento';

  Future<List<UnidadeBlocoSalaEquipamentoModel>> getByUnidadeBlocoSalaId(
      String unidadeBlocoSalaId) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('unidade_bloco_sala_id', unidadeBlocoSalaId)
        .order('created_at', ascending: true);
    return (res as List)
        .map((row) => UnidadeBlocoSalaEquipamentoModel.fromJson(
            Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<UnidadeBlocoSalaEquipamentoModel> insert(
      UnidadeBlocoSalaEquipamentoModel m) async {
    final json = m.toJson()..remove('id');
    final res = await _supabase.from(_table).insert(json).select().single();
    return UnidadeBlocoSalaEquipamentoModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<void> delete(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }
}
