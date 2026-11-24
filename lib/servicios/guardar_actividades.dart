// Qué hace: Persistencia local de las tareas, con lápidas de borrado y aviso de
//   cambios para sincronizar.
// Usado por: demostracion/cargar_datos_de_prueba.dart,
//   demostracion/modo_demostracion.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart, estado/preferencias_del_dispositivo.dart,
//   main.dart, servicios/almacenamiento_en_memoria.dart,
//   servicios/almacenamiento_por_cuenta.dart, servicios/guardar_ajustes.dart,
//   servicios/guardar_registros_diarios.dart,
//   servicios/notificaciones_del_sistema.dart, sincronizacion/sincronizar.dart,
//   sincronizacion/traer_datos_de_invitado.dart
// Depende de: modelos/actividad.dart, paquete shared_preferences
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../modelos/actividad.dart';

abstract interface class TaskStorage {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

/// Almacenamiento del que se pueden borrar claves (al eliminar la cuenta).
abstract interface class RemovableStorage {
  /// Borra todas las claves que cumplen [test].
  Future<void> removeWhere(bool Function(String key) test);
}

class SharedPreferencesTaskStorage implements TaskStorage, RemovableStorage {
  SharedPreferencesTaskStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read(String key) => _preferences.getString(key);

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString(key, value);

  @override
  Future<void> removeWhere(bool Function(String key) test) async {
    final keys = await _preferences.getKeys();
    for (final key in keys.where(test)) {
      await _preferences.remove(key);
    }
  }
}

/// Observador de cambios locales (lo usa la sincronización para encolar).
abstract interface class TaskChangeListener {
  void onTaskSaved(Task task);

  void onTaskDeleted(String id, DateTime deletedAt);
}

/// Persistencia local de tareas (fuente de verdad del dispositivo).
///
/// Cada escritura local asigna `updatedAt` (en milisegundos) y avisa a
/// [listener]. Los borrados dejan una "lápida" con su fecha para que una
/// sincronización posterior no resucite una tarea eliminada sin conexión.
class TaskRepository {
  TaskRepository({TaskStorage? storage, DateTime Function()? clock})
    : _storage = storage ?? SharedPreferencesTaskStorage(),
      _clock = clock ?? DateTime.now;

  static const String storageKey = 'moodydo.tasks.v1';
  static const String tombstonesKey = 'moodydo.tasks.tombstones.v1';

  final TaskStorage _storage;
  final DateTime Function() _clock;
  List<Task>? _cache;
  Map<String, int>? _tombstones;
  TaskChangeListener? listener;

  DateTime _stamp() =>
      DateTime.fromMillisecondsSinceEpoch(_clock().millisecondsSinceEpoch);

  Future<List<Task>> loadTasks() async {
    if (_cache != null) return List.unmodifiable(_cache!);
    final encoded = await _storage.read(storageKey);
    if (encoded == null || encoded.isEmpty) {
      _cache = [];
      return const [];
    }
    final decoded = jsonDecode(encoded) as List<dynamic>;
    _cache = decoded
        .map((entry) => Task.fromJson(entry as Map<String, dynamic>))
        .toList();
    return List.unmodifiable(_cache!);
  }

  Future<Map<String, int>> _loadTombstones() async {
    if (_tombstones != null) return _tombstones!;
    final encoded = await _storage.read(tombstonesKey);
    _tombstones = encoded == null || encoded.isEmpty
        ? {}
        : (jsonDecode(encoded) as Map<String, dynamic>).map(
            (key, value) => MapEntry(key, (value as num).toInt()),
          );
    return _tombstones!;
  }

  Future<Task> addTask(Task draft) async {
    final tasks = List<Task>.of(await loadTasks());
    final stamp = _stamp();
    final task = draft.copyWith(id: _generateId(), updatedAt: stamp, createdAt: draft.createdAt ?? stamp);
    tasks.add(task);
    await saveTasks(tasks);
    listener?.onTaskSaved(task);
    return task;
  }

