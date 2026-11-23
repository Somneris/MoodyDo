// Cubre: los módulos de Progreso (PM1–PM9): cada uno con su versión «va
// bien» o «se puede mejorar», calculado con datos reales, y el mínimo de datos
// para decir algo (PR3).
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:moodydo/algoritmo/lo_que_encontre.dart';
import 'package:moodydo/modelos/categoria.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';

void main() {
  final now = DateTime(2026, 11, 22, 20);
  final profile = UserProfile(
    categories: CategoryRules.defaults(),
    productivePeriods: {ProductivePeriod.morning},
  );

  Task task(String id, {required int daysAgo, int hour = 9, bool done = true, bool byMoody = false, String category = 'Estudio', int? actual, int reschedules = 0}) {
    final day = DateTime(now.year, now.month, now.day - daysAgo);
    return Task(
      id: id,
      title: id,
      category: category,
      durationMinutes: 60,
      scheduledDate: day,
      scheduledHour: hour,
      scheduledMinute: 0,
      isCompleted: done,
      completedAt: done ? day.add(Duration(hours: hour, minutes: 50)) : null,
      actualDurationMinutes: actual,
      generatedByAlgorithm: byMoody,
      rescheduleCount: reschedules,
      createdAt: day.subtract(const Duration(days: 10)),
    );
  }

  test('PR3: without 7 days and 10 resolved activities it says nothing', () {
    final (ready, resolved, _) = ProgressModules.readiness([task('a', daysAgo: 1)], now);
    expect(ready, isFalse);
    expect(resolved, 1);
  });

  test('PM1: compares the hours you choose with the ones Moody recommends', () {
    final tasks = [
      for (var i = 0; i < 4; i++) task('mine$i', daysAgo: i + 1),
      for (var i = 0; i < 4; i++) task('moody$i', daysAgo: i + 1, byMoody: true, done: i == 0),
    ];
    final modules = const ProgressModules().compute(tasks: tasks, profile: profile, now: now);
    final pm1 = modules.firstWhere((m) => m.code.startsWith('PM1'));
    expect(pm1.code, 'PM1b', reason: 'tú bien, Moody no');
    expect(pm1.pair!.left, '4 de 4');
    expect(pm1.pair!.right, '1 de 4');
    expect(pm1.advice!.code, 'RE1');
  });

  test('PM2: says when the declared periods do not match where things get done', () {
    final tasks = [for (var i = 0; i < 6; i++) task('n$i', daysAgo: i + 1, hour: 20)];
    final modules = const ProgressModules().compute(tasks: tasks, profile: profile, now: now);
    expect(modules.any((m) => m.code == 'PM2b'), isTrue);
  });

  test('PM3: the first priority compared with the real time order', () {
    final ordered = profile.copyWith(categories: [
      for (final name in ['Estudio', 'Trabajo', 'Ocio y recreación']) CategoryPreference(name: name, sharePercent: 0),
    ]);
    final tasks = [
      for (var i = 0; i < 5; i++) task('w$i', daysAgo: i + 1, category: 'Trabajo', actual: 120),
      task('e', daysAgo: 1, category: 'Estudio', actual: 30),
    ];
    final modules = const ProgressModules().compute(tasks: tasks, profile: ordered, now: now);
    final pm3 = modules.firstWhere((m) => m.code.startsWith('PM3'));
    expect(pm3.code, 'PM3b');
    expect(pm3.big, 'Estudio quedó 2.º');
  });

  test('PM8 only appears with 5 real times and a difference of 20 % or more', () {
    final tasks = [for (var i = 0; i < 5; i++) task('t$i', daysAgo: i + 1, actual: 80)];
    final modules = const ProgressModules().compute(tasks: tasks, profile: profile, now: now);
    final pm8 = modules.firstWhere((m) => m.code == 'PM8');
    expect(pm8.big, contains('33 % más'));
    final fewer = const ProgressModules().compute(tasks: tasks.take(4).toList(), profile: profile, now: now);
    expect(fewer.any((m) => m.code == 'PM8'), isFalse);
  });

  test('PM9 is the record of the period', () {
    final modules = const ProgressModules().compute(tasks: [task('a', daysAgo: 1), task('b', daysAgo: 2, reschedules: 1)], profile: profile, now: now);
    final pm9 = modules.firstWhere((m) => m.code == 'PM9');
    expect(pm9.text, contains('Reprogramadas 1'));
  });
}
