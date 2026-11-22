// Cubre: el asesor de ubicaciones (día, jornada y posición en lugar de una hora
// exacta), las jornadas que quedan según la hora, la revisión de un horario
// (cruces, rutina, sueño, vecinos, algo mejor para lo importante) y los
// criterios que no distinguen entre opciones.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/category_rules.dart';
import 'package:moodydo/algorithm/placement_advisor.dart';
import 'package:moodydo/algorithm/slot_scorer.dart';
import 'package:moodydo/algorithm/available_slot_generator.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/input_interpreter_service.dart';

void main() {
  // Lunes 9 de noviembre de 2026, 15:00.
  final now = DateTime(2026, 11, 9, 15);
  final advisor = PlacementAdvisor();
  final profile = UserProfile(
    categories: CategoryRules.defaults(),
    sleepWindow: const SleepWindow(bedtimeEarliest: 22 * 60 + 30, bedtimeLatest: 23 * 60 + 30, wakeEarliest: 6 * 60, wakeLatest: 7 * 60),
    fixedRoutines: [
      FixedRoutine(name: 'Almuerzo', timeRange: WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: 12 * 60, endMinuteOfDay: 13 * 60)),
    ],
  );

  Task task(String title, {int? hour, int day = 9, int? minutes = 60, int importance = 2, TaskType type = TaskType.task, int? complexity}) => Task(
    id: title,
    title: title,
    type: type,
    category: 'Estudio',
    importance: importance,
    satisfaction: 3,
    complexity: complexity,
    durationMinutes: minutes,
    scheduledDate: hour == null ? null : DateTime(2026, 11, day),
    scheduledHour: hour,
    scheduledMinute: hour == null ? null : 0,
  );

  group('jornadas', () {
    test('a las 15:00 solo quedan la tarde (desde ahora) y la noche', () {
      final parts = advisor.dayParts(DateTime(2026, 11, 9), profile, now);
      expect(parts.map((p) => p.part), [DayPart.afternoon, DayPart.night]);
      expect(parts.first.start, now, reason: 'la tarde empieza ahora');
      expect(parts.first.rangeLabel(now), 'Ahora–18:00');
      expect(parts.last.end, DateTime(2026, 11, 9, 23), reason: 'la noche termina al acostarse');
    });

    test('otro día ofrece las tres jornadas desde que despierta', () {
      final parts = advisor.dayParts(DateTime(2026, 11, 10), profile, now);
      expect(parts.map((p) => p.part), DayPart.values);
      expect(parts.first.start, DateTime(2026, 11, 10, 6, 30));
    });
  });

  group('ubicaciones', () {
    test('a fixed day keeps every option on that day and names the position', () {
      final gym = task('Gimnasio', hour: 17, day: 10);
      final options = advisor.placementsFor(task: task('Leer', minutes: null), days: [DateTime(2026, 11, 10)], agenda: [gym], profile: profile, now: now);
      expect(options, isNotEmpty);
      expect(options.length, lessThanOrEqualTo(3));
      expect(options.every((o) => o.day == DateTime(2026, 11, 10)), isTrue);
      expect(options.any((o) => o.position.contains('Gimnasio')), isTrue, reason: 'antes o después de lo que ya hay');
    });

    test('several days spread the options: never twice the same part of the same day', () {
      final options = advisor.placementsFor(
        task: task('Proyecto'),
        days: [DateTime(2026, 11, 10), DateTime(2026, 11, 11), DateTime(2026, 11, 12)],
        agenda: const [],
        profile: profile,
        now: now,
      );
      final keys = options.map((o) => '${o.day.day}-${o.part}').toSet();
      expect(keys.length, options.length);
    });

    test('asking for a part of the day only looks there', () {
      final options = advisor.placementsFor(task: task('Leer'), days: [DateTime(2026, 11, 9)], part: DayPart.night, agenda: const [], profile: profile, now: now);
      expect(options, isNotEmpty);
      expect(options.every((o) => o.part == DayPart.night), isTrue);
    });

    test('a single free gap gives a single option', () {
      final busy = [task('Turno', hour: 15, minutes: 4 * 60), task('Cena', hour: 20, minutes: 3 * 60)];
      final options = advisor.placementsFor(task: task('Llamar', minutes: 60), days: [DateTime(2026, 11, 9)], agenda: busy, profile: profile, now: now);
      expect(options, hasLength(1));
      expect(options.single.gap.start, DateTime(2026, 11, 9, 19));
      expect(options.single.position, contains('Turno'));
    });
  });

  group('revisar un horario', () {
    test('a free event says what is before and after', () {
      final clase = task('Clase', hour: 16, day: 10);
      final check = advisor.checkTime(task: task('Trabajo', type: TaskType.event, minutes: 5 * 60), start: DateTime(2026, 11, 10, 18), agenda: [clase], profile: profile, now: now);
      expect(check.free, isTrue);
      expect(check.before?.title, 'Clase');
      expect(check.end, DateTime(2026, 11, 10, 23));
    });

    test('an overlap lists what is already there', () {
      final a = task('Reunión', hour: 19, day: 10);
      final b = task('Lectura', hour: 20, day: 10, minutes: null);
      final check = advisor.checkTime(task: task('Trabajo', type: TaskType.event, minutes: 5 * 60), start: DateTime(2026, 11, 10, 18), agenda: [a, b], profile: profile, now: now);
      expect(check.free, isFalse);
      expect(check.conflicts.map((t) => t.title), ['Reunión', 'Lectura'], reason: 'una tarea sin duración cuenta si cae dentro');
    });

    test('routine and sleep are reported', () {
      expect(advisor.checkTime(task: task('X'), start: DateTime(2026, 11, 10, 12), agenda: const [], profile: profile, now: now).routine, 'Almuerzo');
      expect(advisor.checkTime(task: task('X'), start: DateTime(2026, 11, 10, 23, 30), agenda: const [], profile: profile, now: now).asleep, isTrue);
    });
  });

  test('describing a day uses its real activities', () {
    final agenda = [task('Clase', hour: 8, day: 11), task('Turno', hour: 14, day: 11)];
    expect(advisor.describeDay(DateTime(2026, 11, 11), agenda, now), 'El miércoles 11 tienes 2 actividades: «Clase», «Turno».');
    expect(advisor.describeDay(DateTime(2026, 11, 12), agenda, now), 'El jueves 12 lo tienes libre.');
  });

  test('criteria that are the same in every option are grouped, not shown as reasons', () {
    final scorer = SlotScorer();
    final t = task('Leer');
    final scores = [
      for (final h in [16, 20])
        scorer.score(task: t, slot: AvailableSlot(start: DateTime(2026, 11, 10, h), end: DateTime(2026, 11, 10, h + 1)), profile: profile, agenda: const [], now: now),
    ];
    final same = sameCriteria(scores);
    expect(same, containsAll(['Prioridad', 'Satisfacción', 'Urgencia']), reason: 'dependen de la tarea, no del horario');
  });

  test('«de 6 a 11» written at 3 p. m. for today means 18 to 23', () {
    final interpreter = InputInterpreterService(clock: () => now);
    final parsed = interpreter.interpret('Trabajar hoy de 6 a 11');
    expect(parsed.scheduledHour, 18);
    expect(parsed.durationMinutes, 5 * 60);
    final morning = InputInterpreterService(clock: () => DateTime(2026, 11, 9, 5)).interpret('Trabajar hoy de 6 a 11');
    expect(morning.scheduledHour, 6, reason: 'por la mañana se mantiene');
  });

  group('cruces', () {
    ConflictAdvice advise(Task mine, List<Task> agenda) {
      final check = advisor.checkTime(task: mine, start: mine.scheduledStart!, agenda: agenda, profile: profile, now: now);
      return advisor.adviseConflict(task: mine, check: check, agenda: agenda, profile: profile, now: now);
    }

    test('1. with something fixed and another gap that day, another moment', () {
      final meeting = task('Reunión', hour: 10, day: 10, type: TaskType.event).copyWith(schedulingFlexibility: TaskSchedulingFlexibility.fixed);
      final advice = advise(task('Estudiar', hour: 10, day: 10), [meeting]);
      expect(advice.choice, ConflictChoice.otherMoment);
      expect(advice.rule, 1);
    });

    test('2. a flexible task that is not more important and has another place is moved', () {
      final other = task('Lavar', hour: 10, day: 10, importance: 1).copyWith(schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable);
      final advice = advise(task('Estudiar', hour: 10, day: 10, importance: 3), [other]);
      expect(advice.choice, ConflictChoice.moveOther);
      expect(advice.rule, 2);
    });

    test('3. two short things can be done at the same time', () {
      final other = task('Llamar', hour: 10, day: 10, minutes: 15, importance: 3).copyWith(schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable);
      final advice = advise(task('Lavar', hour: 10, day: 10, minutes: 20, importance: 1), [other]);
      expect(advice.choice, ConflictChoice.both);
      expect(advice.rule, 3);
    });
  });
}
