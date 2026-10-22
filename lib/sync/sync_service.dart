import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/task_repository.dart';
import '../services/user_profile_repository.dart';
import 'remote_store.dart';

enum SyncPhase {
  /// Firebase no está configurado: los datos viven solo en el dispositivo.
  localOnly,

  /// Sin sesión (p. ej. tras cerrar sesión).
  signedOut,
  syncing,
  synced,

  /// Hay cambios pendientes y el último intento falló por conexión.
  offline,
  error,
}

@immutable
class SyncState {
  const SyncState({
    required this.phase,
    this.pending = 0,
    this.lastSyncedAt,
    this.message,
    this.uid,
    this.isAnonymous = true,
    this.email,
  });

  final SyncPhase phase;
  final int pending;
  final DateTime? lastSyncedAt;
  final String? message;
  final String? uid;
  final bool isAnonymous;
  final String? email;

  SyncState copyWith({
    SyncPhase? phase,
    int? pending,
    DateTime? lastSyncedAt,
    String? message,
    bool clearMessage = false,
    String? uid,
    bool? isAnonymous,
    String? email,
  }) => SyncState(
    phase: phase ?? this.phase,
    pending: pending ?? this.pending,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    message: clearMessage ? null : message ?? this.message,
    uid: uid ?? this.uid,
    isAnonymous: isAnonymous ?? this.isAnonymous,
    email: email ?? this.email,
  );
}

/// Operación pendiente de subir. Hay como máximo una por entidad: una
/// operación nueva sobre la misma tarea reemplaza a la anterior, lo que
/// evita duplicados y subidas innecesarias.
class _Op {
  const _Op({required this.key, required this.kind, required this.atMs, this.data});

  final String key; // 'task:<id>' o 'profile'
  final String kind; // 'upsert' | 'delete' | 'profile'
  final int atMs;
  final Map<String, Object?>? data;

  Map<String, Object?> toJson() => {'key': key, 'kind': kind, 'atMs': atMs, 'data': data};

  factory _Op.fromJson(Map<String, dynamic> json) => _Op(
    key: json['key'] as String,
    kind: json['kind'] as String,
    atMs: (json['atMs'] as num).toInt(),
    data: (json['data'] as Map?)?.cast<String, Object?>(),
  );
}

