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

  /// Persistência (RLS: só [perfil_sistema] = administrador).
  Future<SistemaMensagemGlobalModel> salvar({
    required String? titulo,
    required String corpo,
    required bool ativo,
  }) async {
    final payload = <String, dynamic>{
      'titulo': titulo != null && titulo.trim().isEmpty ? null : titulo?.trim(),
      'corpo': corpo,
      'ativo': ativo,
    };
    final res = await _client
        .from(_table)
        .update(payload)
        .eq('id', 1)
        .select()
        .single();
    return SistemaMensagemGlobalModel.fromJson(Map<String, dynamic>.from(res));
  }
}
