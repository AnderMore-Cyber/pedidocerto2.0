import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/unidade_patrimonio_equipamento_model.dart';

class UnidadePatrimonioEquipamentoRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'unidade_patrimonio_equipamentos';

  Future<List<UnidadePatrimonioEquipamentoModel>> getByUnidadeId(
      String unidadeId) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('unidade_id', unidadeId)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => UnidadePatrimonioEquipamentoModel.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Lista consolidada (todos os registros de patrimônio importados/manuais).
  /// Total de registros (para KPI do dashboard).
  Future<int> getCount() async {
    final res = await _supabase.from(_table).select('id');
    return (res as List).length;
  }

  Future<List<UnidadePatrimonioEquipamentoModel>> getConsolidado(
      {int limite = 2000}) async {
    final res = await _supabase
        .from(_table)
        .select()
        .order('created_at', ascending: false)
        .limit(limite);
    return (res as List)
        .map((e) => UnidadePatrimonioEquipamentoModel.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Insere em lotes para não estourar limite de payload / tempo do PostgREST.
  Future<void> insertBatch(List<UnidadePatrimonioEquipamentoModel> lista) async {
    if (lista.isEmpty) return;
    const chunk = 500;
    for (var offset = 0; offset < lista.length; offset += chunk) {
      final end = offset + chunk > lista.length ? lista.length : offset + chunk;
      final sub = lista.sublist(offset, end);
      final rows = sub.map((m) {
        final j = m.toJson();
        j.remove('id');
        return j;
      }).toList();
      await _supabase.from(_table).insert(rows);
    }
  }

  Future<UnidadePatrimonioEquipamentoModel> insert(
      UnidadePatrimonioEquipamentoModel m) async {
    final json = m.toJson();
    json.remove('id');
    final res = await _supabase.from(_table).insert(json).select().single();
    return UnidadePatrimonioEquipamentoModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<UnidadePatrimonioEquipamentoModel> update(
      UnidadePatrimonioEquipamentoModel m) async {
    if (m.id == null) throw Exception('ID obrigatório para atualizar');
    final res = await _supabase
        .from(_table)
        .update(m.toJson())
        .eq('id', m.id!)
        .select()
        .single();
    return UnidadePatrimonioEquipamentoModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<void> delete(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }
}
