import 'package:supabase_flutter/supabase_flutter.dart';

class EspecialidadeMedica {
  EspecialidadeMedica({
    required this.id,
    required this.nome,
    required this.focoPrincipal,
  });

  final String id;
  final String nome;
  /// adulto | pediatrica | neonatal | todas
  final String focoPrincipal;

  factory EspecialidadeMedica.fromRow(Map<String, dynamic> row) {
    return EspecialidadeMedica(
      id: row['id']?.toString() ?? '',
      nome: row['nome']?.toString() ?? '',
      focoPrincipal: row['foco_principal']?.toString() ?? 'adulto',
    );
  }
}

class EspecialidadeMedicaRepository {
  EspecialidadeMedicaRepository({SupabaseClient? client})
      : _c = client ?? Supabase.instance.client;

  final SupabaseClient _c;
  static const _t = 'especialidades_medicas';

  Future<List<EspecialidadeMedica>> listarOrdenadas() async {
    final res = await _c.from(_t).select().order('nome', ascending: true);
    final list = res as List<dynamic>;
    return list.map((e) => EspecialidadeMedica.fromRow(Map<String, dynamic>.from(e as Map))).toList();
  }
}
