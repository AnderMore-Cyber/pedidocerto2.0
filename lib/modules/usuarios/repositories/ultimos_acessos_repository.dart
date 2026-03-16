import 'package:supabase_flutter/supabase_flutter.dart';

/// Registro de acessos ao sistema para o dashboard (Online agora, Últimos acessos).
class UltimosAcessosRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'ultimos_acessos';

  /// Registra um acesso do usuário (chamar ao abrir o dashboard).
  Future<void> registrarAcesso({
    required String usuarioId,
    String? nome,
    String? email,
  }) async {
    await _supabase.from(_table).insert({
      'usuario_id': usuarioId,
      'nome': nome ?? '',
      'email': email ?? '',
    });
  }

  /// Quantidade de usuários distintos que acessaram nos últimos [minutos] (default 5).
  Future<int> getOnlineCount({int minutos = 5}) async {
    final desde = DateTime.now().toUtc().subtract(Duration(minutes: minutos));
    final iso = desde.toIso8601String();
    // Count distinct usuario_id where criado_em >= desde
    final res = await _supabase
        .from(_table)
        .select('usuario_id')
        .gte('criado_em', iso);
    final list = res as List;
    final ids = <String>{};
    for (final row in list) {
      final map = row as Map;
      final id = map['usuario_id']?.toString();
      if (id != null && id.isNotEmpty) ids.add(id);
    }
    return ids.length;
  }

  /// Últimos acessos (nome para exibição), do mais recente ao mais antigo.
  Future<List<String>> getUltimosAcessos({int limit = 10}) async {
    final res = await _supabase
        .from(_table)
        .select('nome, email')
        .order('criado_em', ascending: false)
        .limit(limit);
    final list = res as List;
    return list.map((e) {
      final map = e as Map;
      final nomeRaw = map['nome']?.toString();
      final emailRaw = map['email']?.toString();
      final nome = nomeRaw != null ? nomeRaw.trim() : null;
      final email = emailRaw != null ? emailRaw.trim() : null;
      if (nome != null && nome.isNotEmpty) return nome;
      if (email != null && email.isNotEmpty) return email;
      return '—';
    }).toList();
  }
}
