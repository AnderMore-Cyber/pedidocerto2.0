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

  /// Itens vinculados a um galpão CELAD (`galpao_id` preenchido).
  Future<int> countComGalpao() async {
    final res =
        await _supabase.from(_table).select('id').not('galpao_id', 'is', null);
    return (res as List).length;
  }

  /// Patrimônio com **destino (CNES)** definido e diferente do CNES da unidade atual
  /// (cruzando [localizacao_sigla] com [siglaLowerParaCnes] do cadastro de unidades).
  /// SIGLA sem CNES no cadastro: conta como em transferência se houver destino.
  Future<int> countPatrimonioEmTransferenciaUnidade(
    Map<String, String> siglaLowerParaCnes,
  ) async {
    final res = await _supabase
        .from(_table)
        .select('localizacao_sigla, destino_cnes');
    var c = 0;
    for (final row in res as List) {
      final m = Map<String, dynamic>.from(row as Map);
      final dest = m['destino_cnes']?.toString().trim();
      if (dest == null || dest.isEmpty) continue;
      final sigla = m['localizacao_sigla']?.toString().trim().toLowerCase();
      final destN = _normCnesPatrimonio(dest);
      if (sigla == null || sigla.isEmpty) {
        c++;
        continue;
      }
      final cnesOrig = siglaLowerParaCnes[sigla];
      if (cnesOrig == null || cnesOrig.trim().isEmpty) {
        c++;
      } else if (_normCnesPatrimonio(cnesOrig) != destN) {
        c++;
      }
    }
    return c;
  }

  String _normCnesPatrimonio(String s) =>
      s.trim().replaceAll(RegExp(r'\s+'), '');

  Future<List<UnidadePatrimonioEquipamentoModel>> getConsolidado(
      {int limite = 5000}) async {
    try {
      final res = await _supabase
          .from(_table)
          .select('*, galpoes(numero, tipo_armazenamento)')
          .order('created_at', ascending: false)
          .limit(limite);
      return (res as List)
          .map((e) => UnidadePatrimonioEquipamentoModel.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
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
    final json = Map<String, dynamic>.from(m.toJson());
    json.remove('id');
    final res = await _supabase
        .from(_table)
        .update(json)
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