  /// Guarda varias con su propio identificador (las repeticiones de una
  /// rutina). Las que ya existen no se tocan y, sin [revive], tampoco vuelven
  /// las que se borraron. Llevan una fecha antigua: si otra copia se editó,
  /// gana la editada.
  Future<int> addAll(List<Task> drafts, {bool revive = false}) async {
    final tasks = List<Task>.of(await loadTasks());
    final known = {for (final task in tasks) task.id};
    final gone = await _loadTombstones();
    final stamp = revive ? _stamp() : DateTime.utc(2020);
    final fresh = [
      for (final draft in drafts)
        if (draft.id != null && !known.contains(draft.id) && (revive || !gone.containsKey(draft.id))) draft.copyWith(updatedAt: stamp, createdAt: _stamp()),
    ];
    if (fresh.isEmpty) return 0;
    await saveTasks([...tasks, ...fresh]);
    for (final task in fresh) {
      listener?.onTaskSaved(task);
    }
    return fresh.length;
  }

  Future<void> updateTask(Task updatedTask) async {
    final id = updatedTask.id;
    if (id == null) return;
    final tasks = List<Task>.of(await loadTasks());
    final index = tasks.indexWhere((task) => task.id == id);
    if (index == -1) return;
    final saved = updatedTask.copyWith(updatedAt: _stamp());
    tasks[index] = saved;
    await saveTasks(tasks);
    listener?.onTaskSaved(saved);
  }

  Future<void> deleteTask(String id) async {
    final tasks = List<Task>.of(await loadTasks())
      ..removeWhere((task) => task.id == id);
    final deletedAt = _stamp();
    await saveTasks(tasks);
    final tombstones = Map.of(await _loadTombstones())
      ..[id] = deletedAt.millisecondsSinceEpoch;
    await _saveTombstones(tombstones);
    listener?.onTaskDeleted(id, deletedAt);
  }

  /// Escribe primero y solo después actualiza la caché, para que un fallo de
  /// almacenamiento no deje en memoria datos que no están en disco.
  Future<void> saveTasks(List<Task> tasks) async {
    final next = List<Task>.of(tasks);
    await _storage.write(
      storageKey,
      jsonEncode(next.map((task) => task.toJson()).toList()),
    );
    _cache = next;
  }

  Future<void> _saveTombstones(Map<String, int> tombstones) async {
    await _storage.write(tombstonesKey, jsonEncode(tombstones));
    _tombstones = tombstones;
  }

  /// Fusiona cambios remotos con "la escritura más reciente gana" por tarea.
  /// No notifica a [listener] (no deben volver a subirse). Devuelve `true` si
  /// cambió algo localmente.
  Future<bool> mergeRemote({
    required List<Task> upserts,
    required Map<String, DateTime> deletions,
  }) async {
    final tasks = List<Task>.of(await loadTasks());
    final tombstones = Map.of(await _loadTombstones());
    var changed = false;
    int ms(DateTime? value) => value?.millisecondsSinceEpoch ?? 0;

    for (final remote in upserts) {
      final id = remote.id;
      if (id == null) continue;
      final deletedLocally = tombstones[id];
      if (deletedLocally != null && deletedLocally >= ms(remote.updatedAt)) continue;
      final index = tasks.indexWhere((task) => task.id == id);
      if (index == -1) {
        tasks.add(remote);
        changed = true;
      } else if (ms(remote.updatedAt) > ms(tasks[index].updatedAt)) {
        tasks[index] = remote;
        changed = true;
      }
    }
    deletions.forEach((id, deletedAt) {
      final index = tasks.indexWhere((task) => task.id == id);
      if (index != -1 && ms(deletedAt) >= ms(tasks[index].updatedAt)) {
        tasks.removeAt(index);
        changed = true;
      }
      if ((tombstones[id] ?? 0) < ms(deletedAt)) tombstones[id] = ms(deletedAt);
    });

    if (changed) await saveTasks(tasks);
    await _saveTombstones(tombstones);
    return changed;
  }

  String _generateId() {
    final random = Random();
    return '${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(100000)}';
  }
}
