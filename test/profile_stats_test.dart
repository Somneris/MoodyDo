import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/category_memory.dart';
import 'package:moodydo/algorithm/insights.dart';
import 'package:moodydo/algorithm/profile_stats.dart';
import 'package:moodydo/models/category.dart';
import 'package:moodydo/models/daily_log.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';

final _now = DateTime(2026, 10, 15, 12); // Jueves.

Task _done(String category, DateTime at, {int minutes = 60, int? liked}) => Task(
  id: '${category}_${at.toIso8601String()}',
  title: category,
  category: category,
  durationMinutes: minutes,
  actualDurationMinutes: minutes,
  actualSatisfaction: liked,
  isCompleted: true,
  completedAt: at,
);

UserProfile _profileWith(List<Task> tasks, {List<CategoryPreference> categories = const []}) {
  var history = UserProfileHistory();
  for (final task in tasks) {
    history = CategoryMemory.recordOutcome(history, task, graceMinutes: 60);
  }
  return UserProfile(categories: categories, history: history);
}

ProfileStats _compute(List<Task> tasks, {List<CategoryPreference> categories = const [], List<DailyLog> logs = const []}) =>
    ProfileStats.compute(tasks: tasks, profile: _profileWith(tasks, categories: categories), logs: logs, now: _now);

