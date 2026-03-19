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

  /// Top usuários online (distintos) nos últimos [minutos], até [limit] nomes.
  Future<List<String>> getUsuariosOnlineTop({int minutos = 5, int limit = 10}) async {
    final desde = DateTime.now().toUtc().subtract(Duration(minutes: minutos));
    final iso = desde.toIso8601String();
    final res = await _supabase
        .from(_table)
        .select('usuario_id, nome, email')
        .gte('criado_em', iso)
        .order('criado_em', ascending: false)
        .limit(500);
    final list = res as List;
    final ids = <String>{};
    final nomes = <String>[];
    for (final row in list) {
      final map = row as Map;
      final id = map['usuario_id']?.toString();
      if (id == null || id.isEmpty || ids.contains(id)) continue;
      ids.add(id);
      final nome = map['nome']?.toString().trim();
      final email = map['email']?.toString().trim();
      nomes.add((nome != null && nome.isNotEmpty)
          ? nome
          : ((email != null && email.isNotEmpty) ? email : '—'));
      if (nomes.length >= limit) break;
    }
    return nomes;
  }

  /// IDs de usuários online (distintos) nos últimos [minutos].
  Future<Set<String>> getUsuariosOnlineIds({int minutos = 5}) async {
    final desde = DateTime.now().toUtc().subtract(Duration(minutes: minutos));
    final iso = desde.toIso8601String();
    final res = await _supabase
        .from(_table)
        .select('usuario_id')
        .gte('criado_em', iso)
        .limit(5000);
    final list = res as List;
    final ids = <String>{};
    for (final row in list) {
      final id = (row as Map)['usuario_id']?.toString();
      if (id != null && id.isNotEmpty) ids.add(id);
    }
    return ids;
  }

  /// Mapa [usuario_id -> último acesso] para exibir no card de usuário.
  Future<Map<String, DateTime>> getUltimoAcessoPorUsuario({int limit = 5000}) async {
    final res = await _supabase
        .from(_table)
        .select('usuario_id, criado_em')
        .order('criado_em', ascending: false)
        .limit(limit);
    final list = res as List;
    final out = <String, DateTime>{};
    for (final row in list) {
      final map = row as Map;
      final id = map['usuario_id']?.toString();
      final criadoEm = map['criado_em']?.toString();
      if (id == null || id.isEmpty || criadoEm == null || out.containsKey(id)) {
        continue;
      }
      final dt = DateTime.tryParse(criadoEm);
      if (dt != null) out[id] = dt;
    }
    return out;
  }
}
