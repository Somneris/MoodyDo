import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';

abstract interface class TaskStorage {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

class SharedPreferencesTaskStorage implements TaskStorage {
  SharedPreferencesTaskStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read(String key) => _preferences.getString(key);

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString(key, value);
}

class TaskRepository {
  TaskRepository({TaskStorage? storage, DateTime Function()? clock})
    : _storage = storage ?? SharedPreferencesTaskStorage(),
      _clock = clock ?? DateTime.now;

  static const String storageKey = 'moodydo.tasks.v1';

  final TaskStorage _storage;
  final DateTime Function() _clock;
  List<Task>? _cache;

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

  Future<Task> addTask(Task draft) async {
    final tasks = List<Task>.of(await loadTasks());
    final task = draft.copyWith(id: _generateId(), updatedAt: _clock());
    tasks.add(task);
    await saveTasks(tasks);
    return task;
  }

  Future<void> updateTask(Task updatedTask) async {
    final id = updatedTask.id;
    if (id == null) return;
    final tasks = List<Task>.of(await loadTasks());
    final index = tasks.indexWhere((task) => task.id == id);
    if (index == -1) return;
    tasks[index] = updatedTask.copyWith(updatedAt: _clock());
    await saveTasks(tasks);
  }

  Future<void> deleteTask(String id) async {
    final tasks = List<Task>.of(await loadTasks())
      ..removeWhere((task) => task.id == id);
    await saveTasks(tasks);
  }

  Future<void> saveTasks(List<Task> tasks) async {
    _cache = List.of(tasks);
    await _storage.write(
      storageKey,
      jsonEncode(_cache!.map((task) => task.toJson()).toList()),
    );
  }

  String _generateId() {
    final random = Random();
    return '${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(100000)}';
  }
}
