// Cubre: la estimación de energía: punto de partida sin asumir 100 %, reporte que
// manda, franja productiva, respuestas tras las tareas y descansos aprendidos.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/energy_calculator.dart';
import 'package:moodydo/algorithm/energy_estimator.dart';
import 'package:moodydo/models/category.dart';
import 'package:moodydo/models/energy_state.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/app_settings_repository.dart';
import 'package:moodydo/services/daily_log_repository.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/state/app_controller.dart';

import 'support/memory_storage.dart';

void main() {
  const estimator = EnergyEstimator();
  final now = DateTime(2026, 11, 9, 9);
  const sleep = SleepWindow(
    bedtimeEarliest: 23 * 60,
    bedtimeLatest: 24 * 60,
    wakeEarliest: 7 * 60,
    wakeLatest: 8 * 60,
  );

  group('estimación', () {
    test('sin reporte ni sueño no inventa un valor', () {
      expect(estimator.estimate(profile: UserProfile(), state: null, now: now), isNull);
    });

    test('con el sueño parte de una referencia que nunca es 100 %', () {
      final value = estimator.estimate(profile: UserProfile(sleepWindow: sleep), state: null, now: now)!;
      expect(value, lessThan(100));
      expect(value, greaterThan(40));
    });

    test('dormir menos da una referencia menor', () {
      const short = SleepWindow(bedtimeEarliest: 60, bedtimeLatest: 120, wakeEarliest: 6 * 60, wakeLatest: 7 * 60);
      expect(estimator.baseline(short), lessThan(estimator.baseline(sleep)));
    });

    test('el reporte del día manda sobre la referencia del sueño', () {
      final value = estimator.estimate(
        profile: UserProfile(sleepWindow: sleep),
        state: EnergyState(currentEnergy: 30, updatedAt: now),
        now: now,
      );
      expect(value, 30);
    });

    test('el paso del tiempo desgasta', () {
      final state = EnergyState(currentEnergy: 80, updatedAt: now);
      final later = estimator.estimate(profile: UserProfile(), state: state, now: now.add(const Duration(hours: 5)))!;
      expect(later, lessThan(80));
    });

    test('el reporte de ayer no se arrastra hasta cero', () {
      final state = EnergyState(currentEnergy: 50, updatedAt: now.subtract(const Duration(days: 3)));
      final value = estimator.estimate(profile: UserProfile(), state: state, now: now)!;
      expect(value, greaterThanOrEqualTo(40));
    });

    test('16. la franja productiva suma poco: no es energía física', () {
      final state = EnergyState(currentEnergy: 50, updatedAt: now);
      final inside = estimator.estimate(
        profile: UserProfile(productivePeriods: const {ProductivePeriod.morning}),
        state: state,
        now: now,
      )!;
      final outside = estimator.estimate(
        profile: UserProfile(productivePeriods: const {ProductivePeriod.night}),
        state: state,
        now: now,
      )!;
      expect(inside - outside, EnergyEstimator.productiveBonus);
    });
  });

  group('costo de las tareas', () {
    const calculator = EnergyCalculator();
    Task task(int? minutes) => Task(id: 't', title: 't', complexity: 3, durationMinutes: minutes);

    test('la duración influye, con límites', () {
      expect(calculator.estimateTaskCost(task(120)), greaterThan(calculator.estimateTaskCost(task(60))));
      expect(calculator.estimateTaskCost(task(30)), lessThan(calculator.estimateTaskCost(task(60))));
      expect(calculator.estimateTaskCost(task(600)), calculator.estimateTaskCost(task(120)));
      expect(calculator.estimateTaskCost(task(null)), calculator.estimateTaskCost(task(60)));
    });
  });

  group('respuestas tras una tarea', () {
    test('bien sube, igual no cambia y cansado baja', () {
      expect(estimator.responseDelta(TaskEnergyFeedback.good), greaterThan(0));
      expect(estimator.responseDelta(TaskEnergyFeedback.normal), 0);
      expect(estimator.responseDelta(TaskEnergyFeedback.tired), lessThan(0));
    });

    test('lo disfrutable solo suma más si el historial lo respalda', () {
      final enjoyable = Task(id: 't', title: 't', satisfaction: 5);
      final basic = estimator.responseDelta(TaskEnergyFeedback.good, task: enjoyable);
      const few = CategoryStats(category: 'Ocio', energyGood: 2);
      const many = CategoryStats(category: 'Ocio', energyGood: 6, energySame: 1);
      expect(estimator.responseDelta(TaskEnergyFeedback.good, task: enjoyable, stats: few), basic);
      expect(estimator.responseDelta(TaskEnergyFeedback.good, task: enjoyable, stats: many), greaterThan(basic));
      final notEnjoyable = Task(id: 't', title: 't', satisfaction: 1);
      expect(estimator.responseDelta(TaskEnergyFeedback.good, task: notEnjoyable, stats: many), basic);
    });
  });

  group('descansos', () {
    test('la recuperación tiene un límite', () {
      expect(estimator.recoveryFor(RestKind.sleep, 60 * 24, null), EnergyEstimator.maxRecovery);
    });

    test('usa lo aprendido solo con muestras suficientes', () {
      const few = RestStats(kind: RestKind.nap, observedSamples: 1, sumRecoveryPerHour: 5);
      const many = RestStats(kind: RestKind.nap, observedSamples: 3, sumRecoveryPerHour: 15);
      expect(estimator.recoveryPerHour(RestKind.nap, few), estimator.recoveryPerHour(RestKind.nap, null));
      expect(estimator.recoveryPerHour(RestKind.nap, many), 5);
    });

    test('un reporte peor no se aprende como recuperación negativa', () {
      expect(estimator.observedRecoveryPerHour(before: 50, reported: 30, minutes: 30), 0);
      expect(estimator.observedRecoveryPerHour(before: 50, reported: 60, minutes: 30), 20);
    });
  });

  group('con el controlador', () {
    late MemoryStorage storage;
    var clock = now;

    Future<AppController> controller() async {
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

    setUp(() {
      storage = MemoryStorage();
      clock = now;
    });

    test('26. un descanso seguido de un reporte enseña cuánto recupera', () async {
      final app = await controller();
      await app.reportEnergy(40);
      await app.registerRest(RestKind.nap, 30);
      expect(app.displayedEnergy, greaterThan(40));
      clock = clock.add(const Duration(minutes: 20));
      await app.reportEnergy(60);
      final stats = app.profile.history.restStats.single;
      expect(stats.count, 1);
      expect(stats.observedSamples, 1);
      expect(stats.averageRecoveryPerHour, 40);
      // Otro reporte ya no se atribuye a ese descanso.
      await app.reportEnergy(70);
      expect(app.profile.history.restStats.single.observedSamples, 1);
    });

    test('26. cansado baja la estimación y se registra en la categoría', () async {
      final app = await controller();
      await app.reportEnergy(70);
      await app.addTask(Task(id: null, title: 'x', category: 'Estudio', schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable));
      final task = app.tasks.single;
      await app.markDone(task);
      await app.recordAttempt(app.taskById(task.id)!, feedback: TaskEnergyFeedback.tired);
      expect(app.displayedEnergy, lessThan(70));
      expect(app.profile.history.categoryStats.single.energyTired, 1);
      expect(app.tasks.single.isCompleted, isTrue);
    });

    test('la pregunta de energía baja sale una vez por día', () async {
      final app = await controller();
      await app.reportEnergy(15);
      expect(app.needsLowEnergyCheck, isTrue);
      await app.answerLowEnergy(TaskEnergyFeedback.tired);
      expect(app.needsLowEnergyCheck, isFalse);
      expect(app.displayedEnergy, lessThan(15));
      clock = clock.add(const Duration(days: 1));
      await app.reportEnergy(10);
      expect(app.needsLowEnergyCheck, isTrue, reason: 'es otra situación, otro día');
    });

    test('completar sin responder queda en la memoria en la siguiente carga', () async {
      final app = await controller();
      await app.addTask(Task(id: null, title: 'x', category: 'Estudio', schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable));
      await app.markDone(app.tasks.single);
      expect(app.profile.history.categoryStats, isEmpty);
      final reopened = await controller();
      expect(reopened.profile.history.categoryStats.single.completed, 1);
    });
  });
}
