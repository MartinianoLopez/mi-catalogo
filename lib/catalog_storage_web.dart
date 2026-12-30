import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

typedef LocalCatalogLoad = ({
  String filesDir,
  String cacheDir,
  String? jsonText,
});

const _dbName = 'mi_catalogo_db';
const _storeName = 'kv';
const _catalogKey = 'catalogo';

web.IDBDatabase? _openDb;
Future<web.IDBDatabase>? _openingDb;

Future<web.IDBDatabase> _database() {
  final cached = _openDb;
  if (cached != null) return Future.value(cached);
  final opening = _openingDb;
  if (opening != null) return opening;

  final completer = Completer<web.IDBDatabase>();
  final request = web.window.indexedDB.open(_dbName, 1);
  request.onupgradeneeded = ((web.Event _) {
    final db = request.result as web.IDBDatabase;
    final names = db.objectStoreNames;
    var exists = false;
    for (var i = 0; i < names.length; i++) {
      if (names.item(i) == _storeName) exists = true;
    }
    if (!exists) {
      db.createObjectStore(_storeName);
    }
  }).toJS;
  request.onsuccess = ((web.Event _) {
    final db = request.result as web.IDBDatabase;
    db.onversionchange = ((web.Event _) => db.close()).toJS;
    _openDb = db;
    if (!completer.isCompleted) completer.complete(db);
  }).toJS;
  request.onerror = ((web.Event _) {
    if (!completer.isCompleted) {
      completer.completeError(
        request.error ?? StateError('No se pudo abrir IndexedDB'),
      );
    }
  }).toJS;

  _openingDb = completer.future;
  _openingDb!.then<void>(
    (_) => _openingDb = null,
    onError: (Object _) => _openingDb = null,
  );
  return completer.future;
}

Future<JSAny?> _requestResult(web.IDBRequest request) {
  final completer = Completer<JSAny?>();
  request.onsuccess = ((web.Event _) {
    if (!completer.isCompleted) completer.complete(request.result);
  }).toJS;
  request.onerror = ((web.Event _) {
    if (!completer.isCompleted) {
      completer.completeError(
        request.error ?? StateError('Error en IndexedDB'),
      );
    }
  }).toJS;
  return completer.future;
}

Future<void> _waitTransaction(web.IDBTransaction transaction) {
  final completer = Completer<void>();
  transaction.oncomplete = ((web.Event _) {
    if (!completer.isCompleted) completer.complete();
  }).toJS;
  transaction.onerror = ((web.Event _) {
    if (!completer.isCompleted) {
      completer.completeError(
        transaction.error ?? StateError('Falló la transacción IndexedDB'),
      );
    }
  }).toJS;
  transaction.onabort = ((web.Event _) {
    if (!completer.isCompleted) {
      completer.completeError(StateError('Transacción cancelada'));
    }
  }).toJS;
  return completer.future;
}

/// Pide al navegador que no borre los datos locales por falta de espacio.
Future<void> requestPersistentWebStorage() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {
    // Algunos navegadores no implementan persist(): IndexedDB igual persiste.
  }
}

Future<LocalCatalogLoad> readLocalCatalog() async {
  await requestPersistentWebStorage();
  final db = await _database();
  final tx = db.transaction(_storeName.toJS, 'readonly');
  final store = tx.objectStore(_storeName);
  final result = await _requestResult(store.get(_catalogKey.toJS));
  return (filesDir: '', cacheDir: '', jsonText: result?.dartify() as String?);
}

Future<void> persistCatalogJson(String filesDir, String json) async {
  final db = await _database();
  final tx = db.transaction(_storeName.toJS, 'readwrite');
  final store = tx.objectStore(_storeName);
  final requestFuture = _requestResult(store.put(json.toJS, _catalogKey.toJS));
  await Future.wait([requestFuture, _waitTransaction(tx)]);
}

Future<void> deleteCatalogImage(String imagePath) async {
  // En web las fotos se guardan como data URL dentro del propio JSON local.
}

Future<List<String>> writeExportedPngs(
  List<List<int>> bytesByPage,
  String cacheDir,
) async {
  return const [];
}
