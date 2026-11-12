// Cubre: la memoria por categoría (tiempos reales, márgenes, reprogramaciones,
// no realizadas), la distinción completar tarde / no hacer / cancelar y las
// recomendaciones con muestra mínima.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/agenda_replanner.dart';
import 'package:moodydo/algorithm/available_slot_generator.dart';
import 'package:moodydo/algorithm/category_memory.dart';
import 'package:moodydo/algorithm/category_rules.dart';
import 'package:moodydo/algorithm/insights.dart';
import 'package:moodydo/algorithm/plan_advisor.dart';
import 'package:moodydo/models/category.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/app_settings_repository.dart';
import 'package:moodydo/services/daily_log_repository.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/state/app_controller.dart';

import 'support/memory_storage.dart';

void main() {
  const grace = UserProfile.defaultGraceMinutes;

  Task done(String id, {required int estimated, required int actual, String category = 'Estudio'}) => Task(
    id: id,
    title: id,
    category: category,
    durationMinutes: estimated,
    actualDurationMinutes: actual,
    isCompleted: true,
    completedAt: DateTime(2026, 11, 9, 10),
  );

  UserProfile profileWith(List<Task> tasks) {
    var history = UserProfileHistory();
    for (final task in tasks) {
      history = CategoryMemory.recordOutcome(history, task, graceMinutes: grace);
    }
    return UserProfile(history: history);
  }

  group('duración', () {
    test('21/22. compara estimado y real por categoría, sin mezclarlas', () {
      final profile = profileWith([
        for (var i = 0; i < 3; i++) done('o$i', estimated: 60, actual: 100, category: 'Ocio'),
        for (var i = 0; i < 3; i++) done('t$i', estimated: 60, actual: 60, category: 'Trabajo'),
      ]);
      final memory = CategoryMemory(profile);
      final ocio = memory.statsFor('ocio')!;
      expect(ocio.durationSamples, 3);
      expect(ocio.averageEstimatedMinutes, 60);
      expect(ocio.averageActualMinutes, 100);
      expect(ocio.meanErrorMinutes, 40);
      expect(memory.marginFor('Ocio'), 40);
      expect(memory.marginFor('Trabajo'), 0);
      expect(memory.marginFor('Sin datos'), UserProfile.initialMarginMinutes);
    });

    test('14. la duración sugerida exige historial suficiente y sale de su categoría', () {
      final few = CategoryMemory(profileWith([done('a', estimated: 60, actual: 50)]));
      expect(few.suggestedDuration('Estudio'), isNull);
      expect(few.marginFor('Estudio'), UserProfile.initialMarginMinutes);
      final many = CategoryMemory(profileWith([
        done('a', estimated: 60, actual: 50),
        done('b', estimated: 60, actual: 52),
        done('c', estimated: 60, actual: 58),
      ]));
      expect(many.suggestedDuration('Estudio'), 55);
      expect(many.suggestedDuration('Ocio'), isNull);
    });

    test('la variabilidad aumenta el margen', () {
      final steady = CategoryMemory(profileWith([for (var i = 0; i < 4; i++) done('$i', estimated: 60, actual: 70)]));
      final erratic = CategoryMemory(profileWith([
        done('a', estimated: 60, actual: 40),
        done('b', estimated: 60, actual: 100),
        done('c', estimated: 60, actual: 40),
        done('d', estimated: 60, actual: 100),
      ]));
      expect(erratic.marginFor('Estudio'), greaterThan(steady.marginFor('Estudio')));
    });

    test('un dato extremo no dispara el margen', () {
      final memory = CategoryMemory(profileWith([for (var i = 0; i < 3; i++) done('$i', estimated: 10, actual: 900)]));
      expect(memory.marginFor('Estudio'), CategoryMemory.maxMarginMinutes);
    });

    test('deshacer un resultado lo quita de la memoria', () {
      final task = done('a', estimated: 60, actual: 90);
      var history = CategoryMemory.recordOutcome(UserProfileHistory(), task, graceMinutes: grace);
      history = CategoryMemory.recordOutcome(history, task, graceMinutes: grace, undo: true);
      final stats = history.categoryStats.single;
      expect(stats.completed, 0);
      expect(stats.durationSamples, 0);
      expect(stats.sumError, 0);
      expect(stats.completedByPeriod.values.every((count) => count == 0), isTrue);
    });
  });

  group('recomendaciones', () {
    test('27. con muestras insuficientes no se concluye nada', () {
      final stats = CategoryStats(
        category: 'Estudio',
        durationSamples: InsightEngine.minSamples - 1,
        sumEstimatedMinutes: 240,
        sumActualMinutes: 400,
        sumError: 160,
        sumSquaredError: 6400,
        completed: 4,
        completedByPeriod: const {'morning': 4},
      );
      expect(const InsightEngine().forCategory(stats), isEmpty);
    });

    test('las conclusiones llevan sus datos de origen', () {
      const stats = CategoryStats(
        category: 'Estudio',
        durationSamples: 6,
        sumEstimatedMinutes: 360,
        sumActualMinutes: 540,
        sumError: 180,
        sumSquaredError: 5400,
        completed: 6,
        rescheduled: 6,
      );
      final found = const InsightEngine().forCategory(stats);
      expect(found.map((i) => i.text).join(' '), contains('más tiempo del que estimas'));
      expect(found.map((i) => i.text).join(' '), contains('se reprograman'));
      expect(found.every((i) => i.evidence.isNotEmpty), isTrue);
    });

    test('sueles calcular bien cuando el error es pequeño', () {
      const stats = CategoryStats(
        category: 'Trabajo',
        durationSamples: 5,
        sumEstimatedMinutes: 300,
        sumActualMinutes: 310,
        sumError: 10,
        sumSquaredError: 20,
        completed: 5,
      );
      expect(const InsightEngine().forCategory(stats).single.text, contains('calcular bien'));
    });

    test('la coincidencia con cansancio no se presenta como causa', () {
      const stats = CategoryStats(category: 'Estudio', completed: 6, energyTired: 5, energySame: 1);
      final insight = const InsightEngine().forCategory(stats).single;
      expect(insight.evidence, contains('no una causa'));
    });

    test('sugiere revisar las franjas solo con evidencia repetida; no cambia el perfil', () {
      UserProfile withCounts(Map<String, int> counts) => UserProfile(
        productivePeriods: const {ProductivePeriod.morning},
        history: UserProfileHistory(categoryStats: [CategoryStats(category: 'Estudio', completedByPeriod: counts)]),
      );
      const engine = InsightEngine();
      expect(engine.forProfile(withCounts({'night': 2})).where((i) => i.text.contains('franjas')), isEmpty);
      expect(engine.forProfile(withCounts({'night': 10, 'morning': 1})).where((i) => i.text.contains('franjas')), isNotEmpty);
    });
  });

  group('con el controlador', () {
    late MemoryStorage storage;
    var clock = DateTime(2026, 11, 9, 8);
    final availability = UserProfile(
      categories: CategoryRules.defaults(),
      onboardingCompletedAt: DateTime(2026, 11, 1),
      usualAvailability: [
        WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: 8 * 60, endMinuteOfDay: 20 * 60),
      ],
    );

    Future<AppController> controller({List<Task> tasks = const []}) async {
      await TaskRepository(storage: storage, clock: () => clock).saveTasks(tasks);
      await UserProfileRepository(storage: storage).saveProfile(availability);
      final app = AppController(
        taskRepository: TaskRepository(storage: storage, clock: () => clock),
        profileRepository: UserProfileRepository(storage: storage),
        settingsRepository: AppSettingsRepository(storage: storage),
        dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
        clock: () => clock,
      );
      await app.load();
      return app;
    }

    Task planned(String id, {int? hour, int day = 9, DateTime? deadline}) => Task(
      id: id,
      title: id,
      category: 'Estudio',
      importance: 2,
      satisfaction: 3,
      durationMinutes: 60,
      scheduledDate: hour == null ? null : DateTime(2026, 11, day),
      scheduledHour: hour,
      scheduledMinute: hour == null ? null : 0,
      deadline: deadline,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
    );

    setUp(() {
      storage = MemoryStorage();
      clock = DateTime(2026, 11, 9, 8);
    });

    CategoryStats statsOf(AppController app, [String name = 'Estudio']) =>
        CategoryMemory(app.profile).statsFor(name)!;

    test('21. completar registra el tiempo real una sola vez', () async {
      final app = await controller(tasks: [planned('a', hour: 9)]);
      await app.recordAttempt(app.taskById('a')!, feedback: TaskEnergyFeedback.good, actualDurationMinutes: 90);
      expect(statsOf(app).completed, 1);
      expect(statsOf(app).sumError, 30);
      expect(statsOf(app).energyGood, 1);
      expect(app.taskById('a')!.statsRecorded, isTrue);
      await app.load();
      expect(statsOf(app).completed, 1, reason: 'recargar no vuelve a contarla');
    });

    test('reabrir y completar no duplica', () async {
      final app = await controller(tasks: [planned('a', hour: 9)]);
      await app.recordAttempt(app.taskById('a')!, feedback: TaskEnergyFeedback.normal, actualDurationMinutes: 90);
      await app.reopenTask(app.taskById('a')!);
      expect(statsOf(app).completed, 0);
      expect(app.taskById('a')!.statsRecorded, isFalse);
      await app.recordAttempt(app.taskById('a')!, feedback: TaskEnergyFeedback.normal, actualDurationMinutes: 70);
      expect(statsOf(app).completed, 1);
      expect(statsOf(app).sumError, 10);
    });

    test('los datos antiguos se suman a la memoria una sola vez', () async {
      final app = await controller(tasks: [done('viejo', estimated: 60, actual: 80)]);
      expect(statsOf(app).completed, 1);
      expect(app.taskById('viejo')!.statsRecorded, isTrue);
      await app.load();
      expect(statsOf(app).completed, 1);
    });

    test('23. reprogramar cuenta en la tarea y en su categoría', () async {
      final app = await controller(tasks: [planned('a', hour: 9)]);
      final draft = app.taskById('a')!.copyWith(scheduledHour: 15);
      final decision = app.planDecisionFor(draft);
      final result = await app.applyPlanOption(draft, decision.options.first);
      expect(result.ok, isTrue);
      final saved = app.taskById('a')!;
      expect(saved.scheduledHour, 15);
      expect(saved.rescheduleCount, 1);
      expect(saved.status, TaskStatus.rescheduled);
      expect(statsOf(app).rescheduled, 1);
    });

    test('aplicar exige los datos de planificación', () async {
      final app = await controller();
      final incomplete = Task(id: null, title: 'Sin datos', durationMinutes: 30);
      final option = PlanOption(kind: PlanOptionKind.dateOnly, label: '', reason: '', date: DateTime(2026, 11, 10));
      final result = await app.applyPlanOption(incomplete, option);
      expect(result.ok, isFalse);
      expect(app.tasks, isEmpty);
    });

    test('19. no se ofrece mover una fija y aplicar rechaza intentarlo', () async {
      final fixed = planned('fija', hour: 15).copyWith(schedulingFlexibility: TaskSchedulingFlexibility.fixed);
      final app = await controller(tasks: [fixed]);
      final draft = planned('nueva', hour: 15);
      final decision = app.planDecisionFor(draft);
      expect(decision.status, PlanStatus.conflictFixed);
      expect(decision.options.every((o) => o.moves.isEmpty), isTrue);

      final forged = PlanOption(
        kind: PlanOptionKind.moveFlexible,
        label: '',
        reason: '',
        slot: AvailableSlot(start: DateTime(2026, 11, 9, 15), end: DateTime(2026, 11, 9, 16)),
        moves: [
          ReplanningChange(
            taskId: 'fija',
            taskTitle: 'fija',
            oldSlot: AvailableSlot(start: DateTime(2026, 11, 9, 15), end: DateTime(2026, 11, 9, 16)),
            newSlot: AvailableSlot(start: DateTime(2026, 11, 9, 17), end: DateTime(2026, 11, 9, 18)),
            reason: '',
          ),
        ],
      );
      expect((await app.applyPlanOption(draft, forged)).ok, isFalse);
      expect(app.taskById('fija')!.scheduledHour, 15);
    });

    test('aplicar "mover la flexible" mueve ambas y no solapa', () async {
      final app = await controller(tasks: [planned('flex', hour: 15)]);
      final draft = planned('nueva', hour: 15);
      final move = app.planDecisionFor(draft).options.firstWhere((o) => o.kind == PlanOptionKind.moveFlexible);
      final result = await app.applyPlanOption(draft.copyWith(), move);
      expect(result.ok, isTrue);
      final flex = app.taskById('flex')!;
      expect(flex.scheduledHour, isNot(15));
      expect(flex.rescheduleCount, 1);
      expect(app.tasks, hasLength(2));
    });

    test('20. tras mover una actividad propone el espacio liberado', () async {
      final app = await controller(tasks: [
        planned('Salida', hour: 15, day: 13),
        Task(id: 'Informe', title: 'Informe', category: 'Estudio', importance: 3, satisfaction: 3, durationMinutes: 45, schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable),
      ]);
      final draft = app.taskById('Salida')!.copyWith(scheduledDate: DateTime(2026, 11, 14));
      final decision = app.planDecisionFor(draft);
      final result = await app.applyPlanOption(draft, decision.options.first);
      expect(result.freed?.task.id, 'Informe');
      expect(result.freed!.slot.start, DateTime(2026, 11, 13, 15));
      expect(app.taskById('Informe')!.scheduledDate, isNull, reason: 'es solo una propuesta');
    });

    test('regresión: el espacio liberado nunca propone la misma tarea que se movió', () async {
      final app = await controller(tasks: [planned('Salida', hour: 15, day: 13)]);
      final draft = app.taskById('Salida')!.copyWith(scheduledDate: DateTime(2026, 11, 14));
      final result = await app.applyPlanOption(draft, app.planDecisionFor(draft).options.first);
      expect(result.ok, isTrue);
      expect(result.freed, isNull);
    });

    group('vencidas', () {
      test('25. hecha, no hecha y cancelada dan estados y métricas distintos', () async {
        clock = DateTime(2026, 11, 10, 12);
        final app = await controller(tasks: [
          planned('tarde', deadline: DateTime(2026, 11, 9, 18)),
          planned('nohecha', deadline: DateTime(2026, 11, 9, 18)),
          planned('cancelada', deadline: DateTime(2026, 11, 9, 18)),
        ]);
        await app.resolveOverdue(app.taskById('tarde')!, OverdueAnswer.done, finishedAt: DateTime(2026, 11, 10, 9));
        await app.resolveOverdue(app.taskById('nohecha')!, OverdueAnswer.notDone);
        await app.resolveOverdue(app.taskById('cancelada')!, OverdueAnswer.cancelled);

        final late = app.taskById('tarde')!;
        expect(late.status, TaskStatus.completed);
        expect(late.completedAt, DateTime(2026, 11, 10, 9));
        expect(late.confirmedAt, clock, reason: 'finalización y confirmación son distintas');
        expect(app.taskById('nohecha')!.status, TaskStatus.notDone);
        expect(app.taskById('cancelada')!.status, TaskStatus.cancelled);

        final stats = statsOf(app);
        expect(stats.completed, 1);
        expect(stats.completedLate, 1);
        expect(stats.notDone, 1);
        expect(stats.cancelled, 1);
        expect(stats.completionRate, 0.5, reason: 'cancelar no cuenta como incumplir');
      });

      test('24. reagendar una no realizada conserva el incumplimiento y la reabre', () async {
        clock = DateTime(2026, 11, 10, 12);
        final app = await controller(tasks: [planned('a', hour: 9, day: 9)]);
        await app.resolveOverdue(app.taskById('a')!, OverdueAnswer.notDone);
        expect(statsOf(app).notDone, 1);

        final draft = app.taskById('a')!.copyWith(scheduledDate: DateTime(2026, 11, 11), scheduledHour: 15);
        final decision = app.planDecisionFor(draft);
        final result = await app.applyPlanOption(draft, decision.options.first);
        expect(result.ok, isTrue);
        final saved = app.taskById('a')!;
        expect(saved.reagendaCount, 1);
        expect(saved.rescheduleCount, 0);
        expect(saved.resolution, isNull);
        expect(saved.isActive, isTrue);
        expect(statsOf(app).notDone, 1);
        expect(statsOf(app).rescheduled, 0);

        final again = app.planDecisionFor(saved.copyWith(scheduledHour: 16));
        expect(again.notices.join(' '), contains('La vez anterior'));
      });

      test('el vencimiento por sí solo no cambia el estado', () async {
        clock = DateTime(2026, 11, 12, 12);
        final app = await controller(tasks: [planned('a', hour: 9, day: 9)]);
        final task = app.taskById('a')!;
        expect(app.isPastDue(task), isTrue);
        expect(task.isClosed, isFalse);
        expect(task.status, TaskStatus.scheduled);
      });

      test('una actividad solo se considera atrasada desde el día siguiente', () async {
        clock = DateTime(2026, 11, 9, 23, 30);
        final app = await controller(tasks: [planned('a', hour: 9, day: 9)]);
        expect(app.isPastDue(app.taskById('a')!), isFalse, reason: 'terminó a las 10, pero sigue siendo su día');
        clock = DateTime(2026, 11, 10, 0, 1);
        expect(app.isPastDue(app.taskById('a')!), isTrue);
      });

      test('una tarea con fecha y sin hora, o con límite, vence al terminar ese día', () {
        final dated = Task(id: 'a', title: 'a', scheduledDate: DateTime(2026, 11, 9));
        expect(dated.isPastDueAt(DateTime(2026, 11, 9, 23)), isFalse);
        expect(dated.isPastDueAt(DateTime(2026, 11, 10, 2)), isTrue);
        final limited = Task(id: 'b', title: 'b', deadline: DateTime(2026, 11, 9, 12));
        expect(limited.isPastDueAt(DateTime(2026, 11, 9, 18)), isFalse);
        expect(limited.isPastDueAt(DateTime(2026, 11, 10)), isTrue);
      });
    });

    test('las anotaciones quedan fuera del algoritmo y de los pendientes', () async {
      final app = await controller();
      await app.addNote('Comprar cuaderno');
      expect(app.notes.single.title, 'Comprar cuaderno');
      expect(app.unscheduledTasks, isEmpty);
      expect(app.pendingGroups.unscheduled, isEmpty);
      expect(app.planDecisionFor(planned('otra', hour: 15)).notices, isEmpty);
    });
  });
}
