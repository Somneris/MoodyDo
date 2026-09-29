import 'dart:math';

import '../models/task.dart';

class TaskRepository {
  final List<Task> taskList = [];

  // CREATE
  void addTask(Task task) {
    final taskWithId = task.copyWith(
      id: task.id ?? _generateId(),
    );

    taskList.add(taskWithId);
  }

  // READ
  List<Task> getTasks() {
    return List.unmodifiable(taskList);
  }

  // UPDATE
  void updateTask(String id, Task updatedTask) {
    final index = taskList.indexWhere(
      (task) => task.id == id,
    );

    if (index == -1) return;

    taskList[index] = updatedTask;
  }

  // DELETE
  void deleteTask(String id) {
    taskList.removeWhere(
      (task) => task.id == id,
    );
  }

  // PRUEBAS
  void clearTasks() {
    taskList.clear();
  }

  // GENERACIÓN DE ID
  String _generateId() {
    final random = Random();
    return '${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(100000)}';
  }
}