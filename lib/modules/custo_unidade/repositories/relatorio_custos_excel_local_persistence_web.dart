import 'package:idb_shim/idb.dart';
import 'package:idb_shim/idb_shim.dart' show idbFactoryWeb;
import 'package:shared_preferences/shared_preferences.dart';

/// Mesmo valor que [relatorio_custos_excel_local_persistence_io] (migração localStorage → IndexedDB).
const _legacyPrefsKey = 'relatorio_custos_excel_snapshot_local_v1';

const _dbName = 'pedido_certo_relatorio_custos_excel';
const _storeName = 'snapshot';
const _idbKey = 'relatorio_custos_excel_snapshot_local_v1';

Future<Database> _openDb() async {
  final factory = idbFactoryWeb;
  return factory.open(
    _dbName,
    version: 1,
    onUpgradeNeeded: (e) {
      if (e.oldVersion < 1) {
        e.database.createObjectStore(_storeName);
      }
    },
  );
}

Future<String?> loadRawJson() async {
  final db = await _openDb();
  final tx = db.transaction(_storeName, idbModeReadOnly);
  final store = tx.objectStore(_storeName);
  final v = await store.getObject(_idbKey);
  await tx.completed;
  db.close();
  if (v != null && v is String && v.isNotEmpty) {
    return v;
  }
  final p = await SharedPreferences.getInstance();
  final legacy = p.getString(_legacyPrefsKey);
  if (legacy != null && legacy.isNotEmpty) {
    await p.remove(_legacyPrefsKey);
    await saveRawJson(legacy);
    return legacy;
  }
  return null;
}

Future<void> saveRawJson(String json) async {
  final db = await _openDb();
  final tx = db.transaction(_storeName, idbModeReadWrite);
  final store = tx.objectStore(_storeName);
  await store.put(json, _idbKey);
  await tx.completed;
  db.close();
  final p = await SharedPreferences.getInstance();
  await p.remove(_legacyPrefsKey);
}

Future<void> clearRaw() async {
  final db = await _openDb();
  final tx = db.transaction(_storeName, idbModeReadWrite);
  final store = tx.objectStore(_storeName);
  await store.delete(_idbKey);
  await tx.completed;
  db.close();
  final p = await SharedPreferences.getInstance();
  await p.remove(_legacyPrefsKey);
}
