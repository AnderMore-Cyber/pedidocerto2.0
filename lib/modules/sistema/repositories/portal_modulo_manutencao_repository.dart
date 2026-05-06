import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/portal_modulo_manutencao_model.dart';
import '../modulo_sistema.dart';

class PortalModuloManutencaoRepository {
  final _client = Supabase.instance.client;
  static const _table = 'portal_modulo_manutencao';

  Future<List<PortalModuloManutencaoModel>> listar() async {
    final res = await _client.from(_table).select();
    final list = res as List<dynamic>;
    return list
        .map((e) => PortalModuloManutencaoModel.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Mapa por id de módulo (só entradas existentes no banco).
  Future<Map<String, PortalModuloManutencaoModel>> mapa() async {
    final l = await listar();
    return {for (final m in l) m.moduloId: m};
  }

  Future<PortalModuloManutencaoModel> salvar(PortalModuloManutencaoModel m) async {
    final row = await _client
        .from(_table)
        .upsert(m.toJsonUpsert(), onConflict: 'modulo_id')
        .select()
        .maybeSingle();
    if (row == null) {
      throw Exception(
        'Não foi possível salvar manutenção do módulo. Verifique RLS e perfil administrador global.',
      );
    }
    return PortalModuloManutencaoModel.fromJson(
        Map<String, dynamic>.from(row));
  }

  /// Remove linha = módulo volta ao normal (disponível).
  Future<void> remover(String moduloId) async {
    if (!ModuloSistema.modulosCardInicioPortal.contains(moduloId)) return;
    await _client.from(_table).delete().eq('modulo_id', moduloId);
  }
}
