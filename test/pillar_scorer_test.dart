// Cubre: la nota de 0 a 10 por pilares con sus valores fijos de la tabla.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/nota_por_pilares.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';

void main() {
  const scorer = PillarScorer();
  final now = DateTime(2026, 11, 9, 7); // lunes 7:00
  final profile = UserProfile(onboardingCompletedAt: DateTime(2026, 1, 1));

  Task task({int? importance = 3, DateTime? deadline, int? satisfaction = 5, String category = 'Estudio'}) => Task(
    id: 't',
    title: 'Estudiar',
    importance: importance,
    deadline: deadline,
    satisfaction: satisfaction,
    category: category,
    durationMinutes: 60,
  );

  Task busy(String id, DateTime start, {String category = 'Trabajo', int minutes = 60, TaskType type = TaskType.task}) => Task(
    id: id,
    title: id,
    type: type,
    category: category,
    importance: 2,
    satisfaction: 3,
    durationMinutes: minutes,
    scheduledDate: DateTime(start.year, start.month, start.day),
    scheduledHour: start.hour,
    scheduledMinute: start.minute,
  );

  PillarScore score(Task t, DateTime start, {List<Task> agenda = const [], DateTime? earliest, DayPart? requested, List<Task> history = const []}) =>
      scorer.score(task: t, start: start, end: start.add(const Duration(hours: 1)), now: now, profile: profile, agenda: agenda, history: history, earliest: earliest, requested: requested);

  test('the pillars add up to at most 10 and each one has its table value', () {
    final s = score(task(), DateTime(2026, 11, 9, 9), earliest: DateTime(2026, 11, 9, 9));
    expect(s.pillars.map((p) => p.max).fold<double>(0, (a, b) => a + b), 10);
    expect(s.pillar(2).points, 1.5, reason: 'alta en el primer hueco');
    expect(s.pillar(3).points, 0.5, reason: 'sin fecha límite, la mitad');
    expect(s.pillar(4).points, 0.75, reason: 'sin jornada pedida, la mitad');
    expect(s.pillar(7).points, 0.75, reason: 'día libre');
    expect(s.pillar(8).points, 0.4, reason: 'pocos registros');
    expect(s.pillar(9).points, 0.5);
  });

  test('high importance loses points as it waits', () {
    expect(score(task(), DateTime(2026, 11, 9, 15), earliest: DateTime(2026, 11, 9, 9)).pillar(2).points, 1.2);
    expect(score(task(), DateTime(2026, 11, 10, 9), earliest: DateTime(2026, 11, 9, 9)).pillar(2).points, 0.9);
    expect(score(task(), DateTime(2026, 11, 12, 9), earliest: DateTime(2026, 11, 9, 9)).pillar(2).points, 0.5);
    expect(score(task(importance: 2), DateTime(2026, 11, 10, 9)).pillar(2).points, 1.0);
    expect(score(task(importance: 2), DateTime(2026, 11, 12, 9)).pillar(2).points, 0.6);
    expect(score(task(importance: 1), DateTime(2026, 11, 12, 9)).pillar(2).points, 0.75, reason: 'la baja no tiene prisa');
  });

  test('the deadline gives more margin more points', () {
    final limit = DateTime(2026, 11, 12, 18);
    expect(score(task(deadline: limit), DateTime(2026, 11, 9, 9)).pillar(3).points, 1.0);
    expect(score(task(deadline: limit), DateTime(2026, 11, 11, 9)).pillar(3).points, 0.6);
    expect(score(task(deadline: limit), DateTime(2026, 11, 12, 9)).pillar(3).points, 0.3);
  });

  test('the requested part of the day gives 1.5 and another one gives 0', () {
    expect(score(task(), DateTime(2026, 11, 9, 15), requested: DayPart.afternoon).pillar(4).points, 1.5);
    expect(score(task(), DateTime(2026, 11, 9, 9), requested: DayPart.afternoon).pillar(4).points, 0);
  });

  test('energy uses the ranges and the productive band adds one point', () {
    final morning = score(task(), DateTime(2026, 11, 9, 8, 30)).pillar(5);
    expect(morning.points, 2.0, reason: 'energía alta al empezar el día');
    final focused = scorer.score(
      task: task(),
      start: DateTime(2026, 11, 9, 9),
      end: DateTime(2026, 11, 9, 10),
      now: now,
      profile: profile.copyWith(productivePeriods: {ProductivePeriod.morning}),
      agenda: const [],
    );
    expect(focused.pillar(5).points, 3.0);
    final late = score(task(satisfaction: 1), DateTime(2026, 11, 9, 22, 30)).pillar(5);
    expect(late.points, lessThan(1.0), reason: 'de noche y aburrida, poca energía');
  });

  test('demanding neighbours, the day load and the variety change the score', () {
    final heavy = busy('evento', DateTime(2026, 11, 9, 7), minutes: 120, type: TaskType.event);
    expect(score(task(), DateTime(2026, 11, 9, 9), agenda: [heavy]).pillar(6).points, 0.5, reason: 'justo después de algo exigente');
    final full = [for (var h = 10; h < 15; h++) busy('b$h', DateTime(2026, 11, 9, h))];
    expect(score(task(), DateTime(2026, 11, 9, 16), agenda: full).pillar(7).points, 0.15);
    final study = busy('otra', DateTime(2026, 11, 9, 18), category: 'Estudio');
    expect(score(task(), DateTime(2026, 11, 9, 9), agenda: [study]).pillar(9).points, 0.25);
  });

  test('the history of the part of the day counts from five records', () {
    final history = [
      for (var i = 1; i <= 5; i++)
        busy('h$i', DateTime(2026, 11, 9 - i, 9)).copyWith(isCompleted: i <= 4, resolution: i <= 4 ? null : TaskResolution.notDone),
    ];
    final s = score(task(), DateTime(2026, 11, 9, 9), history: history).pillar(8);
    expect(s.points, 0.75, reason: '4 de 5 es 80 %');
    expect(s.reason, contains('4 de 5'));
  });

  test('the score reads with a comma', () {
    expect(formatScore(8.2), '8,2');
  });
}
