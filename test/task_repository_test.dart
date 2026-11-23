// Cubre: la persistencia local de tareas y las lápidas de borrado.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';

void main() {
  test('tasks and completion feedback survive repository reloads', () async {
    final storage = _MemoryTaskStorage();
    final repository = TaskRepository(storage: storage);
    final scheduledDate = DateTime(2026, 9, 29);
    final completedAt = DateTime(2026, 9, 29, 16, 30);

    final created = await repository.addTask(
      Task(
        id: null,
        title: 'Preparar presentación',
        description: 'Revisar las diapositivas',
        scheduledDate: scheduledDate,
        scheduledHour: 15,
        scheduledMinute: 0,
        importance: 3,
        durationMinutes: 45,
      ),
    );

    expect(created.id, isNotEmpty);
    expect(created.isCompleted, isFalse);

    await repository.updateTask(
      created.copyWith(
        isCompleted: true,
        completedAt: completedAt,
        energyFeedback: TaskEnergyFeedback.good,
      ),
    );

    final restoredRepository = TaskRepository(storage: storage);
    final restored = (await restoredRepository.loadTasks()).single;
    expect(restored.id, created.id);
    expect(restored.title, 'Preparar presentación');
    expect(restored.description, 'Revisar las diapositivas');
    expect(restored.scheduledDate, scheduledDate);
    expect(restored.scheduledHour, 15);
    expect(restored.scheduledMinute, 0);
    expect(restored.importance, 3);
    expect(restored.durationMinutes, 45);
    expect(restored.isCompleted, isTrue);
    expect(restored.completedAt, completedAt);
    expect(restored.energyFeedback, TaskEnergyFeedback.good);

    await restoredRepository.updateTask(
      restored.copyWith(
        isCompleted: false,
        clearCompletedAt: true,
        clearEnergyFeedback: true,
      ),
    );
    final reopened = (await TaskRepository(
      storage: storage,
    ).loadTasks()).single;
    expect(reopened.isCompleted, isFalse);
    expect(reopened.completedAt, isNull);
    expect(reopened.energyFeedback, isNull);
  });

  test(
    'task inputs and planning metadata survive repository reloads',
    () async {
      final storage = _MemoryTaskStorage();
      final repository = TaskRepository(storage: storage);
      final scheduledDate = DateTime(2026, 10, 2);
      final deadline = DateTime(2026, 10, 5, 17);

      final created = await repository.addTask(
        Task(
          id: null,
          title: 'Preparar entrega',
          description: 'Revisar el informe final',
          type: TaskType.event,
          scheduledDate: scheduledDate,
          scheduledHour: 14,
          scheduledMinute: 30,
          deadline: deadline,
          importance: 2,
          complexity: 4,
          satisfaction: 5,
          mood: Mood.happy,
          durationMinutes: 60,
          category: 'Estudio',
          generatedByAlgorithm: true,
          aiReason: 'Coincide con el horario preferido.',
        ),
      );

      final restored = (await TaskRepository(
        storage: storage,
      ).loadTasks()).single;

      expect(restored.id, created.id);
      expect(restored.title, 'Preparar entrega');
      expect(restored.description, 'Revisar el informe final');
      expect(restored.type, TaskType.event);
      expect(restored.scheduledDate, scheduledDate);
      expect(restored.scheduledHour, 14);
      expect(restored.scheduledMinute, 30);
      expect(restored.deadline, deadline);
      expect(restored.importance, 2);
      expect(restored.complexity, 4);
      expect(restored.satisfaction, 5);
      expect(restored.mood, Mood.happy);
      expect(restored.durationMinutes, 60);
      expect(restored.category, 'Estudio');
      expect(restored.generatedByAlgorithm, isTrue);
      expect(restored.aiReason, 'Coincide con el horario preferido.');
    },
  );
}

class _MemoryTaskStorage implements TaskStorage {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}
