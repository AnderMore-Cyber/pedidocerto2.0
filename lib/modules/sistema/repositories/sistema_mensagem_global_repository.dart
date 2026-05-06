import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sistema_mensagem_global_model.dart';

class SistemaMensagemGlobalRepository {
  final _client = Supabase.instance.client;
  static const _table = 'sistema_mensagem_global';

  /// Leitura pública (anon ou sessão). Retorna null se não houver linha.
  Future<SistemaMensagemGlobalModel?> buscarAtual() async {
    final res = await _client.from(_table).select().eq('id', 1).maybeSingle();
    if (res == null) return null;
    return SistemaMensagemGlobalModel.fromJson(Map<String, dynamic>.from(res));
  }

  /// Persistência (RLS: administrador). Usa upsert para criar a linha id=1 se ainda não existir.
  Future<SistemaMensagemGlobalModel> salvar({
    required String? titulo,
    required String corpo,
    required bool ativo,
  }) async {
    final payload = <String, dynamic>{
      'id': 1,
      'titulo': titulo != null && titulo.trim().isEmpty ? null : titulo?.trim(),
      'corpo': corpo,
      'ativo': ativo,
    };
    final res = await _client
        .from(_table)
        .upsert(payload, onConflict: 'id')
        .select()
        .maybeSingle();
    if (res == null) {
      throw Exception(
        'Não foi possível salvar (0 linhas retornadas). Verifique no Supabase: '
        'migration sistema_mensagem_global, linha id=1, e se seu usuário é administrador '
        '(perfil vinculado ao mesmo e-mail ou id do Auth).',
      );
    }
    return SistemaMensagemGlobalModel.fromJson(Map<String, dynamic>.from(res));
  }
}