/// Sincronización local-first con Firestore.
///
/// - Toda escritura va primero a almacenamiento local y se encola aquí; la
///   cola se persiste, así que sobrevive a reinicios y a la falta de red.
/// - Al sincronizar se sube la cola (cada subida solo se aplica si la copia
///   remota no es más reciente) y luego se descargan los cambios remotos
///   posteriores al último cursor, que se fusionan con LWW por entidad.
/// - Los fallos se reintentan con espera exponencial (2 s → 5 min) sin
///   perder la cola.
class SyncService extends ChangeNotifier implements TaskChangeListener {
  SyncService({
    required this.tasks,
    required this.profiles,
    required this.storage,
    this.remote,
    this.identity,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _state = SyncState(
         phase: remote == null || identity == null ? SyncPhase.localOnly : SyncPhase.signedOut,
       );

  static const queueKey = 'moodydo.sync.queue.v1';
  static const cursorKey = 'moodydo.sync.cursor.v1';
  static const ownerKey = 'moodydo.sync.owner.v1';

  final TaskRepository tasks;
  final UserProfileRepository profiles;
  final TaskStorage storage;
  final RemoteStore? remote;
  final IdentityService? identity;
  final DateTime Function() _clock;

  SyncState _state;
  final Map<String, _Op> _queue = {};
  bool _loaded = false;
  bool _running = false;
  bool _again = false;
  int _failures = 0;
  Timer? _retry;

  /// Se llama cuando una descarga remota cambia datos locales.
  VoidCallback? onRemoteChanges;

  SyncState get state => _state;
  bool get isConfigured => remote != null && identity != null;

  void _set(SyncState next) {
    _state = next.copyWith(pending: _queue.length);
    notifyListeners();
  }

  /// Carga la cola, enlaza los repositorios y arranca con identidad anónima.
  Future<void> start() async {
    await _loadQueue();
    tasks.listener = this;
    profiles.onSaved = (profile, at) => _enqueue(
      _Op(key: 'profile', kind: 'profile', atMs: at.millisecondsSinceEpoch, data: profile.toJson()),
    );
    if (!isConfigured) {
      _set(_state);
      return;
    }
    try {
      final uid = await identity!.ensureSignedIn();
      await _adoptOwner(uid);
      _set(_state.copyWith(uid: uid, isAnonymous: identity!.isAnonymous, email: identity!.email));
      await syncNow();
    } catch (error) {
      _set(_state.copyWith(phase: SyncPhase.offline, message: _describe(error)));
      _scheduleRetry();
    }
  }

  @override
  void onTaskSaved(Task task) {
    final id = task.id;
    if (id == null) return;
    _enqueue(_Op(
      key: 'task:$id',
      kind: 'upsert',
      atMs: task.updatedAt?.millisecondsSinceEpoch ?? _clock().millisecondsSinceEpoch,
      data: task.toJson(),
    ));
  }

  @override
  void onTaskDeleted(String id, DateTime deletedAt) {
    _enqueue(_Op(key: 'task:$id', kind: 'delete', atMs: deletedAt.millisecondsSinceEpoch));
  }

  void _enqueue(_Op op) {
    // Sin Firebase no se acumula una cola: al configurarlo, _adoptOwner sube
    // todo lo local de una vez.
    if (!isConfigured) return;
    _queue[op.key] = op;
    unawaited(_persistQueue());
    _set(_state);
    if (isConfigured && identity!.uid != null) unawaited(syncNow());
  }

  Future<void> _loadQueue() async {
    if (_loaded) return;
    _loaded = true;
    final encoded = await storage.read(queueKey);
    if (encoded == null || encoded.isEmpty) return;
    try {
      for (final entry in jsonDecode(encoded) as List<dynamic>) {
        final op = _Op.fromJson(entry as Map<String, dynamic>);
        _queue[op.key] = op;
      }
    } on FormatException catch (error) {
      debugPrint('Cola de sincronización ilegible, se reconstruye: $error');
      await _enqueueEverything();
    }
  }

  Future<void> _persistQueue() async {
    try {
      await storage.write(queueKey, jsonEncode(_queue.values.map((op) => op.toJson()).toList()));
    } catch (error) {
      debugPrint('No se pudo guardar la cola de sincronización: $error');
    }
  }

  /// Si la identidad cambió (otra cuenta), se suben todos los datos locales
  /// a la nueva identidad y se reinicia el cursor; nada local se borra.
  Future<void> _adoptOwner(String uid) async {
    final previous = await storage.read(ownerKey);
    if (previous == uid) return;
    await storage.write(ownerKey, uid);
    await storage.write(cursorKey, '0');
    await _enqueueEverything();
  }

  Future<void> _enqueueEverything() async {
    for (final task in await tasks.loadTasks()) {
      final id = task.id;
      if (id == null) continue;
      _queue['task:$id'] = _Op(
        key: 'task:$id',
        kind: 'upsert',
        atMs: task.updatedAt?.millisecondsSinceEpoch ?? 0,
        data: task.toJson(),
      );
    }
    final profile = await profiles.loadProfile();
    if (profile != null) {
      _queue['profile'] = _Op(
        key: 'profile',
        kind: 'profile',
        atMs: (await profiles.loadUpdatedAt())?.millisecondsSinceEpoch ?? 0,
        data: profile.toJson(),
      );
    }
    await _persistQueue();
  }

  /// Sube la cola y descarga cambios. Llamadas concurrentes se agrupan.
  Future<void> syncNow() async {
    if (!isConfigured) return;
    final uid = identity!.uid;
    if (uid == null) {
      _set(_state.copyWith(phase: SyncPhase.signedOut));
      return;
    }
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    _retry?.cancel();
    _set(_state.copyWith(phase: SyncPhase.syncing, clearMessage: true));
    try {
      do {
        _again = false;
        await _push(uid);
        await _pull(uid);
      } while (_again);
      _failures = 0;
      _set(_state.copyWith(phase: SyncPhase.synced, lastSyncedAt: _clock(), clearMessage: true));
    } catch (error) {
      _failures++;
      _set(_state.copyWith(phase: SyncPhase.offline, message: _describe(error)));
      _scheduleRetry();
    } finally {
      _running = false;
    }
  }

  Future<void> _push(String uid) async {
    final store = remote!;
    for (final op in List.of(_queue.values)) {
      final accepted = switch (op.kind) {
        'upsert' => await store.upsertTaskIfNewer(uid, op.data!, op.atMs),
        'delete' => await store.deleteTaskIfNewer(uid, op.key.substring(5), op.atMs),
        _ => await store.upsertProfileIfNewer(uid, op.data!, op.atMs),
      };
      // La copia remota era más nueva: se descarta la local y se fuerza una
      // descarga completa para traer la versión ganadora.
      if (!accepted) await storage.write(cursorKey, '0');
      // Solo se retira si no fue reemplazada mientras se subía.
      if (identical(_queue[op.key], op)) _queue.remove(op.key);
      await _persistQueue();
    }
  }

  Future<void> _pull(String uid) async {
    final store = remote!;
    final since = int.tryParse(await storage.read(cursorKey) ?? '') ?? 0;
    final changes = await store.fetchTaskChanges(uid, since);
    var cursor = since;
    final upserts = <Task>[];
    final deletions = <String, DateTime>{};
    for (final change in changes) {
      cursor = max(cursor, change.cursorMs);
      if (_queue.containsKey('task:${change.id}')) continue; // lo local pendiente gana hasta subirse
      if (change.isDeleted) {
        deletions[change.id] = DateTime.fromMillisecondsSinceEpoch(change.deletedAtMs!);
      } else if (change.data != null) {
        upserts.add(Task.fromJson(change.data!).copyWith(
          id: change.id,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(change.updatedAtMs),
        ));
      }
    }
    var changed = await tasks.mergeRemote(upserts: upserts, deletions: deletions);

    final profile = await store.fetchProfile(uid);
    if (profile != null && !_queue.containsKey('profile')) {
      changed = await profiles.mergeRemote(
            UserProfile.fromJson(profile.data),
            DateTime.fromMillisecondsSinceEpoch(profile.updatedAtMs),
          ) ||
          changed;
    }
    await storage.write(cursorKey, '$cursor');
    if (changed) onRemoteChanges?.call();
  }

  void _scheduleRetry() {
    _retry?.cancel();
    final seconds = min(300, 2 * pow(2, min(_failures, 8)).toInt());
    _retry = Timer(Duration(seconds: seconds), () => unawaited(syncNow()));
  }

  // ---------------------------------------------------------------------------
  // Identidad
  // ---------------------------------------------------------------------------

  /// Vincula la cuenta anónima a correo y contraseña (mismo `uid`).
  Future<void> linkEmail(String email, String password) async {
    await identity!.linkEmail(email, password);
    _set(_state.copyWith(isAnonymous: false, email: identity!.email));
  }

  /// Entra a una cuenta existente y fusiona los datos locales con los suyos.
  Future<void> signInWithEmail(String email, String password) async {
    final uid = await identity!.signInWithEmail(email, password);
    await _adoptOwner(uid);
    _set(_state.copyWith(uid: uid, isAnonymous: false, email: identity!.email));
    await syncNow();
  }

  /// Cierra la sesión. Los datos locales se conservan; la sincronización se
  /// detiene hasta volver a activar el respaldo.
  Future<void> signOut() async {
    _retry?.cancel();
    await identity!.signOut();
    _set(SyncState(phase: SyncPhase.signedOut, pending: _queue.length));
  }

  /// Reactiva el respaldo con una identidad anónima nueva.
  Future<void> resume() => start();

  static String _describe(Object error) {
    final text = error.toString();
    if (text.contains('unavailable') || text.contains('network') || text.contains('Socket')) {
      return 'Sin conexión. Tus cambios se guardan y se enviarán después.';
    }
    if (text.contains('permission-denied')) {
      return 'El servidor rechazó el acceso. Revisa la configuración de Firebase.';
    }
    return 'No se pudo sincronizar. Se reintentará automáticamente.';
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }
}
