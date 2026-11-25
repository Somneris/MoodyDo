// Qué hace: Sincroniza por cuenta: cola persistente, subidas que no pisan versiones
//   más nuevas y descargas incrementales.
// Usado por: comun/componentes/sin_conexion.dart,
//   estado/controlador_de_la_app.dart, estado/controlador_de_sesion.dart,
//   pantallas/cuenta/componentes/estado_de_sincronizacion.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   sincronizacion/traer_datos_de_invitado.dart
// Depende de: modelos/actividad.dart, modelos/perfil.dart,
//   modelos/registro_diario.dart, servicios/guardar_actividades.dart,
//   servicios/guardar_perfil.dart, servicios/guardar_registros_diarios.dart,
//   sincronizacion/contrato_de_la_nube.dart
// Notas: Los cambios sin conexión esperan en la cola hasta recuperar la red.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../modelos/registro_diario.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../servicios/guardar_registros_diarios.dart';
import '../servicios/guardar_actividades.dart';
import '../servicios/guardar_perfil.dart';
import 'contrato_de_la_nube.dart';

enum SyncPhase {
  /// Aún no se ha intentado sincronizar en esta sesión.
  idle,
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
  });

  final SyncPhase phase;
  final int pending;
  final DateTime? lastSyncedAt;
  final String? message;

  SyncState copyWith({
    SyncPhase? phase,
    int? pending,
    DateTime? lastSyncedAt,
    String? message,
    bool clearMessage = false,
  }) => SyncState(
    phase: phase ?? this.phase,
    pending: pending ?? this.pending,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    message: clearMessage ? null : message ?? this.message,
  );
}

/// Operación pendiente de subir. Hay como máximo una por entidad: una
/// operación nueva sobre la misma entidad reemplaza a la anterior, lo que
/// evita duplicados y subidas innecesarias.
class _Op {
  const _Op({required this.key, required this.kind, required this.atMs, this.data});

