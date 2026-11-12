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
}) => summarizeDay(today: today, pastDue: pastDue, tomorrow: tomorrow, energy: energy, now: _now, clock: _clock);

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
}