void main() {
  test('sin datos no hay cifras ni patrones', () {
    final stats = _compute(const []);
    expect(stats.completionRate, isNull);
    expect(stats.averageMinutes, isNull);
    expect(stats.hasEvolution, isFalse);
    expect(stats.hasShares, isFalse);
    expect(stats.hasParts, isFalse);
    expect(stats.hasEnergy, isFalse);
    expect(stats.hasSatisfaction, isFalse);
    expect(stats.busiestPartWeek, isNull);
    expect(stats.bestPeriod, isNull);
  });

  test('la jornada sale de cuándo se terminó, no del horario planificado', () {
    final tasks = [
      for (var i = 0; i < 3; i++)
        Task(
          id: 't$i',
          title: 'Leer',
          category: 'Estudio',
          scheduledDate: DateTime(2026, 10, 13 + i - 1),
          scheduledHour: 21,
          durationMinutes: 30,
          isCompleted: true,
          completedAt: DateTime(2026, 10, 13 + i - 1, 8),
        ),
    ];
    final stats = _compute(tasks);
    expect(stats.busiestPartWeek, DayPart.morning);
    expect(stats.partByCategory['Estudio'], DayPart.morning);
    expect(stats.parts.firstWhere((part) => part.part == DayPart.night).month, 0);
  });

  test('compara la semana con los últimos 30 días', () {
    final tasks = [
      _done('Trabajo', DateTime(2026, 10, 14, 9)),
      _done('Trabajo', DateTime(2026, 10, 1, 20)),
      _done('Trabajo', DateTime(2026, 10, 2, 20)),
      // Fuera de los 30 días: solo cuenta en la memoria.
      _done('Trabajo', DateTime(2026, 8, 1, 20)),
    ];
    final stats = _compute(tasks);
    expect(stats.busiestPartWeek, DayPart.morning);
    expect(stats.busiestPartMonth, DayPart.night);
    expect(stats.parts.fold<int>(0, (sum, part) => sum + part.month), 3);
    expect(stats.completed, 4);
  });

  test('calcula tiempo, porcentajes y categorías por debajo de lo deseado', () {
    final tasks = [
      _done('Trabajo', DateTime(2026, 10, 14, 9), minutes: 180),
      _done('Trabajo', DateTime(2026, 10, 13, 9), minutes: 60),
      _done('Estudio', DateTime(2026, 10, 12, 9), minutes: 60),
    ];
    final stats = _compute(tasks, categories: const [
      CategoryPreference(name: 'Trabajo', sharePercent: 40),
      CategoryPreference(name: 'Estudio', sharePercent: 60),
    ]);
    expect(stats.totalMinutes, 300);
    expect(stats.averageMinutes, 100);
    expect(stats.shares.first.name, 'Trabajo');
    expect(stats.shares.first.realPercent, 80);
    expect(stats.shares.last.desiredPercent, 60);
    expect(stats.underserved.map((share) => share.name), ['Estudio']);
  });

  test('una categoría elegida sin actividades aparece con 0 %', () {
    final stats = _compute(
      [_done('Trabajo', DateTime(2026, 10, 14, 9))],
      categories: const [
        CategoryPreference(name: 'Trabajo', sharePercent: 50),
        CategoryPreference(name: 'Ocio', sharePercent: 50),
      ],
    );
    expect(stats.shares.firstWhere((share) => share.name == 'Ocio').realPercent, 0);
  });

  test('la evolución necesita dos semanas con resultados', () {
    final oneWeek = _compute([_done('Trabajo', DateTime(2026, 10, 14, 9))]);
    expect(oneWeek.hasEvolution, isFalse);
    final twoWeeks = _compute([
      _done('Trabajo', DateTime(2026, 10, 14, 9)),
      _done('Trabajo', DateTime(2026, 10, 7, 9)),
    ]);
    expect(twoWeeks.hasEvolution, isTrue);
    expect(twoWeeks.weeks.last.rate, 1);
  });

  test('relaciona energía y actividades completadas por día', () {
    final logs = [
      DailyLog(dateKey: DailyLog.keyFor(DateTime(2026, 10, 12)), energy: 90, updatedAt: _now),
      DailyLog(dateKey: DailyLog.keyFor(DateTime(2026, 10, 13)), energy: 80, updatedAt: _now),
      DailyLog(dateKey: DailyLog.keyFor(DateTime(2026, 10, 14)), energy: 20, updatedAt: _now),
      DailyLog(dateKey: DailyLog.keyFor(DateTime(2026, 10, 15)), energy: 10, updatedAt: _now),
    ];
    final stats = _compute([
      _done('Trabajo', DateTime(2026, 10, 12, 9)),
      _done('Trabajo', DateTime(2026, 10, 12, 10)),
      _done('Trabajo', DateTime(2026, 10, 14, 9)),
    ], logs: logs);
    expect(stats.hasEnergy, isTrue);
    expect(stats.hasEnergyBands, isTrue);
    expect(stats.energyBands.firstWhere((band) => band.label == 'Alta').averagePerDay, 1);
    expect(stats.energyBands.firstWhere((band) => band.label == 'Baja').averagePerDay, 0.5);
  });

  test('la satisfacción solo cuenta respuestas reales', () {
    final stats = _compute([
      _done('Trabajo', DateTime(2026, 10, 12, 9), liked: 5),
      _done('Trabajo', DateTime(2026, 10, 13, 9), liked: 3),
      _done('Trabajo', DateTime(2026, 10, 14, 9), liked: 1),
      _done('Trabajo', DateTime(2026, 10, 14, 10)),
    ]);
    expect(stats.satisfactionSamples, 3);
    expect(stats.averageSatisfaction, 3);
  });

  group('recomendaciones', () {
    const categories = [
      CategoryPreference(name: 'Ocio', sharePercent: 20),
      CategoryPreference(name: 'Estudio', sharePercent: 80),
    ];

    test('avisa si una categoría supera lo previsto esta semana', () {
      final tasks = [
        for (var i = 0; i < 3; i++) _done('Ocio', DateTime(2026, 10, 12 + i, 20), minutes: 90),
        _done('Estudio', DateTime(2026, 10, 12, 9), minutes: 60),
      ];
      final insights = const InsightEngine().forStats(_compute(tasks, categories: categories));
      expect(insights.map((insight) => insight.text), contains(contains('a ocio más tiempo del que habías previsto')));
      expect(insights.map((insight) => insight.text), contains(contains('estudio ha recibido menos tiempo')));
    });

    test('con poco tiempo registrado esta semana no compara', () {
      final insights = const InsightEngine().forStats(
        _compute([_done('Ocio', DateTime(2026, 10, 14, 20))], categories: categories),
      );
      expect(insights, isEmpty);
    });

    test('señala la categoría que acapara el tiempo', () {
      final tasks = [
        for (var i = 0; i < 5; i++) _done('Trabajo', DateTime(2026, 9, 21 + i, 9)),
      ];
      final insights = const InsightEngine().forStats(_compute(tasks));
      expect(insights.single.text, contains('favoreciendo a trabajo'));
    });

    test('señala una franja donde cuesta cumplir', () {
      final tasks = <Task>[
        for (var i = 0; i < 5; i++)
          Task(
            id: 'n$i',
            title: 'Noche',
            category: 'Estudio',
            scheduledDate: DateTime(2026, 10, 5 + i),
            scheduledHour: 21,
            durationMinutes: 60,
            resolution: TaskResolution.notDone,
            resolvedAt: DateTime(2026, 10, 6 + i),
          ),
      ];
      final insights = const InsightEngine().forProfile(_profileWith(tasks));
      expect(insights.map((insight) => insight.text), contains(contains('durante la noche')));
    });
  });
}
