// Qué hace: Calcula los espacios libres donde cabe una tarea: disponibilidad menos
//   rutinas, eventos y tareas agendadas, recortada a ahora y a su fecha límite.
// Usado por: algoritmo/explicar_recomendacion.dart,
//   algoritmo/motor_de_horarios.dart, algoritmo/mover_actividades.dart,
//   algoritmo/nota_de_un_horario.dart, algoritmo/recomendar_al_planificar.dart,
//   algoritmo/recomendar_lugar.dart, algoritmo/reglas_por_pilares.dart,
//   comun/navegacion/flujos.dart, demostracion/escenario_de_un_mes.dart,
//   estado/controlador_de_la_app.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/pantallas/conversacion.dart
// Depende de: modelos/actividad.dart, modelos/perfil.dart
// Notas: Dart puro. Es la restricción dura del algoritmo: lo que no sale de aquí no
//   se recomienda.
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';

class AvailableSlot {
  const AvailableSlot({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get availableDuration => end.difference(start);

  int get availableMinutes => availableDuration.inMinutes;
}

class AvailableSlotGenerator {
  const AvailableSlotGenerator({this.horizonDays = defaultHorizonDays})
    : assert(horizonDays > 0);

  static const int defaultHorizonDays = 14;

  final int horizonDays;

  List<AvailableSlot> generate({
    required Task task,
    required UserProfile profile,
    required Iterable<Task> agenda,
    required DateTime now,
  }) {
    final durationMinutes = task.durationMinutes;
    if (task.isClosed ||
        _hasAssignedSchedule(task) ||
        durationMinutes == null ||
        durationMinutes <= 0 ||
        profile.planningAvailability.isEmpty) {
      return const [];
    }

    final requiredDuration = Duration(minutes: durationMinutes);
    final horizonEnd = now.add(Duration(days: horizonDays));
    if (task.deadline != null && task.deadline!.isBefore(now)) {
      return const [];
    }

    final firstDay = _dateAtMidnight(now).subtract(const Duration(days: 1));
    final lastDay = _dateAtMidnight(horizonEnd);
    final availability =
        _weeklyRanges(
              profile.planningAvailability,
              firstDay: firstDay,
              lastDay: lastDay,
            )
            .map((range) => _clip(range, now, horizonEnd))
            .whereType<_TimeRange>()
            .toList();
    final mergedAvailability = _merge(availability);
    if (mergedAvailability.isEmpty) return const [];

    final scheduledAgenda = agenda
        .where(
          (scheduledTask) =>
              !_isSameTask(task, scheduledTask) && scheduledTask.isActive,
        )
        .toList();
    if (scheduledAgenda.any(
      (scheduledTask) =>
          scheduledTask.scheduledDate == null &&
          (scheduledTask.scheduledHour != null ||
              scheduledTask.scheduledMinute != null),
    )) {
      return const [];
    }

    // Toda tarea agendada (fija o reprogramable) ocupa su franja: una
    // recomendación nunca crea un solapamiento. Mover una reprogramable solo
    // es posible mediante una replanificación confirmada por el usuario.
    final blockers = <_TimeRange>[
      ..._weeklyRanges(
        profile.fixedRoutines.map((routine) => routine.timeRange),
        firstDay: firstDay,
        lastDay: lastDay,
      ),
      ...scheduledAgenda.map(_taskBlock).whereType<_TimeRange>(),
    ];

    final freeWindows = _subtract(mergedAvailability, _merge(blockers));
    final candidates = <AvailableSlot>[];
    for (final window in freeWindows) {
      var end = window.end;
      final deadline = task.deadline;
      if (deadline != null && deadline.isBefore(end)) end = deadline;
      if (end.difference(window.start) < requiredDuration) continue;
      candidates.add(AvailableSlot(start: window.start, end: end));
    }
    return List.unmodifiable(candidates);
  }

  static bool _hasAssignedSchedule(Task task) =>
      task.scheduledDate != null ||
      task.scheduledHour != null ||
      task.scheduledMinute != null;

  static bool _isSameTask(Task candidate, Task agendaTask) =>
      identical(candidate, agendaTask) ||
      (candidate.id != null && candidate.id == agendaTask.id);

  /// Franja ocupada por un elemento de la agenda.
  ///
  /// - Eventos: ocupan su horario; sin duración (datos antiguos) o sin hora
  ///   válida se bloquea de forma conservadora el resto del día.
  /// - Tareas: solo ocupan espacio si tienen hora y duración conocidas. Una
  ///   tarea "para el viernes" (solo fecha) o con hora pero sin duración no
  ///   bloquea, porque su duración es desconocida y no se inventa.
  static _TimeRange? _taskBlock(Task task) {
    final date = task.scheduledDate;
    if (date == null) return null;

    final dayStart = _dateAtMidnight(date);
    final nextDay = dayStart.add(const Duration(days: 1));
    final hour = task.scheduledHour;
    final minute = task.scheduledMinute ?? 0;
    final validTime = hour != null && hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59;
    final duration = task.durationMinutes;
    final knownDuration = duration != null && duration > 0;

    if (task.type == TaskType.task) {
      if (!validTime || !knownDuration) return null;
      final start = DateTime(date.year, date.month, date.day, hour, minute);
      return _TimeRange(start, start.add(Duration(minutes: duration)));
    }

    if (!validTime) return _TimeRange(dayStart, nextDay);
    final start = DateTime(date.year, date.month, date.day, hour, minute);
    return _TimeRange(start, knownDuration ? start.add(Duration(minutes: duration)) : nextDay);
  }

  static List<_TimeRange> _weeklyRanges(
    Iterable<WeeklyTimeRange> ranges, {
    required DateTime firstDay,
    required DateTime lastDay,
  }) {
    final result = <_TimeRange>[];
    for (
      var day = firstDay;
      !day.isAfter(lastDay);
      day = day.add(const Duration(days: 1))
    ) {
      final weekday = Weekday.values[day.weekday - 1];
      for (final range in ranges) {
        if (!range.weekdays.contains(weekday)) continue;
        final midnight = _dateAtMidnight(day);
        result.add(
          _TimeRange(
            midnight.add(Duration(minutes: range.startMinuteOfDay)),
            midnight.add(Duration(minutes: range.endMinuteOfDay)),
          ),
        );
      }
    }
    return result;
  }

  static List<_TimeRange> _merge(List<_TimeRange> ranges) {
    if (ranges.isEmpty) return const [];
    final sorted = List<_TimeRange>.of(ranges)
      ..sort((a, b) => a.start.compareTo(b.start));
    final merged = <_TimeRange>[];
    var current = sorted.first;
    for (final next in sorted.skip(1)) {
      if (!next.start.isAfter(current.end)) {
        if (next.end.isAfter(current.end)) {
          current = _TimeRange(current.start, next.end);
        }
      } else {
        merged.add(current);
        current = next;
      }
    }
    merged.add(current);
    return merged;
  }

  static List<_TimeRange> _subtract(
    List<_TimeRange> availability,
    List<_TimeRange> blockers,
  ) {
    final free = <_TimeRange>[];
    for (final window in availability) {
      var cursor = window.start;
      for (final blocker in blockers) {
        if (!blocker.end.isAfter(cursor)) continue;
        if (!blocker.start.isBefore(window.end)) break;
        if (blocker.start.isAfter(cursor)) {
          free.add(_TimeRange(cursor, blocker.start));
        }
        if (blocker.end.isAfter(cursor)) cursor = blocker.end;
        if (!cursor.isBefore(window.end)) break;
      }
      if (cursor.isBefore(window.end)) {
        free.add(_TimeRange(cursor, window.end));
      }
    }
    return free;
  }

  static _TimeRange? _clip(_TimeRange range, DateTime start, DateTime end) {
    final clippedStart = range.start.isBefore(start) ? start : range.start;
    final clippedEnd = range.end.isAfter(end) ? end : range.end;
    if (!clippedStart.isBefore(clippedEnd)) return null;
    return _TimeRange(clippedStart, clippedEnd);
  }

  static DateTime _dateAtMidnight(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}

class _TimeRange {
  const _TimeRange(this.start, this.end);

  final DateTime start;
  final DateTime end;
}