  final String key; // 'task:<id>', 'profile' o 'log:<yyyy-MM-dd>'
  final String kind; // 'upsert' | 'delete' | 'profile' | 'log'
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

/// Sincronización local-first de UN usuario autenticado con Firestore.
///
/// - Toda escritura va primero al almacenamiento local (del ámbito de ese
///   usuario) y se encola aquí; la cola se persiste, así que sobrevive a
///   reinicios y a la falta de red.
/// - Al sincronizar se sube la cola (cada subida solo se aplica si la copia
///   remota no es más reciente) y luego se descargan los cambios remotos
///   posteriores al último cursor, que se fusionan con LWW por entidad.
/// - Los fallos se reintentan con espera exponencial (2 s → 5 min) sin
///   perder la cola.
///
/// El invitado no tiene instancia de este servicio: nunca escribe en
/// Firestore.
class SyncService extends ChangeNotifier implements TaskChangeListener {
  SyncService({
    required this.uid,
    required this.tasks,
    required this.profiles,
    required this.dailyLogs,
    required this.storage,
    required this.remote,
    this.online,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const queueKey = 'moodydo.sync.queue.v1';
  static const taskCursorKey = 'moodydo.sync.cursor.v1';
  static const logCursorKey = 'moodydo.sync.log_cursor.v1';

  /// Última sincronización completa, para mostrarla al reabrir la app.
  static const lastSyncedKey = 'moodydo.sync.last.v1';

  final String uid;
  final TaskRepository tasks;
  final UserProfileRepository profiles;
  final DailyLogRepository dailyLogs;
  final TaskStorage storage;
  final RemoteStore remote;

  /// Avisa si hay red. Sin él, se sabe al fallar un intento.
  final Stream<bool> Function()? online;
  StreamSubscription<bool>? _network;
  bool _noNetwork = false;

  void _networkChanged(bool connected) {
    if (_disposed || connected == !_noNetwork) return;
    _noNetwork = !connected;
    if (connected) {
      _failures = 0;
      unawaited(syncNow());
    } else if (!_running) {
      _set(_state.copyWith(phase: SyncPhase.offline, message: _describe('network')));
    }
  }

  final DateTime Function() _clock;

  SyncState _state = const SyncState(phase: SyncPhase.idle);
  final Map<String, _Op> _queue = {};
  bool _loaded = false;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  /// En pausa no sube ni descarga (mientras se elimina la cuenta).
  bool _paused = false;
  int _failures = 0;
  Timer? _retry;
  Completer<void>? _current;

  /// Se llama cuando una descarga remota cambia datos locales.
  VoidCallback? onRemoteChanges;

  SyncState get state => _state;
  int get pending => _queue.length;

  void _set(SyncState next) {
    if (_disposed) return;
    _state = next.copyWith(pending: _queue.length);
    notifyListeners();
  }

  /// Carga la cola, enlaza los repositorios y sincroniza.
  Future<void> start() async {
    await _loadQueue();
    final last = DateTime.tryParse(await storage.read(lastSyncedKey) ?? '');
    if (last != null) _state = _state.copyWith(lastSyncedAt: last.toLocal());
    tasks.listener = this;
    profiles.onSaved = (profile, at) => _enqueue(
      _Op(key: 'profile', kind: 'profile', atMs: at.millisecondsSinceEpoch, data: profile.toJson()),
    );
    dailyLogs.onSaved = _enqueueLog;
    _network = online?.call().listen(_networkChanged, onError: (Object _) {});
    _set(_state);
    await syncNow();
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

  void _enqueueLog(DailyLog log) => _enqueue(_Op(
    key: 'log:${log.dateKey}',
    kind: 'log',
    atMs: log.updatedAt.millisecondsSinceEpoch,
    data: log.toJson(),
  ));

  void _enqueue(_Op op, {bool sync = true}) {
    _queue[op.key] = op;
    unawaited(_persistQueue());
    _set(_state);
    if (sync) unawaited(syncNow());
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
      await enqueueEverything();
    }
  }

  Future<void> _persistQueue() async {
    try {
      await storage.write(queueKey, jsonEncode(_queue.values.map((op) => op.toJson()).toList()));
    } catch (error) {
      debugPrint('No se pudo guardar la cola de sincronización: $error');
    }
  }

  /// Encola todos los datos locales del usuario (p. ej. tras migrar los datos
  /// del invitado). Las subidas siguen siendo condicionales, así que no
  /// sobrescriben versiones remotas más nuevas.
  Future<void> enqueueEverything() async {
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
    for (final log in await dailyLogs.loadAll()) {
      _queue['log:${log.dateKey}'] = _Op(
        key: 'log:${log.dateKey}',
        kind: 'log',
        atMs: log.updatedAt.millisecondsSinceEpoch,
        data: log.toJson(),
      );
    }
    await _persistQueue();
    _set(_state);
  }

  /// Detiene la sincronización y espera a que termine la que está en curso.
  Future<void> pause() async {
    _paused = true;
    _retry?.cancel();
    await _current?.future;
  }

  /// Vuelve a sincronizar (si eliminar la cuenta no se completó).
  void resume() {
    if (!_paused) return;
    _paused = false;
    unawaited(syncNow());
  }

  /// Sube la cola y descarga cambios. Llamadas concurrentes se agrupan.
  Future<void> syncNow() {
    if (_paused || _disposed) return Future.value();
    if (_noNetwork) {
      _set(_state.copyWith(phase: SyncPhase.offline, message: _describe('network')));
      return Future.value();
    }
    if (_running) {
      _again = true;
      return _current!.future;
    }
    _running = true;
    _current = Completer<void>();
    _retry?.cancel();
    final done = _current!;
    () async {
      _set(_state.copyWith(phase: SyncPhase.syncing, clearMessage: true));
      try {
        do {
          _again = false;
          await _push();
          await _pull();
        } while (_again);
        if (_rejected case final error?) throw error;
        _failures = 0;
        final syncedAt = _clock();
        _set(_state.copyWith(phase: SyncPhase.synced, lastSyncedAt: syncedAt, clearMessage: true));
        await storage.write(lastSyncedKey, syncedAt.toUtc().toIso8601String());
      } catch (error) {
        _failures++;
        _set(_state.copyWith(
          phase: _isNetwork(error) ? SyncPhase.offline : SyncPhase.error,
          message: _describe(error),
        ));
        _scheduleRetry();
      } finally {
        _running = false;
        done.complete();
      }
    }();
    return done.future;
  }

  /// Espera a que todo esté en la nube: `true` cuando ya está, `false` si no
  /// hay conexión y `null` si tarda más de [limit].
  Future<bool?> settled({Duration limit = const Duration(seconds: 45)}) {
    bool? now() => _queue.isEmpty && _state.phase == SyncPhase.synced
        ? true
        : _noNetwork || _state.phase == SyncPhase.offline
        ? false
        : null;
    final first = now();
    if (first != null && !_running) return Future.value(first);
    final done = Completer<bool?>();
    void check() {
      if (done.isCompleted || _running) return;
      final value = now();
      if (value != null) done.complete(value);
    }
    addListener(check);
    unawaited(syncNow());
    return done.future.timeout(limit, onTimeout: () => null).whenComplete(() => removeListener(check));
  }

  /// Sincroniza y devuelve `true` solo si no quedó nada pendiente. Lo usa la
  /// migración del invitado para verificar antes de ofrecer borrar datos.
  Future<bool> flush() async {
    await syncNow();
    return _queue.isEmpty && _state.phase == SyncPhase.synced;
  }

  Future<void> _push() async {
    Object? rejected;
    for (final op in List.of(_queue.values)) {
      final bool accepted;
      try {
        accepted = await _upload(op);
      } catch (error) {
        if (_isNetwork(error)) rethrow;
        // Un documento rechazado no detiene a los demás.
        debugPrint('No se pudo subir ${op.key}: $error');
        rejected ??= error;
        continue;
      }

      // La copia remota era más nueva: se descarta la local y se fuerza una
      // descarga completa para traer la versión ganadora.
      if (!accepted) {
        await storage.write(op.kind == 'log' ? logCursorKey : taskCursorKey, '0');
      }
      // Solo se retira si no fue reemplazada mientras se subía.
      if (identical(_queue[op.key], op)) _queue.remove(op.key);
      await _persistQueue();
    }
    _rejected = rejected;
  }

  /// Lo que el servidor rechazó en la última subida.
  Object? _rejected;

  Future<bool> _upload(_Op op) => switch (op.kind) {
    'upsert' => remote.upsertTaskIfNewer(uid, op.data!, op.atMs),
    'delete' => remote.deleteTaskIfNewer(uid, op.key.substring(5), op.atMs),
    'log' => remote.upsertDailyLogIfNewer(uid, op.data!, op.atMs),
    _ => remote.upsertProfileIfNewer(uid, op.data!, op.atMs),
  };

  Future<void> _pull() async {
    var changed = false;

    final since = int.tryParse(await storage.read(taskCursorKey) ?? '') ?? 0;
    var cursor = since;
    final upserts = <Task>[];
    final deletions = <String, DateTime>{};
    for (final change in await remote.fetchTaskChanges(uid, since)) {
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
    changed = await tasks.mergeRemote(upserts: upserts, deletions: deletions) || changed;
    await storage.write(taskCursorKey, '$cursor');

    final logSince = int.tryParse(await storage.read(logCursorKey) ?? '') ?? 0;
    var logCursor = logSince;
    final logs = <DailyLog>[];
    for (final remoteLog in await remote.fetchDailyLogs(uid, logSince)) {
      logCursor = max(logCursor, remoteLog.cursorMs);
      final log = DailyLog.fromJson(remoteLog.data);
      if (log == null || _queue.containsKey('log:${log.dateKey}')) continue;
      logs.add(log);
    }
    changed = await dailyLogs.mergeRemote(logs) || changed;
    await storage.write(logCursorKey, '$logCursor');

    final profile = await remote.fetchProfile(uid);
    if (profile != null && !_queue.containsKey('profile')) {
      changed = await profiles.mergeRemote(
            UserProfile.fromJson(profile.data),
            DateTime.fromMillisecondsSinceEpoch(profile.updatedAtMs),
          ) ||
          changed;
    }
    if (changed) onRemoteChanges?.call();
  }

  void _scheduleRetry() {
    if (_disposed || _paused) return;
    _retry?.cancel();
    final seconds = min(300, 2 * pow(2, min(_failures, 8)).toInt());
    _retry = Timer(Duration(seconds: seconds), () => unawaited(syncNow()));
  }

  static bool _isNetwork(Object error) {
    final text = error.toString();
    return text.contains('unavailable') ||
        text.contains('network') ||
        text.contains('Socket') ||
        text.contains('deadline-exceeded');
  }

  static String _describe(Object error) {
    if (_isNetwork(error)) {
      return 'Sin conexión. Tus cambios se guardan y se enviarán después.';
    }
    if (error.toString().contains('permission-denied')) {
      return 'El servidor rechazó el acceso. Revisa las reglas de Firestore.';
    }
    return 'No se pudo sincronizar. Se reintentará automáticamente.';
  }

  /// Desconecta los repositorios y detiene los reintentos.
  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    unawaited(_network?.cancel());
    if (identical(tasks.listener, this)) tasks.listener = null;
    profiles.onSaved = null;
    dailyLogs.onSaved = null;
    super.dispose();
  }
}
