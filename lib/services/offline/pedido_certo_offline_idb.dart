import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:idb_shim/idb.dart';
import 'package:idb_shim/idb_shim.dart' show idbFactoryWeb;

const _dbName = 'pedido_certo_offline_v1';
const _storeKv = 'kv';
const _storeOutbox = 'outbox';

const kvKeyLiminaresSnapshot = 'liminares_snapshot_v1';

Future<Database>? _dbOpen;

Future<Database?> _openDb() async {
  if (!kIsWeb) return null;
  _dbOpen ??= idbFactoryWeb.open(
    _dbName,
    version: 1,
    onUpgradeNeeded: (VersionChangeEvent e) {
      final db = e.database;
      if (e.oldVersion < 1) {
        db.createObjectStore(_storeKv);
        db.createObjectStore(_storeOutbox, autoIncrement: true);
      }
    },
  );
  return _dbOpen!;
}

Future<void> offlineKvPut(String key, String value) async {
  final db = await _openDb();
  if (db == null) return;
  final tx = db.transaction(_storeKv, idbModeReadWrite);
  await tx.objectStore(_storeKv).put(value, key);
  await tx.completed;
}

Future<String?> offlineKvGet(String key) async {
  final db = await _openDb();
  if (db == null) return null;
  final tx = db.transaction(_storeKv, idbModeReadOnly);
  final v = await tx.objectStore(_storeKv).getObject(key);
  await tx.completed;
  if (v is String && v.isNotEmpty) return v;
  return null;
}

/// Retorna chaves numéricas do IndexedDB na ordem de inserção (aprox. ordem FIFO).
Future<List<int>> offlineOutboxKeysInOrder() async {
  final db = await _openDb();
  if (db == null) return [];
  final tx = db.transaction(_storeOutbox, idbModeReadOnly);
  final store = tx.objectStore(_storeOutbox);
  final keys = await store.getAllKeys();
  await tx.completed;
  final out = <int>[];
  for (final k in keys) {
    if (k is int) out.add(k);
  }
  out.sort();
  return out;
}

Future<Map<String, dynamic>?> offlineOutboxGetByKey(int key) async {
  final db = await _openDb();
  if (db == null) return null;
  final tx = db.transaction(_storeOutbox, idbModeReadOnly);
  final raw = await tx.objectStore(_storeOutbox).getObject(key);
  await tx.completed;
  if (raw is! Map) return null;
  return Map<String, dynamic>.from(raw);
}

Future<int?> offlineOutboxEnqueue(Map<String, dynamic> row) async {
  final db = await _openDb();
  if (db == null) return null;
  final tx = db.transaction(_storeOutbox, idbModeReadWrite);
  final k = await tx.objectStore(_storeOutbox).add(row);
  await tx.completed;
  if (k is int) return k;
  return int.tryParse(k.toString());
}

Future<void> offlineOutboxDelete(int key) async {
  final db = await _openDb();
  if (db == null) return;
  final tx = db.transaction(_storeOutbox, idbModeReadWrite);
  await tx.objectStore(_storeOutbox).delete(key);
  await tx.completed;
}
