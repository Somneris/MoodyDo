// Qué hace: Resume el día para el Home: libre, ocupado (5 actividades o 6 h), lo
//   próximo o todo hecho, y el tono que colorea el aura de la hoja.
// Usado por: screens/home_screen.dart
// Depende de: models/task.dart
// Notas: Dart puro. Rojo con 2 atrasadas o energía < 25; naranja con día ocupado, 1
//   atrasada o energía < 40; verde con la mitad hecha.
import '../models/task.dart';

/// Tono del día: da color al aura de la hoja del Home.
enum DayTone {
  /// Normal (azul).
  calm,

  /// Va bien (verde).
  good,

  /// Conviene prestar atención (naranja).
  warning,

  /// Desfavorable (rojo).
  bad,
}

/// Resumen breve del día para la tarjeta del Home.
class DaySummary {
  const DaySummary({
    required this.title,
    required this.detail,
    required this.tone,
    this.free = false,
    this.tomorrow = const [],
  });

  final String title;
  final String detail;
  final DayTone tone;

  /// No queda nada pendiente hoy: se ofrece ver mañana.
  final bool free;
  final List<Task> tomorrow;
}

/// Actividades a partir de las que el día se considera ocupado.
const kBusyActivities = 5;

/// Minutos planificados a partir de los que el día se considera ocupado.
const kBusyMinutes = 360;

/// Energía por debajo de la cual se avisa (naranja) y se alerta (rojo).
const kLowEnergy = 40.0;
const kVeryLowEnergy = 25.0;

String _time(DateTime value, String Function(DateTime) clock) => clock(value);

/// Resume el día con lo que hay registrado. [today] son las actividades de hoy
/// (abiertas y cerradas), [pastDue] lo que quedó sin resolver de días
/// anteriores y [tomorrow] lo de mañana. [clock] formatea las horas.
DaySummary summarizeDay({
  required List<Task> today,
  required List<Task> pastDue,
  required List<Task> tomorrow,
  required double? energy,
  required DateTime now,
  required String Function(DateTime) clock,
}) {
  final open = today.where((task) => task.isActive).toList();
  final done = today.where((task) => task.isCompleted).length;
  final plannedMinutes = open.fold<int>(0, (sum, task) => sum + (task.durationMinutes ?? 0));
  final busy = open.length >= kBusyActivities || plannedMinutes >= kBusyMinutes;
  final progress = today.isEmpty ? 0.0 : done / today.length;

  // Lo que tenía hora y ya pasó sin marcarse: el resumen lo dice y no lo
  // sigue mostrando como «lo próximo».
  final timed = open.where((task) => task.scheduledStart != null).toList()
    ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
  final passed = timed.where((task) => !_endOf(task).isAfter(now)).toList();

  final DayTone tone;
  if (pastDue.length >= 2 || (energy != null && energy < kVeryLowEnergy)) {
    tone = DayTone.bad;
  } else if (busy || pastDue.length == 1 || passed.isNotEmpty || (energy != null && energy < kLowEnergy)) {
    tone = DayTone.warning;
  } else if (today.isNotEmpty && (progress >= 0.5 || open.isEmpty)) {
    tone = DayTone.good;
  } else {
    tone = DayTone.calm;
  }

  final behind = pastDue.isEmpty
      ? ''
      : pastDue.length == 1
      ? ' Además, «${pastDue.single.title}» quedó pendiente de otro día.'
      : ' Además, ${pastDue.length} actividades quedaron pendientes de días anteriores.';

  if (open.isEmpty) {
    final next = tomorrow.where((task) => task.isActive).toList();
    final tomorrowText = next.isEmpty
        ? 'Mañana también está libre.'
        : 'Mañana tienes ${next.length} ${next.length == 1 ? 'actividad' : 'actividades'}.';
    if (done > 0) {
      return DaySummary(
        title: 'Completaste todo lo de hoy',
        detail: '$done ${done == 1 ? 'actividad hecha' : 'actividades hechas'}. $tomorrowText$behind',
        tone: tone,
        free: true,
        tomorrow: next,
      );
    }
    return DaySummary(title: 'Tu día está libre', detail: '$tomorrowText$behind', tone: tone, free: true, tomorrow: next);
  }

  if (busy) {
    final hours = plannedMinutes / 60;
    final load = plannedMinutes == 0 ? '' : ', unas ${hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1)} h planificadas';
    return DaySummary(
      title: 'Hoy será un día ocupado',
      detail: '${open.length} actividades pendientes$load.$behind',
      tone: tone,
    );
  }

  final unmarked = passed.isEmpty
      ? ''
      : passed.length == 1
      ? ' «${passed.single.title}» (${_time(passed.single.scheduledStart!, clock)}) ya pasó y sigue sin marcar.'
      : ' ${passed.length} actividades ya pasaron y siguen sin marcar.';

  // Lo que está ocurriendo ahora y lo que viene después.
  final running = timed.where((task) => !task.scheduledStart!.isAfter(now) && _endOf(task).isAfter(now)).toList();
  final upcoming = timed.where((task) => task.scheduledStart!.isAfter(now)).toList();
  final untimed = open.where((task) => task.scheduledStart == null).toList();

  if (running.isNotEmpty) {
    final current = running.first;
    final end = current.scheduledEnd;
    final then = upcoming.isEmpty ? '' : ' Después: «${upcoming.first.title}» a las ${_time(upcoming.first.scheduledStart!, clock)}.';
    return DaySummary(
      title: 'Ahora: ${current.title}',
      detail: '${end == null ? 'Empezó a las ${_time(current.scheduledStart!, clock)}' : 'Hasta las ${_time(end, clock)}'}.$then$unmarked$behind',
      tone: tone,
    );
  }
  if (upcoming.isNotEmpty) {
    final next = upcoming.first;
    final more = upcoming.length - 1 + untimed.length;
    return DaySummary(
      title: 'Lo próximo: ${next.title}',
      detail: 'A las ${_time(next.scheduledStart!, clock)}${more > 0 ? ' · y $more más hoy' : ''}.$unmarked$behind',
      tone: tone,
    );
  }
  if (untimed.isNotEmpty) {
    final more = untimed.length - 1;
    return DaySummary(
      title: 'Lo próximo: ${untimed.first.title}',
      detail: 'Sin hora fija${more > 0 ? ' · y $more más hoy' : ''}.$unmarked$behind',
      tone: tone,
    );
  }
  // Solo queda lo que ya pasó sin marcar.
  return DaySummary(
    title: 'Ya pasó todo lo de hoy',
    detail: passed.length == 1
        ? '«${passed.single.title}» (${_time(passed.single.scheduledStart!, clock)}) sigue sin marcar. ¿La completaste?$behind'
        : '${passed.length} actividades siguen sin marcar. Márcalas o reprográmalas.$behind',
    tone: tone,
  );
}

/// Fin de una actividad con hora; sin duración se le da una hora de margen
/// antes de considerarla pasada.
DateTime _endOf(Task task) => task.scheduledEnd ?? task.scheduledStart!.add(const Duration(hours: 1));
