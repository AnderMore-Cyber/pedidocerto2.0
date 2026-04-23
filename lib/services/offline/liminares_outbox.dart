import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pedido_certo_offline_idb.dart';

abstract final class LiminaresOutboxOp {
  static const alertaLido = 'alerta_lido';
  static const alertasTodosLidos = 'alertas_todos_lidos';
  static const liminarExcluir = 'liminar_excluir';
}

Future<void> liminaresOutboxEnqueue(String type, Map<String, dynamic> payload) async {
  if (!kIsWeb) return;
  await offlineOutboxEnqueue({
    'type': type,
    'payload': payload,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'attempts': 0,
  });
}

/// Reenvia operações pendentes ao Supabase (ordem FIFO). Para na primeira falha.
Future<void> liminaresOutboxFlush(SupabaseClient client) async {
  if (!kIsWeb) return;
  const tLim = 'liminares';
  const tAlert = 'liminar_alertas';

  for (;;) {
    final keys = await offlineOutboxKeysInOrder();
    if (keys.isEmpty) break;
    final key = keys.first;
    final row = await offlineOutboxGetByKey(key);
    if (row == null) {
      await offlineOutboxDelete(key);
      continue;
    }
    final type = row['type']?.toString() ?? '';
    final payloadRaw = row['payload'];
    if (payloadRaw is! Map) {
      await offlineOutboxDelete(key);
      continue;
    }
    final payload = Map<String, dynamic>.from(payloadRaw);
    try {
      switch (type) {
        case LiminaresOutboxOp.alertaLido:
          final id = payload['id']?.toString() ?? '';
          if (id.isEmpty) throw ArgumentError('id do alerta');
          await client.from(tAlert).update({'lido': true}).eq('id', id);
          break;
        case LiminaresOutboxOp.alertasTodosLidos:
          await client.from(tAlert).update({'lido': true}).eq('lido', false);
          break;
        case LiminaresOutboxOp.liminarExcluir:
          final id = payload['id']?.toString() ?? '';
          if (id.isEmpty) throw ArgumentError('id da liminar');
          await client.from(tLim).delete().eq('id', id);
          break;
        default:
          await offlineOutboxDelete(key);
          continue;
      }
      await offlineOutboxDelete(key);
    } catch (_) {
      break;
    }
  }
}
