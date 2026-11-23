// Cubre: los casos de uso del controlador, fallos de escritura y persistencia.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/racha_y_logros.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

import 'support/memory_storage.dart';

void main() {
  var clock = DateTime(2026, 10, 19, 8);

  AppController controllerFor(MemoryStorage storage) => AppController(
    taskRepository: TaskRepository(storage: storage, clock: () => clock),
    profileRepository: UserProfileRepository(storage: storage),
    settingsRepository: AppSettingsRepository(storage: storage),
    dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
    clock: () => clock,
  );

  final availability = UserProfile(
    usualAvailability: [
      WeeklyTimeRange(
        weekdays: Weekday.values.toSet(),
        startMinuteOfDay: 9 * 60,
        endMinuteOfDay: 18 * 60,
      ),
    ],
  );

  setUp(() => clock = DateTime(2026, 10, 19, 8));

  test('selecting a recommendation saves an explained algorithmic task', () async {
    final storage = MemoryStorage();
    final controller = controllerFor(storage);
    await controller.load();
    await controller.saveProfile(availability);

    final draft = Task(id: null, title: 'Estudiar', durationMinutes: 60, importance: 3);
    final options = controller.recommendationsFor(draft);
    expect(options, isNotEmpty);
    expect(options.length, lessThanOrEqualTo(3));

    final result = await controller.scheduleWithRecommendation(draft, options.first);
    expect(result.ok, isTrue);
    final saved = controller.tasks.single;
    expect(saved.generatedByAlgorithm, isTrue);
    expect(saved.aiReason, options.first.explanation);
    expect(saved.scheduledStart, options.first.slot.start);
    expect(saved.updatedAt, isNotNull);
  });

  test('a manual time is evaluated as the user proposal', () async {
    final controller = controllerFor(MemoryStorage());
    await controller.load();
    await controller.saveProfile(availability);

    final draft = Task(
      id: null,
      title: 'Leer',
      durationMinutes: 60,
      scheduledDate: DateTime(2026, 10, 19),
      scheduledHour: 15,
    );
    final options = controller.recommendationsFor(draft);
    expect(
      options.any(
        (o) =>
            o.isUserProposal ||
            o.originalUserProposal?.start == DateTime(2026, 10, 19, 15),
      ),
      isTrue,
    );
  });

  test('completing records feedback once, learns and survives a restart', () async {
    final storage = MemoryStorage();
    final controller = controllerFor(storage);
    await controller.load();
    await controller.addTask(
      Task(
        id: null,
        title: 'Escribir',
        category: 'Estudio',
        durationMinutes: 45,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 9,
      ),
    );
    clock = DateTime(2026, 10, 19, 10);
    final task = controller.tasks.single;

    final result = await controller.recordAttempt(
      task,
      feedback: TaskEnergyFeedback.good,
      actualDurationMinutes: 50,
      actualSatisfaction: 4,
    );
    expect(result.ok, isTrue);
    expect(result.replanning, isNull);

    final restarted = controllerFor(storage);
    await restarted.load();
    final reloaded = restarted.tasks.single;
    expect(reloaded.isCompleted, isTrue);
    expect(reloaded.actualDurationMinutes, 50);
    expect(reloaded.actualSatisfaction, 4);
    expect(restarted.profile.history.processedFeedbackIds, [reloaded.feedbackEventId]);
    expect(restarted.profile.history.completionBehavior!.completedTaskCount, 1);
    expect(restarted.streak.currentStreak, 1);
  });

  test('reopening clears the previous feedback', () async {
    final controller = controllerFor(MemoryStorage());
    await controller.load();
    await controller.addTask(Task(id: null, title: 'X', durationMinutes: 30));
    await controller.recordAttempt(
      controller.tasks.single,
      feedback: TaskEnergyFeedback.tired,
      actualSatisfaction: 2,
    );
    await controller.reopenTask(controller.tasks.single);

    final task = controller.tasks.single;
    expect(task.isCompleted, isFalse);
    expect(task.energyFeedback, isNull);
    expect(task.actualSatisfaction, isNull);
    expect(task.feedbackEventId, isNull);
  });

  test('postponing proposes a replanning that is applied only on confirmation', () async {
    final controller = controllerFor(MemoryStorage());
    await controller.load();
    await controller.saveProfile(availability);
    await controller.addTask(
      Task(
        id: null,
        title: 'Gimnasio',
        durationMinutes: 60,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 9,
        schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      ),
    );
    final task = controller.tasks.single;

    final result = await controller.recordAttempt(
      task,
      feedback: TaskEnergyFeedback.normal,
      outcome: TaskAttemptOutcome.postponed,
    );
    final proposal = result.replanning!;
    expect(proposal.isValid, isTrue);
    expect(controller.tasks.single.scheduledStart, DateTime(2026, 10, 19, 9),
        reason: 'no se mueve sin confirmación');

    final applied = await controller.applyReplanning(proposal);
    expect(applied.ok, isTrue);
    expect(controller.tasks.single.scheduledStart, proposal.changes.single.newSlot.start);
    expect(controller.tasks.single.generatedByAlgorithm, isTrue);
  });

  test('a failed write keeps the previous state and reports the error', () async {
    final storage = MemoryStorage();
    final controller = controllerFor(storage);
    await controller.load();
    await controller.addTask(Task(id: null, title: 'Persistente'));
    storage.failWrites = true;

    final result = await controller.addTask(Task(id: null, title: 'Fallida'));
    expect(result.ok, isFalse);
    expect(controller.tasks.map((t) => t.title), ['Persistente']);
  });

  test('morning energy persists across restarts', () async {
    final storage = MemoryStorage();
    final controller = controllerFor(storage);
    await controller.load();
    await controller.saveDailyCheckIn(energy: 70);

    final restarted = controllerFor(storage);
    await restarted.load();
    expect(restarted.morningEnergy, 70);
  });

  test('streak counts consecutive active days', () {
    final tasks = [
      for (final day in [15, 17, 18, 19])
        Task(
          id: '$day',
          title: 'Día $day',
          isCompleted: true,
          completedAt: DateTime(2026, 10, day, 18),
        ),
    ];
    final summary = const StreakCalculator().summarize(tasks, DateTime(2026, 10, 19, 20));
    expect(summary.currentStreak, 3);
    expect(summary.bestStreak, 3);
    final yesterdayOnly = const StreakCalculator().summarize(
      tasks.where((t) => t.id != '19'),
      DateTime(2026, 10, 19, 8),
    );
    expect(yesterdayOnly.currentStreak, 2, reason: 'hoy aún no rompe la racha');
  });
}
