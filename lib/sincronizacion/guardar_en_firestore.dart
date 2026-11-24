// Qué hace: Lee y escribe en Firestore: tareas, perfil y registros diarios de cada
//   usuario.
// Usado por: sincronizacion/iniciar_firebase.dart
// Depende de: sincronizacion/contrato_de_la_nube.dart, paquete cloud_firestore
import 'package:cloud_firestore/cloud_firestore.dart';

import 'contrato_de_la_nube.dart';

/// [RemoteStore] sobre Cloud Firestore.
///
/// Las subidas usan transacciones: se lee el documento y solo se escribe si
/// su `updatedAtMs` no es más reciente, así nunca se sobrescribe en silencio
/// una versión más nueva con una antigua. Cada escritura añade `syncedAt`
/// (hora del servidor), que sirve de cursor para descargas incrementales.
class FirestoreRemoteStore implements RemoteStore {
  FirestoreRemoteStore(this._db);

  final FirebaseFirestore _db;

  static const schemaVersion = 1;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _tasks(String uid) =>
      _user(uid).collection('tasks');

  Future<bool> _writeIfNewer(
    DocumentReference<Map<String, dynamic>> ref,
    int updatedAtMs,
    Map<String, Object?> data, {
    String field = 'updatedAtMs',
  }) => _db.runTransaction((tx) async {
    final snapshot = await tx.get(ref);
    final current = (snapshot.data()?[field] as num?)?.toInt() ?? -1;
    if (current > updatedAtMs) return false;
    tx.set(ref, {...data, 'syncedAt': FieldValue.serverTimestamp()});
    return true;
  });

  @override
  Future<bool> upsertTaskIfNewer(String uid, Map<String, Object?> task, int updatedAtMs) {
    final id = task['id'] as String;
    return _writeIfNewer(_tasks(uid).doc(id), updatedAtMs, {
      ...task,
      'updatedAtMs': updatedAtMs,
      'deletedAtMs': null,
    });
  }

  @override
  Future<bool> deleteTaskIfNewer(String uid, String taskId, int deletedAtMs) =>
      _writeIfNewer(_tasks(uid).doc(taskId), deletedAtMs, {
        'id': taskId,
        'updatedAtMs': deletedAtMs,
        'deletedAtMs': deletedAtMs,
      });

  @override
  Future<List<RemoteTaskChange>> fetchTaskChanges(String uid, int sinceMs) async {
    Query<Map<String, dynamic>> query = _tasks(uid);
    if (sinceMs > 0) {
      query = query.where(
        'syncedAt',
        isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(sinceMs),
      );
    }
    final snapshot = await query.get(const GetOptions(source: Source.server));
    return [
      for (final doc in snapshot.docs)
        if (doc.data()['updatedAtMs'] is num)
          RemoteTaskChange(
            id: doc.id,
            updatedAtMs: (doc.data()['updatedAtMs'] as num).toInt(),
            cursorMs: (doc.data()['syncedAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0,
            deletedAtMs: (doc.data()['deletedAtMs'] as num?)?.toInt(),
            data: Map.of(doc.data())
              ..remove('syncedAt')
              ..remove('updatedAtMs')
              ..remove('deletedAtMs'),
          ),
    ];
  }

  @override
  Future<bool> upsertProfileIfNewer(String uid, Map<String, Object?> profile, int updatedAtMs) =>
      _writeIfNewer(_user(uid), updatedAtMs, {
        'profile': profile,
        'profileUpdatedAtMs': updatedAtMs,
        'schemaVersion': schemaVersion,
      }, field: 'profileUpdatedAtMs');

  CollectionReference<Map<String, dynamic>> _logs(String uid) =>
      _user(uid).collection('dailyLogs');

  @override
  Future<bool> upsertDailyLogIfNewer(String uid, Map<String, Object?> log, int updatedAtMs) =>
      _writeIfNewer(_logs(uid).doc(log['dateKey'] as String), updatedAtMs, {
        // Las reglas no aceptan otros campos: un documento rechazado dejaba
        // toda la cola sin subir. Los descansos quedan en el dispositivo.
        for (final field in const ['dateKey', 'energy', 'mood', 'skipped', 'updatedAt']) field: log[field],
        'updatedAtMs': updatedAtMs,
      });

  @override
  Future<List<RemoteDailyLog>> fetchDailyLogs(String uid, int sinceMs) async {
    Query<Map<String, dynamic>> query = _logs(uid);
    if (sinceMs > 0) {
      query = query.where(
        'syncedAt',
        isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(sinceMs),
      );
    }
    final snapshot = await query.get(const GetOptions(source: Source.server));
    return [
      for (final doc in snapshot.docs)
        RemoteDailyLog(
          data: Map.of(doc.data())
            ..remove('syncedAt')
            ..remove('updatedAtMs'),
          cursorMs: (doc.data()['syncedAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0,
        ),
    ];
  }

  @override
  Future<Set<String>> existingTaskIds(String uid) async {
    final snapshot = await _tasks(uid).get();
    return snapshot.docs.map((doc) => doc.id).toSet();
  }

  @override
  Future<void> deleteAllUserData(String uid) async {
    // En lotes de 400 (el límite de Firestore es 500 por lote).
    for (final collection in [_tasks(uid), _logs(uid)]) {
      while (true) {
        final page = await collection.limit(400).get();
        if (page.docs.isEmpty) break;
        final batch = _db.batch();
        for (final doc in page.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }
    await _user(uid).delete();
  }

  @override
  Future<RemoteProfile?> fetchProfile(String uid) async {
    final data = (await _user(uid).get(const GetOptions(source: Source.server))).data();
    final profile = data?['profile'];
    final updatedAt = data?['profileUpdatedAtMs'];
    if (profile is! Map || updatedAt is! num) return null;
    return RemoteProfile(
      data: profile.cast<String, dynamic>(),
      updatedAtMs: updatedAt.toInt(),
    );
  }
}
