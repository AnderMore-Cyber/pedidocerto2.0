import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/renem_model.dart';

class RenemRepository {
  final _supabase = Supabase.instance.client;

  Future<List<RenemModel>> getEquipamentos({
    String? termoBusca,
    String? classificacaoFiltro,
    int limite = 50,
    int offset = 0,
  }) async {
    var query = _supabase.from('renem_equipamentos').select();

    if (classificacaoFiltro != null &&
        classificacaoFiltro.isNotEmpty &&
        classificacaoFiltro != 'Todas') {
      query = query.eq('classificacao', classificacaoFiltro);
    }

    if (termoBusca != null && termoBusca.trim().isNotEmpty) {
      final termos = termoBusca.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet().toList();
      if (termos.isNotEmpty) {
        // Qualquer termo pode coincidir em qualquer coluna (OR entre termos), não exige todos (AND).
        final condicoes = <String>[];
        for (final t in termos) {
          final termo = t.toString().replaceAll("'", "''");
          condicoes.add('cod_item.ilike.%$termo%');
          condicoes.add('item.ilike.%$termo%');
          condicoes.add('definicao.ilike.%$termo%');
          condicoes.add('especificacao_sugerida.ilike.%$termo%');
        }
        query = query.or(condicoes.join(','));
      }
    }

    final response = await query
        .order('item', ascending: true)
        .range(offset, offset + limite - 1);

    return (response as List).map((json) => RenemModel.fromJson(json)).toList();
  }

  Future<RenemModel?> getByCodItem(String codItem) async {
    final res = await _supabase
        .from('renem_equipamentos')
        .select()
        .eq('cod_item', codItem)
        .maybeSingle();
    return res == null ? null : RenemModel.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Total de equipamentos (para KPI do dashboard).
  Future<int> getCount() async {
    final res = await _supabase.from('renem_equipamentos').select('cod_item');
    return (res as List).length;
  }

  Future<List<String>> getClassificacoes() async {
    final response = await _supabase
        .from('renem_equipamentos')
        .select('classificacao')
        .not('classificacao', 'is', null);

    final setClassificacoes = <String>{};
    for (var row in response as List) {
      final c = row['classificacao']?.toString().trim();
      if (c != null && c.isNotEmpty) {
        setClassificacoes.add(c);
      }
    }

    final lista = setClassificacoes.toList()..sort();
    return lista;
  }

  Future<void> updateClassificacao(String codItem, String novaClassificacao) async {
    await _supabase.from('renem_equipamentos').update({
      'classificacao': novaClassificacao,
      'data_atualizacao': DateTime.now().toIso8601String(),
    }).eq('cod_item', codItem);
  }
}
