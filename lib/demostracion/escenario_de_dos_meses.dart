// Qué hace: Dos meses de uso inventados para la cuenta de prueba (los exporta
//   tool/export_two_months.dart).
// Usado por: punto de entrada
// Depende de: demostracion/escenario_de_una_semana.dart, modelos/actividad.dart,
//   modelos/perfil.dart, modelos/registro_diario.dart
import 'dart:math';

import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../modelos/registro_diario.dart';
import 'escenario_de_una_semana.dart';

/// Dos meses de uso (60 días hacia atrás y 12 hacia adelante) para una cuenta
/// de prueba: hechas, movidas, no realizadas, canceladas, notas, atrasadas y
/// lo que viene. Los datos son inventados y siempre salen iguales para un
/// mismo día.
class TwoMonthScenario {
  TwoMonthScenario(DateTime now) : today = DateTime(now.year, now.month, now.day);

  static const idPrefix = 'meses-';

  final DateTime today;
  final _random = Random(20);
  final List<Task> _tasks = [];

  static const _week = <int, List<(String, String, int, int, bool)>>{
    1: [('Clase de Cálculo', 'Estudio', 8, 120, true), ('Turno de trabajo', 'Trabajo', 14, 180, true), ('Gimnasio', 'Ocio y recreación', 18, 60, false)],
    2: [('Clase de Programación', 'Estudio', 10, 120, true), ('Turno de trabajo', 'Trabajo', 14, 180, true)],
    3: [('Clase de Cálculo', 'Estudio', 8, 120, true), ('Gimnasio', 'Ocio y recreación', 18, 60, false)],
    4: [('Clase de Programación', 'Estudio', 10, 120, true), ('Reunión de equipo', 'Trabajo', 15, 60, true)],
    5: [('Tutoría', 'Estudio', 9, 60, true), ('Gimnasio', 'Ocio y recreación', 18, 60, false)],
    6: [('Salir con amigos', 'Ocio y recreación', 19, 150, false)],
    7: [],
  };

  static const _pool = [
    ('Estudiar cálculo', 'Estudio', 3, 1, 90),
    ('Leer un capítulo', 'Estudio', 2, 3, 45),
    ('Taller de física', 'Estudio', 3, 3, 90),
    ('Avanzar el proyecto', 'Estudio', 3, 5, 120),
    ('Responder correos', 'Trabajo', 2, 3, 30),
    ('Informe semanal', 'Trabajo', 3, 1, 60),
    ('Preparar la presentación', 'Trabajo', 3, 3, 90),
    ('Lavar ropa', 'Deberes personales', 1, 3, 40),
    ('Hacer mercado', 'Deberes personales', 2, 3, 60),
    ('Ordenar el cuarto', 'Deberes personales', 1, 1, 30),
    ('Pagar recibos', 'Deberes personales', 3, 3, 15),
    ('Tocar guitarra', 'Ocio y recreación', 1, 5, 45),
    ('Ver una serie', 'Ocio y recreación', 1, 5, 60),
    ('Llamar a la familia', 'Ocio y recreación', 2, 5, 30),
  ];

  bool _chance(double p) => _random.nextDouble() < p;

  String get _nextId => '$idPrefix${_tasks.length.toString().padLeft(4, '0')}';

  Task _base(String title, String category, DateTime day, int? hour, int minutes, {int minute = 0, bool event = false, bool fixed = false, int importance = 2, int satisfaction = 3}) => Task(
    id: _nextId,
    title: title,
    type: event ? TaskType.event : TaskType.task,
    category: category,
    scheduledDate: day,
    scheduledHour: hour,
    scheduledMinute: hour == null ? null : minute,
    durationMinutes: minutes,
    importance: importance,
    satisfaction: satisfaction,
    mood: satisfaction >= 4 ? Mood.happy : (satisfaction == 3 ? Mood.neutral : Mood.tired),
    schedulingFlexibility: fixed ? TaskSchedulingFlexibility.fixed : TaskSchedulingFlexibility.reprogrammable,
    createdAt: day.subtract(Duration(days: 1 + _random.nextInt(4))),
    updatedAt: day,
  );

