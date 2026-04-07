import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/audit_log_model.dart';

class AuditLogRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'audit_logs';

  Future<void> insert(AuditLogModel log) async {
    final json = {
      if (log.userId != null) 'user_id': log.userId,
      'action': log.action,
      'entity_name': log.entityName,
      if (log.entityId != null) 'entity_id': log.entityId,
      if (log.oldValue != null) 'old_value': log.oldValue,
      if (log.newValue != null) 'new_value': log.newValue,
      if (log.ipAddress != null) 'ip_address': log.ipAddress,
    };
    await _supabase.from(_table).insert(json);
  }

  /// Histórico de auditoria de um registro (ex.: um usuário), do mais antigo ao mais recente.
  Future<List<AuditLogModel>> getLogsForEntity({
    required String entityName,
    required String entityId,
    int limit = 500,
  }) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('entity_name', entityName)
        .eq('entity_id', entityId)
        .order('created_at', ascending: true)
        .limit(limit);
    return (res as List)
        .map((e) => AuditLogModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<AuditLogModel>> getLogs({
    String? entityName,
    String? action,
    int limit = 100,
    int offset = 0,
  }) async {
    var query = _supabase.from(_table).select();
    if (entityName != null && entityName.isNotEmpty) {
      query = query.eq('entity_name', entityName);
    }
    if (action != null && action.isNotEmpty) {
      query = query.eq('action', action);
    }
    final res = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    return (res as List)
        .map((e) => AuditLogModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<AuditLogModel?> getById(String id) async {
    final res = await _supabase.from(_table).select().eq('id', id).maybeSingle();
    return res == null ? null : AuditLogModel.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Restaura o estado anterior. Só deve ser chamado por administradores.
  /// UPDATE: aplica old_value no registro atual.
  /// DELETE: reinsere o registro a partir de old_value.
  /// CREATE: remove o registro criado (entity_id).
  Future<void> restore(AuditLogModel log) async {
    final table = log.entityName;
    final entityId = log.entityId;
    if (table.isEmpty) throw Exception('Entidade inválida');

    switch (log.action) {
      case 'UPDATE':
        if (entityId == null || log.oldValue == null) throw Exception('Dados insuficientes para restauração');
        final payload = Map<String, dynamic>.from(log.oldValue!);
        payload.remove('id');
        await _supabase.from(table).update(payload).eq('id', entityId);
        break;
      case 'DELETE':
        if (log.oldValue == null) throw Exception('Dados insuficientes para restauração');
        final oldVal = log.oldValue!;
        final related = oldVal['_related'] as Map<String, dynamic>?;
        final payload = Map<String, dynamic>.from(oldVal)..remove('_related');
        await _supabase.from(table).insert(payload);
        if (table == 'atas' && related != null) {
          final credores = related['ata_credores'] as List<dynamic>?;
          final itens = related['ata_credor_itens'] as List<dynamic>?;
          if (credores != null && credores.isNotEmpty) {
            for (final c in credores) {
              await _supabase.from('ata_credores').insert(Map<String, dynamic>.from(c as Map));
            }
          }
          if (itens != null && itens.isNotEmpty) {
            for (final i in itens) {
              await _supabase.from('ata_credor_itens').insert(Map<String, dynamic>.from(i as Map));
            }
          }
        }
        break;
      case 'CREATE':
        if (entityId == null) throw Exception('ID do registro não informado');
        if (table == 'atas') {
          final credores = await _supabase.from('ata_credores').select('id').eq('ata_id', entityId) as List;
          for (final c in credores) {
            final credorId = (c as Map)['id'] as String?;
            if (credorId != null) {
              await _supabase.from('ata_credor_itens').delete().eq('ata_credor_id', credorId);
            }
          }
          await _supabase.from('ata_credores').delete().eq('ata_id', entityId);
        }
        await _supabase.from(table).delete().eq('id', entityId);
        break;
      default:
        throw Exception('Ação não suportada para restauração');
    }
  }
}
