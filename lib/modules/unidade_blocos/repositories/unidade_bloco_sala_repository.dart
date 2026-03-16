import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/unidade_bloco_sala_model.dart';

class UnidadeBlocoSalaRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'unidade_bloco_salas';

  Future<List<UnidadeBlocoSalaModel>> getByUnidadeBlocoId(
      String unidadeBlocoId) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('unidade_bloco_id', unidadeBlocoId)
        .order('ordem')
        .order('nome_instancia');
    return (res as List)
        .map((row) =>
            UnidadeBlocoSalaModel.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<UnidadeBlocoSalaModel?> getById(String id) async {
    final res = await _supabase.from(_table).select().eq('id', id).maybeSingle();
    return res == null
        ? null
        : UnidadeBlocoSalaModel.fromJson(
            Map<String, dynamic>.from(res as Map));
  }

  /// Retorna o próximo sufixo numérico para nome_instancia (ex.: "Isolamento UTI" -> 1, 2, 3...).
  Future<int> getProximaOrdemInstancia(
      String unidadeBlocoId, String nomeSalaBase) async {
    final list = await getByUnidadeBlocoId(unidadeBlocoId);
    final base = nomeSalaBase.trim().toLowerCase();
    int maxNum = 0;
    for (final s in list) {
      final nome = s.nomeInstancia.trim().toLowerCase();
      if (nome.startsWith(base) || base.startsWith(nome)) {
        final rest = nome.length > base.length
            ? nome.substring(base.length).trim()
            : '';
        final numStr = rest.replaceAll(RegExp(r'[^0-9]'), '');
        if (numStr.isNotEmpty) {
          final n = int.tryParse(numStr);
          if (n != null && n > maxNum) maxNum = n;
        }
      }
    }
    return maxNum + 1;
  }

  Future<UnidadeBlocoSalaModel> insert(UnidadeBlocoSalaModel m) async {
    final json = m.toJson();
    json.remove('id');
    json.remove('sala');
    final res = await _supabase.from(_table).insert(json).select().single();
    return UnidadeBlocoSalaModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<void> delete(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }

  Future<void> updateOrdem(String id, int ordem) async {
    await _supabase.from(_table).update({'ordem': ordem}).eq('id', id);
  }
}