  Task _done(Task task, DateTime day) {
    final planned = task.durationMinutes ?? 30;
    final longer = task.category == 'Estudio' ? 1.35 : 1.05;
    final actual = max(10, ((planned * (longer + (_random.nextDouble() - .5) * .3)) / 5).round() * 5);
    final start = task.scheduledStart ?? day.add(Duration(hours: 17 + _random.nextInt(3)));
    final at = start.add(Duration(minutes: actual));
    final feeling = _chance(.55) ? TaskEnergyFeedback.good : (_chance(.6) ? TaskEnergyFeedback.normal : TaskEnergyFeedback.tired);
    return task.copyWith(
      isCompleted: true,
      completedAt: at,
      confirmedAt: at.add(Duration(minutes: _chance(.8) ? 5 : 150)),
      energyFeedback: feeling,
      actualDurationMinutes: _chance(.8) ? actual : null,
      actualSatisfaction: feeling == TaskEnergyFeedback.good ? 5 : (feeling == TaskEnergyFeedback.normal ? 3 : 1),
      lastAttemptOutcome: TaskAttemptOutcome.completed,
    );
  }

  /// Los días, del más antiguo a los próximos.
  List<Task> build() {
    for (var offset = -60; offset <= 12; offset++) {
      final day = DateTime(today.year, today.month, today.day + offset);
      final past = offset < 0;
      for (final (title, category, hour, minutes, fixed) in _week[day.weekday]!) {
        var event = _base(title, category, day, hour, minutes, event: true, fixed: fixed, importance: fixed ? 3 : 1, satisfaction: fixed ? 3 : 5);
        event = event.copyWith(originalScheduledStart: event.scheduledStart);
        if (past) {
          if (_chance(.88) || offset == -1) {
            event = _done(event, day).copyWith(actualDurationMinutes: minutes);
          } else {
            event = event.copyWith(resolution: _chance(.5) ? TaskResolution.notDone : TaskResolution.cancelled, resolvedAt: event.scheduledEnd!.add(const Duration(hours: 2)));
          }
        }
        _tasks.add(event);
      }
      final count = day.weekday >= 6 ? 3 : 2;
      final hours = [7, 11, 16, 20]..shuffle(_random);
      for (var i = 0; i < count; i++) {
        final (title, category, importance, satisfaction, minutes) = _pool[_random.nextInt(_pool.length)];
        final timed = _chance(.8);
        var task = _base(title, category, day, timed ? hours[i] : null, minutes, minute: _chance(.3) ? 30 : 0, importance: importance, satisfaction: satisfaction);
        if (timed) {
          task = task.copyWith(originalScheduledStart: task.scheduledStart, generatedByAlgorithm: _chance(.55));
          if (task.generatedByAlgorithm) task = task.copyWith(aiReason: 'Tu energía es buena a esa hora y el día está libre.');
        }
        // Algunas se movieron antes de hacerse.
        if (past && timed && _chance(.16)) {
          task = task.copyWith(rescheduleCount: 1 + _random.nextInt(2), originalScheduledStart: task.scheduledStart!.subtract(Duration(days: 1 + _random.nextInt(2))));
        }
        if (past) {
          final rate = category == 'Estudio' && (task.scheduledHour ?? 12) >= 20 ? .55 : .84;
          if (_chance(rate)) {
            task = _done(task, day);
          } else if (offset <= -4) {
            task = task.copyWith(resolution: TaskResolution.notDone, resolvedAt: day.add(const Duration(days: 1, hours: 9)));
          }
          // Las de los últimos días quedan atrasadas, para «Por resolver».
        }
        _tasks.add(task);
      }
    }
    for (final (i, (title, category)) in const [('Ideas para el cumpleaños', 'Ocio y recreación'), ('Comprar cargador', 'Deberes personales'), ('Libro que me recomendaron', 'Estudio'), ('Revisar el seguro médico', null)].indexed) {
      _tasks.add(
        Task(
          id: _nextId,
          title: title,
          category: category,
          isNote: true,
          schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
          createdAt: today.subtract(Duration(days: 3 + i * 2)),
          updatedAt: today.subtract(const Duration(days: 2)),
        ),
      );
    }
    return _tasks;
  }

  List<DailyLog> dailyLogs() => [
    for (var offset = -60; offset < 0; offset++) _log(offset),
  ];

  DailyLog _log(int offset) {
    final day = DateTime(today.year, today.month, today.day + offset);
    final (mood, energy) = const [(DailyMood.great, 100.0), (DailyMood.neutral, 85.0), (DailyMood.tired, 70.0)][(offset * 7).abs() % 3];
    return DailyLog(dateKey: DailyLog.keyFor(day), energy: energy, mood: mood, updatedAt: day.add(const Duration(hours: 7)));
  }

  UserProfile profile() => WeekScenario.profile().copyWith(displayName: 'Cuenta de prueba', onboardingCompletedAt: today.subtract(const Duration(days: 61)));
}
