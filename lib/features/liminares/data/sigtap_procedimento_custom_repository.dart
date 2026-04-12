import 'package:supabase_flutter/supabase_flutter.dart';

class SigtapProcedimentoCustomRepository {
  SigtapProcedimentoCustomRepository({SupabaseClient? client})
      : _c = client ?? Supabase.instance.client;

  final SupabaseClient _c;
  static const _t = 'sigtap_procedimentos_custom';

  Future<({String id, String nome})> criar({
    required String nome,
    String? descricao,
    String? createdBy,
  }) async {
    final row = <String, dynamic>{
      'nome': nome.trim(),
      if (descricao != null && descricao.trim().isNotEmpty) 'descricao': descricao.trim(),
      if (createdBy != null && createdBy.isNotEmpty) 'created_by': createdBy,
    };
    final ins = await _c.from(_t).insert(row).select('id, nome').single();
    final m = Map<String, dynamic>.from(ins as Map);
    final id = m['id']?.toString() ?? '';
    final n = m['nome']?.toString() ?? nome.trim();
    return (id: id, nome: n);
  }
}
