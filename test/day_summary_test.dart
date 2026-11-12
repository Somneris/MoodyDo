import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/day_summary.dart';
import 'package:moodydo/models/task.dart';

final _now = DateTime(2026, 10, 19, 9);

String _clock(DateTime value) => '${value.hour}:${value.minute.toString().padLeft(2, '0')}';

Task _task(String title, {int hour = 10, int minutes = 60, bool done = false}) => Task(
  id: title,
  title: title,
  category: 'Estudio',
  durationMinutes: minutes,
  scheduledDate: DateTime(2026, 10, 19),
  scheduledHour: hour,
  scheduledMinute: 0,
  isCompleted: done,
  completedAt: done ? _now : null,
);

DaySummary _summary({
  List<Task> today = const [],
  List<Task> pastDue = const [],
  List<Task> tomorrow = const [],
  double? energy = 70,
  DateTime? now,
}) => summarizeDay(today: today, pastDue: pastDue, tomorrow: tomorrow, energy: energy, now: now ?? _now, clock: _clock);

void main() {
  test('an empty day is free, calm and offers tomorrow', () {
    final summary = _summary(tomorrow: [_task('Mañana')]);
    expect(summary.title, 'Tu día está libre');
    expect(summary.free, isTrue);
    expect(summary.tone, DayTone.calm);
    expect(summary.tomorrow, hasLength(1));
    expect(summary.detail, contains('Mañana tienes 1 actividad'));
  });

  test('with little to do it names the next activity', () {
    final summary = _summary(today: [_task('Leer', hour: 11), _task('Correr', hour: 15)]);
    expect(summary.title, 'Lo próximo: Leer');
    expect(summary.tone, DayTone.calm);
  });

  test('five activities or six hours make a busy day (orange)', () {
    final many = _summary(today: [for (var i = 0; i < 5; i++) _task('T$i', hour: 10 + i, minutes: 30)]);
    expect(many.title, 'Hoy será un día ocupado');
    expect(many.tone, DayTone.warning);
    final long = _summary(today: [_task('Largo', minutes: 360)]);
    expect(long.title, 'Hoy será un día ocupado');
  });

  test('half done turns the aura green and everything done says so', () {
    expect(_summary(today: [_task('A', done: true), _task('B', hour: 15)]).tone, DayTone.good);
    final all = _summary(today: [_task('A', done: true)]);
    expect(all.title, 'Completaste todo lo de hoy');
    expect(all.tone, DayTone.good);
  });

  test('past due and low energy are warnings; more of them is red', () {
    expect(_summary(today: [_task('A')], pastDue: [_task('Vieja')]).tone, DayTone.warning);
    expect(_summary(today: [_task('A')], energy: 35).tone, DayTone.warning);
    expect(_summary(today: [_task('A')], pastDue: [_task('X'), _task('Y')]).tone, DayTone.bad);
    expect(_summary(today: [_task('A')], energy: 20).tone, DayTone.bad);
    expect(_summary(today: [_task('A')], pastDue: [_task('Vieja')]).detail, contains('«Vieja» quedó pendiente'));
  });

  test('what already passed without being marked is not shown as next', () {
    final at3pm = DateTime(2026, 10, 19, 15);
    final summary = _summary(today: [_task('Clase', hour: 11), _task('Gimnasio', hour: 18)], now: at3pm);
    expect(summary.title, 'Lo próximo: Gimnasio');
    expect(summary.detail, contains('«Clase» (11:00) ya pasó y sigue sin marcar'));
    expect(summary.tone, DayTone.warning);
  });

  test('when everything passed it says so and asks to mark it', () {
    final night = DateTime(2026, 10, 19, 21);
    final summary = _summary(today: [_task('Clase', hour: 11)], now: night);
    expect(summary.title, 'Ya pasó todo lo de hoy');
    expect(summary.detail, contains('sigue sin marcar'));
  });

  test('an activity in progress is shown as now, with what comes after', () {
    final at1030 = DateTime(2026, 10, 19, 10, 30);
    final summary = _summary(today: [_task('Clase', hour: 10), _task('Almuerzo', hour: 13)], now: at1030);
    expect(summary.title, 'Ahora: Clase');
    expect(summary.detail, contains('Hasta las 11:00'));
    expect(summary.detail, contains('Después: «Almuerzo»'));
  });
}
