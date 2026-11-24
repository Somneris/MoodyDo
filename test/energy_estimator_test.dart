// Cubre: la estimación de energía: punto de partida sin asumir 100 %, reporte que
// manda, franja productiva, respuestas tras las tareas y descansos aprendidos.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/curva_de_energia.dart';
import 'package:moodydo/algoritmo/gasto_de_energia.dart';
import 'package:moodydo/algoritmo/energia_estimada.dart';
import 'package:moodydo/modelos/categoria.dart';
import 'package:moodydo/modelos/estado_de_energia.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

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

    test('26. un descanso suma 8 % cada 30 minutos, sin tope', () async {
      final app = await controller();
      await app.saveDailyCheckIn(energy: 70);
      final before = app.displayedEnergy!;
      await app.registerRest(RestKind.nap, 30);
      expect(app.displayedEnergy, closeTo(before + EnergyCurve.restPer30, 0.001));
      await app.registerRest(RestKind.pause, 60);
      expect(app.displayedEnergy, closeTo((before + 3 * EnergyCurve.restPer30).clamp(0, 100), 0.001), reason: 'media hora y una hora');
      expect(app.profile.history.restStats.map((s) => s.count).fold(0, (a, b) => a + b), 2);
    });

    test('26. terminar aburrido gasta más y queda en la categoría', () async {
      final app = await controller();
      await app.saveDailyCheckIn(energy: 85);
      await app.addTask(Task(id: null, title: 'x', category: 'Estudio', schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable));
      final task = app.tasks.single;
      final before = app.displayedEnergy!;
      await app.markDone(task);
      await app.recordAttempt(app.taskById(task.id)!, feedback: TaskEnergyFeedback.tired);
      expect(app.displayedEnergy, closeTo(before - EnergyCurve.taskCost * 1.5, 0.001));
      expect(app.lastSpend.value!.amount, closeTo(4.5, 0.001));
      final stats = app.profile.history.categoryStats.single;
      expect(stats.energyTired, 1);
      expect(stats.energySpentCount, 1);
      expect(stats.averageEnergySpent, closeTo(4.5, 0.001));
      expect(app.tasks.single.isCompleted, isTrue);
    });

    test('cerca de dormir, con poca energía y pendientes, ofrece bajar el ritmo una vez por día', () async {
      final app = await controller();
      await app.saveDailyCheckIn(energy: 70);
      await app.addTask(Task(id: null, title: 'Repasar', category: 'Estudio', scheduledDate: DateTime(2026, 11, 9), schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable));
      expect(app.lowEnergyOffer, isNull, reason: 'en la mañana hay energía');
      final (_, bed) = app.energyCurve.awakeRange;
      clock = DateTime(2026, 11, 9).add(Duration(minutes: bed - 60));
      expect(app.displayedEnergy, lessThan(EnergyEstimator.lowEnergy));
      expect(app.lowEnergyOffer?.title, 'Repasar');
      await app.markLowEnergyOffered();
      expect(app.lowEnergyOffer, isNull, reason: 'una vez por día');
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
