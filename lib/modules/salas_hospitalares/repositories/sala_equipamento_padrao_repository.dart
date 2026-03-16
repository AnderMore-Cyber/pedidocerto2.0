import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sala_equipamento_padrao_model.dart';

class SalaEquipamentoPadraoRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'sala_equipamento_padrao';

  Future<List<SalaEquipamentoPadraoModel>> getByIdSala(String idSala) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('id_sala', idSala)
        .order('cod_item_renem');
    return (res as List)
        .map((e) => SalaEquipamentoPadraoModel.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<SalaEquipamentoPadraoModel?> getById(String id) async {
    final res = await _supabase.from(_table).select().eq('id', id).maybeSingle();
    return res == null
        ? null
        : SalaEquipamentoPadraoModel.fromJson(
            Map<String, dynamic>.from(res as Map));
  }

  Future<SalaEquipamentoPadraoModel> insert(SalaEquipamentoPadraoModel m) async {
    final json = m.toJson();
    json.remove('id');
    final res = await _supabase.from(_table).insert(json).select().single();
    return SalaEquipamentoPadraoModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<SalaEquipamentoPadraoModel> update(SalaEquipamentoPadraoModel m) async {
    if (m.id == null) throw Exception('ID obrigatório');
    final res = await _supabase
        .from(_table)
        .update(m.toJson())
        .eq('id', m.id!)
        .select()
        .single();
    return SalaEquipamentoPadraoModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<void> delete(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }

  Future<void> deleteByIdSalaAndCodItem(String idSala, String codItemRenem) async {
    await _supabase
        .from(_table)
        .delete()
        .eq('id_sala', idSala)
        .eq('cod_item_renem', codItemRenem);
  }
}
