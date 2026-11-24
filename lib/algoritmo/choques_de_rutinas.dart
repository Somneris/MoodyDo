// Qué hace: Con qué choca una rutina (otras rutinas, por patrón, y actividades
//   sueltas) y a qué hora cabría todos sus días.
// Usado por: comun/navegacion/flujo_de_rutinas.dart,
//   estado/controlador_de_la_app.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart
// Depende de: modelos/actividad.dart, modelos/rutina.dart
// Notas: Dart puro. Revisa un mes, o tres si se repite por día del mes.
import '../modelos/actividad.dart';
import '../modelos/rutina.dart';

/// Dos rutinas que se cruzan: se decide una vez por patrón, no día por día.
class RoutineClash {
  const RoutineClash(this.routine, this.other, this.days, this.total);

  final Routine routine;
  final Routine other;

  /// Los días en que se cruzan, dentro de lo revisado.
  final List<DateTime> days;

  /// Cuántas veces se hace [routine] en ese tiempo.
  final int total;

  bool get always => days.length == total;

  Set<int> get weekdays => {for (final day in days) day.weekday};

  /// Solo algunos días de la semana: se pueden quitar de la rutina.
  bool get partial => !routine.rule.monthly && !always && weekdays.length < routine.rule.weekdays.length;

  /// «cada martes» o «2 veces en 3 meses».
  String get when => !routine.rule.monthly && (always || partial) ? RoutineRule.weekdaysText(weekdays) : '${days.length} ${days.length == 1 ? 'vez' : 'veces'} en ${routine.rule.monthly ? '3 meses' : 'un mes'}';
}

/// Con qué choca una rutina y a qué hora cabría siempre.
class RoutineClashes {
  const RoutineClashes({required this.routines, required this.tasks, required this.now});

  /// Las demás rutinas y las actividades sueltas.
  final List<Routine> routines;
  final List<Task> tasks;
  final DateTime now;

  DateTime get _today => DateTime(now.year, now.month, now.day);

  static (DateTime, DateTime) _range(Routine routine, DateTime day) {
    final start = day.add(Duration(minutes: routine.startMinute));
    return (start, start.add(Duration(minutes: routine.minutes)));
  }

  static bool _overlap((DateTime, DateTime) a, (DateTime, DateTime) b) => a.$1.isBefore(b.$2) && b.$1.isBefore(a.$2);

  bool _blocks(Routine other, Routine routine) => other.id != routine.id && other.timed;

  /// Los cruces con otras rutinas, los más frecuentes primero.
  List<RoutineClash> withRoutines(Routine routine) {
    if (!routine.timed) return const [];
    final days = routine.daysFrom(_today);
    return [
      for (final other in routines)
        if (_blocks(other, routine))
          if ([
                for (final day in days)
                  if (other.occursOn(day) && _overlap(_range(routine, day), _range(other, day))) day,
              ]
              case final clash when clash.isNotEmpty)
            RoutineClash(routine, other, clash, days.length),
    ]..sort((a, b) => b.days.length.compareTo(a.days.length));
  }

  /// Las actividades sueltas que se cruzan, en orden.
  List<Task> withTasks(Routine routine) {
    if (!routine.timed) return const [];
    final days = routine.daysFrom(_today);
    return [
      for (final task in tasks)
        if (task.isActive && !task.isNote && !task.allDay && task.routineId == null && task.scheduledStart != null)
          if (days.any((day) => _overlap(_range(routine, day), (task.scheduledStart!, task.scheduledStart!.add(Duration(minutes: task.durationMinutes ?? 30)))))) task,
    ]..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
  }

  /// La hora libre en **todos** sus días más cercana a la que tiene, entre
  /// despertar y dormir; `null` si no hay.
  int? freeMinute(Routine routine, {required int wake, required int bed}) {
    final end = bed > wake ? bed : 24 * 60;
    final options = [for (var m = wake; m + routine.minutes <= end; m += 30) m]..sort((a, b) => (a - routine.startMinute).abs().compareTo((b - routine.startMinute).abs()));
    for (final minute in options) {
      if (minute == routine.startMinute) continue;
      final moved = routine.at(minute);
      if (withRoutines(moved).isEmpty && withTasks(moved).isEmpty) return minute;
    }
    return null;
  }
}
