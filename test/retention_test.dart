// Cubre: la retención de 60 días: qué se borra, qué nunca se borra y que las
// métricas y la racha sobreviven al borrado de los registros individuales.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/memoria_por_categoria.dart';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/limpieza_de_lo_antiguo.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

import 'support/memory_storage.dart';

void main() {
  final now = DateTime(2026, 11, 9, 8);
  final old = now.subtract(const Duration(days: 61));
  final recent = now.subtract(const Duration(days: 5));
  const service = RetentionService();

  Task done(String id, DateTime at, {bool recorded = true}) => Task(
    id: id,
    title: id,
    category: 'Estudio',
    durationMinutes: 60,
    actualDurationMinutes: 80,
    isCompleted: true,
    completedAt: at,
    statsRecorded: recorded,
  );

  group('selección', () {
    test('elige completadas y canceladas de más de 60 días', () {
      final cancelled = Task(id: 'c', title: 'c', resolution: TaskResolution.cancelled, resolvedAt: old, statsRecorded: true);
      expect(service.expired([done('a', old), cancelled], now).map((t) => t.id), ['a', 'c']);
    });

    test('nunca elige lo reciente, pendiente, no realizado o sin registrar', () {
      final tasks = [
        done('reciente', recent),
        done('sin-memoria', old, recorded: false),
        Task(id: 'pendiente', title: 'p', scheduledDate: old),
        Task(id: 'no-hecha', title: 'n', resolution: TaskResolution.notDone, resolvedAt: old, statsRecorded: true),
        Task(id: 'nota', title: 'n', isNote: true, updatedAt: old),
      ];
      expect(service.expired(tasks, now), isEmpty);
    });

    test('recuerda los días de actividad sin duplicarlos', () {
      final days = service.archivedDays(['2026-10-01'], [done('a', DateTime(2026, 10, 1, 9)), done('b', DateTime(2026, 10, 2, 9))]);
      expect(days, ['2026-10-01', '2026-10-02']);
    });
  });

  group('con el controlador', () {
    late MemoryStorage storage;
    var clock = now;

    AppController build() => AppController(
      taskRepository: TaskRepository(storage: storage, clock: () => clock),
      profileRepository: UserProfileRepository(storage: storage),
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
      clock: () => clock,
    );

    setUp(() {
      storage = MemoryStorage();
      clock = now;
    });

    Future<void> seed(List<Task> tasks) async {
      await TaskRepository(storage: storage, clock: () => clock).saveTasks(tasks);
      await UserProfileRepository(storage: storage).saveProfile(UserProfile(categories: CategoryRules.defaults()));
    }

    test('28. borra el registro, conserva la métrica y deja activas las demás', () async {
      await seed([
        done('viejo', old, recorded: false),
        done('reciente', recent),
        Task(id: 'activa', title: 'activa', category: 'Estudio', schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable),
      ]);
      final app = build();
      await app.load();

      expect(app.taskById('viejo'), isNull, reason: 'superó los 60 días');
      expect(app.taskById('reciente'), isNotNull);
      expect(app.taskById('activa'), isNotNull);
      final persisted = await TaskRepository(storage: storage, clock: () => clock).loadTasks();
      expect(persisted.map((t) => t.id), isNot(contains('viejo')));

      final stats = CategoryMemory(app.profile).statsFor('Estudio')!;
      expect(stats.completed, 1, reason: 'se sumó antes de borrar el registro');
      expect(stats.sumError, 20);
      expect(app.profile.history.archivedCompleted, 1);
    });

    test('la racha no pierde los días borrados', () async {
      final days = [for (var i = 1; i <= 65; i++) now.subtract(Duration(days: i))];
      await seed([for (var i = 0; i < days.length; i++) done('d$i', days[i], recorded: false)]);
      final before = build();
      await before.load();
      expect(before.tasks.length, lessThan(65), reason: 'se borraron los más antiguos');
      expect(before.streak.currentStreak, 65);
      expect(before.streak.bestStreak, 65);
      expect(before.streak.completedTasks, 65);
    });

    test('se ejecuta una vez al día y no duplica lo archivado', () async {
      await seed([done('viejo', old)]);
      final app = build();
      await app.load();
      expect(app.profile.history.archivedCompleted, 1);
      await app.load();
      expect(app.profile.history.archivedCompleted, 1);
      clock = clock.add(const Duration(days: 1));
      await app.load();
      expect(app.profile.history.archivedCompleted, 1);
    });

    test('un registro borrado deja lápida para que el borrado llegue a la nube', () async {
      await seed([done('viejo', old)]);
      final repository = TaskRepository(storage: storage, clock: () => clock);
      final deleted = <String>[];
      repository.listener = _Recorder(deleted);
      final app = AppController(
        taskRepository: repository,
        profileRepository: UserProfileRepository(storage: storage),
        settingsRepository: AppSettingsRepository(storage: storage),
        dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
        clock: () => clock,
      );
      await app.load();
      expect(deleted, ['viejo']);
    });

    test('renombrar una categoría actualiza tareas, memoria y perfil', () async {
      await seed([done('a', recent, recorded: false)]);
      final app = build();
      await app.load();
      final result = await app.renameCategory('Estudio', 'Universidad');
      expect(result.ok, isTrue);
      expect(app.taskById('a')!.category, 'Universidad');
      expect(CategoryMemory(app.profile).statsFor('Universidad')!.completed, 1);
      expect(app.profile.categories.map((c) => c.name), contains('Universidad'));
      expect((await app.renameCategory('Universidad', 'Trabajo')).ok, isFalse, reason: 'ya existe');
    });

    test('cambiar preferencias conserva el historial y lo registra', () async {
      await seed([done('a', recent, recorded: false)]);
      final app = build();
      await app.load();
      final completed = CategoryMemory(app.profile).statsFor('Estudio')!.completed;
      await app.savePlanningPreferences(
        app.profile.copyWith(productivePeriods: const {ProductivePeriod.night}),
      );
      expect(app.profile.productivePeriods, {ProductivePeriod.night});
      expect(CategoryMemory(app.profile).statsFor('Estudio')!.completed, completed);
      expect(app.profile.history.preferenceChanges, 1);
    });
  });
}

class _Recorder implements TaskChangeListener {
  _Recorder(this.deleted);

  final List<String> deleted;

  @override
  void onTaskDeleted(String id, DateTime deletedAt) => deleted.add(id);

  @override
  void onTaskSaved(Task task) {}
}
