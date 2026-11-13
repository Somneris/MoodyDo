// Qué hace: El algoritmo como secretaria: revisa si un horario está libre (cruces,
//   rutina, sueño, vecinos) y, cuando hay que elegir, recomienda dónde: día,
//   jornada y antes o después de qué; la hora la elige la persona.
// Usado por: state/app_controller.dart, widgets/plan_conversation.dart
// Depende de: algorithm/available_slot_generator.dart,
//   algorithm/category_memory.dart, algorithm/plan_explainer.dart,
//   algorithm/slot_scorer.dart, models/energy_state.dart, models/task.dart,
//   models/user_profile.dart, services/time_format.dart
// Notas: Dart puro. Puntúa huecos libres por jornada, no inicios de 15 en 15
//   minutos.
import 'available_slot_generator.dart';
import 'category_memory.dart';
import 'plan_explainer.dart';
import 'slot_scorer.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/time_format.dart';

/// Jornadas del día. Se ajustan a las horas despierto de cada persona.
enum DayPart {
  morning('Mañana', 'en la mañana'),
  afternoon('Tarde', 'en la tarde'),
  night('Noche', 'en la noche');

  const DayPart(this.label, this.phrase);

  final String label;
  final String phrase;
}

/// Una jornada concreta de un día: de dónde a dónde (ya recortada a «ahora»).
class DayPartWindow {
  const DayPartWindow(this.part, this.start, this.end);

  final DayPart part;
  final DateTime start;
  final DateTime end;

  /// «Ahora–18:00» si ya empezó; «18:00–23:00» si no.
  String rangeLabel(DateTime now) =>
      '${!start.isAfter(now) ? 'Ahora' : TimeFormat.clock(start)}–${TimeFormat.clock(end)}';
}

/// Dónde ubicar una actividad: un día, una jornada, un hueco libre y su
/// posición respecto de lo que ya hay. No es una hora exacta: la hora la
/// elige la persona dentro del hueco.
class Placement {
  const Placement({
    required this.day,
    required this.part,
    required this.gap,
    required this.explanation,
    this.before,
    this.after,
  });

  final DateTime day;
  final DayPart part;
  final AvailableSlot gap;
  final Task? before;
  final Task? after;
  final SlotExplanation explanation;

  double get score => explanation.score;

  /// «antes de Gimnasio», «entre Clase y Gimnasio», «después de Clase» o
  /// «con la jornada libre».
  String get position {
    if (before != null && after != null) return 'entre «${before!.title}» y «${after!.title}»';
    if (after != null) return 'antes de «${after!.title}»';
    if (before != null) return 'después de «${before!.title}»';
    return 'con la jornada libre';
  }

  /// «El martes 10, en la tarde (15:00–17:30), antes de «Gimnasio»».
  String describe(DateTime today) {
    final dayLabel = _dayPhrase(day, today);
    return '$dayLabel, ${part.phrase} (${TimeFormat.clock(gap.start)}–${TimeFormat.clock(gap.end)}), $position';
  }
}

/// Resultado de revisar un horario concreto (un evento con inicio y fin, o
/// una tarea a una hora).
class TimeCheck {
  const TimeCheck({
    required this.start,
    required this.end,
    this.conflicts = const [],
    this.routine,
    this.asleep = false,
    this.before,
    this.after,
    this.explanation,
    this.better,
  });

  final DateTime start;
  final DateTime end;

  /// Actividades que se cruzan con ese horario.
  final List<Task> conflicts;

  /// Rutina con la que coincide, si hay.
  final String? routine;
  final bool asleep;

  /// Lo que hay antes y después ese mismo día.
  final Task? before;
  final Task? after;

  /// Por qué es (o no) un buen momento.
  final SlotExplanation? explanation;

  /// Una ubicación claramente mejor el mismo día, si la hay.
  final Placement? better;

  bool get free => conflicts.isEmpty && routine == null && !asleep;
}

/// El algoritmo como una secretaria: revisa la agenda, dice si un horario
/// está libre y, cuando hay que elegir, recomienda **dónde** (día, jornada y
/// antes o después de qué) en lugar de una hora exacta.
///
/// Orden de los pilares: disponibilidad → importancia → días permitidos →
/// jornada pedida → franjas productivas y energía → contexto vecino → carga
/// del día y del siguiente → historial. Los cuatro últimos viven en el
/// puntaje y en [PlanExplainer]; los primeros, en qué huecos se consideran.
class PlacementAdvisor {
  PlacementAdvisor({AvailableSlotGenerator? slotGenerator, SlotScorer? scorer})
    : slotGenerator = slotGenerator ?? const AvailableSlotGenerator(),
      scorer = scorer ?? SlotScorer();

  final AvailableSlotGenerator slotGenerator;
  final SlotScorer scorer;
  final PlanExplainer explainer = const PlanExplainer();

  /// Fin de la mañana y de la tarde.
  static const noonMinute = 12 * 60;
  static const eveningMinute = 18 * 60;

  /// Hueco mínimo que vale la pena proponer.
  static const minimumGapMinutes = 15;

  /// Tamaño con que se busca un hueco para una tarea sin duración.
  static const nominalMinutes = 30;

  /// Diferencia de puntaje a partir de la cual se recomienda otra opción.
  static const recommendGap = PlanExplainer.noticeableGap;

  /// Horas despierto de un día, en minutos.
  static (int, int) awake(UserProfile profile) {
    final sleep = profile.sleepWindow;
    if (sleep == null) return (UserProfile.defaultAwakeStart, UserProfile.defaultAwakeEnd);
    final wake = sleep.wakeMinute;
    final bed = sleep.bedMinute <= wake ? 24 * 60 : sleep.bedMinute;
    return (wake, bed);
  }

  /// Las jornadas que quedan de [day]; las que ya pasaron no se ofrecen.
  List<DayPartWindow> dayParts(DateTime day, UserProfile profile, DateTime now) {
    final (wake, bed) = awake(profile);
    final midnight = DateTime(day.year, day.month, day.day);
    DateTime at(int minutes) => midnight.add(Duration(minutes: minutes));
    final bounds = [
      (DayPart.morning, wake, noonMinute),
      (DayPart.afternoon, noonMinute, eveningMinute),
      (DayPart.night, eveningMinute, bed),
    ];
    final result = <DayPartWindow>[];
    for (final (part, from, to) in bounds) {
      if (to - from < minimumGapMinutes) continue;
      var start = at(from);
      final end = at(to);
      if (start.isBefore(now)) start = now;
      if (end.difference(start).inMinutes < minimumGapMinutes) continue;
      result.add(DayPartWindow(part, start, end));
    }
    return result;
  }

  Task _sized(Task task, UserProfile profile) => task.hasKnownDuration
      ? task
      : task.copyWith(durationMinutes: CategoryMemory(profile).suggestedDuration(task.category) ?? nominalMinutes);

  /// Ubicaciones para [task] en los [days] dados (y, si se pide, solo en una
  /// jornada). Máximo [limit]. Si hay un solo día, todas son de ese día; si
  /// hay varios, se reparten entre días y jornadas.
  List<Placement> placementsFor({
    required Task task,
    required List<DateTime> days,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    DayPart? part,
    EnergyState? energyState,
    int limit = 3,
  }) {
    final sized = _sized(task, profile).withoutSchedule();
    final minutes = sized.durationMinutes!;
    final others = agenda.where((other) => other.id != task.id && other.isActive && !other.isNote).toList();
    final free = slotGenerator.generate(task: sized, profile: profile, agenda: others, now: now);
    final candidates = <Placement>[];
    for (final day in days) {
      for (final window in dayParts(day, profile, now)) {
        if (part != null && window.part != part) continue;
        for (final slot in free) {
          final start = slot.start.isAfter(window.start) ? slot.start : window.start;
          final end = slot.end.isBefore(window.end) ? slot.end : window.end;
          if (end.difference(start).inMinutes < minutes || end.difference(start).inMinutes < minimumGapMinutes) continue;
          candidates.add(_placement(sized, day, window.part, AvailableSlot(start: start, end: end), others, profile, now, energyState, minutes));
        }
      }
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));
    final multiDay = days.length > 1;
    final picked = <Placement>[];
    for (final candidate in candidates) {
      if (picked.length == limit) break;
      // Con varios días, no dos opciones de la misma jornada del mismo día.
      if (multiDay && picked.any((p) => _sameDay(p.day, candidate.day) && p.part == candidate.part)) continue;
      picked.add(candidate);
    }
    return picked;
  }

  Placement _placement(Task task, DateTime day, DayPart part, AvailableSlot gap, List<Task> others, UserProfile profile, DateTime now, EnergyState? energyState, int minutes) {
    // Se evalúa en el centro del hueco: así cuenta la energía de ese momento.
    final room = gap.availableMinutes - minutes;
    final start = gap.start.add(Duration(minutes: room ~/ 2 ~/ 5 * 5));
    final slot = AvailableSlot(start: start, end: start.add(Duration(minutes: minutes)));
    final breakdown = scorer.score(task: task, slot: slot, profile: profile, agenda: others, now: now, energyState: energyState);
    final explanation = explainer.explain(task: task, slot: slot, breakdown: breakdown, agenda: others, profile: profile, now: now);
    final sameDay = others.where((other) => other.scheduledStart != null && other.scheduledEnd != null && _sameDay(other.scheduledStart!, day)).toList();
    Task? before;
    Task? after;
    for (final other in sameDay) {
      if (!other.scheduledEnd!.isAfter(gap.start) && gap.start.difference(other.scheduledEnd!).inMinutes <= 30) {
        if (before == null || other.scheduledEnd!.isAfter(before.scheduledEnd!)) before = other;
      }
      if (!other.scheduledStart!.isBefore(gap.end) && other.scheduledStart!.difference(gap.end).inMinutes <= 30) {
        if (after == null || other.scheduledStart!.isBefore(after.scheduledStart!)) after = other;
      }
    }
    return Placement(day: DateTime(day.year, day.month, day.day), part: part, gap: gap, before: before, after: after, explanation: explanation);
  }

  /// Revisa un horario concreto: qué se cruza, si es sueño o rutina, qué hay
  /// alrededor y, si la actividad es importante, si hay algo claramente mejor
  /// ese mismo día.
  TimeCheck checkTime({
    required Task task,
    required DateTime start,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final sized = _sized(task, profile);
    final minutes = sized.durationMinutes!;
    final end = start.add(Duration(minutes: minutes));
    final others = agenda.where((other) => other.id != task.id && other.isActive && !other.isNote).toList();
    final conflicts = others.where((other) {
      final otherStart = other.scheduledStart;
      if (otherStart == null || other.allDay) return false;
      final otherEnd = other.scheduledEnd;
      // Una tarea sin duración es un momento: se cruza si cae dentro.
      if (otherEnd == null || !other.hasKnownDuration) return !otherStart.isBefore(start) && otherStart.isBefore(end);
      return otherStart.isBefore(end) && start.isBefore(otherEnd);
    }).toList()
      ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    final routine = _routineAt(profile, start, end);
    final asleep = _asleep(profile, start, end);
    final slot = AvailableSlot(start: start, end: end);
    final scoring = sized.withoutSchedule().copyWith(preferredStartAt: start);
    final breakdown = scorer.score(task: scoring, slot: slot, profile: profile, agenda: others, now: now, energyState: energyState);
    final explanation = explainer.explain(task: scoring, slot: slot, breakdown: breakdown, agenda: others, profile: profile, now: now, requested: start);
    Placement? better;
    if (task.importance == 3 && !task.isEvent) {
      final day = DateTime(start.year, start.month, start.day);
      final options = placementsFor(task: task, days: [day], agenda: agenda, profile: profile, now: now, energyState: energyState, limit: 1);
      if (options.isNotEmpty && options.first.score - breakdown.score >= recommendGap && !(start.isAfter(options.first.gap.start) && start.isBefore(options.first.gap.end))) {
        better = options.first;
      }
    }
    return TimeCheck(
      start: start,
      end: end,
      conflicts: conflicts,
      routine: routine,
      asleep: asleep,
      before: explanation.before,
      after: explanation.after,
      explanation: explanation,
      better: better,
    );
  }

  /// Cómo está un día, en una frase («El martes tienes 3 actividades…»).
  String describeDay(DateTime day, Iterable<Task> agenda, DateTime now, {String? exceptId}) {
    final items = agenda.where((t) => t.id != exceptId && t.isActive && !t.isNote && t.scheduledDate != null && _sameDay(t.scheduledDate!, day)).toList()
      ..sort((a, b) => (a.scheduledStart ?? a.scheduledDate!).compareTo(b.scheduledStart ?? b.scheduledDate!));
    final label = _dayPhrase(day, DateTime(now.year, now.month, now.day));
    if (items.isEmpty) return '$label lo tienes libre.';
    if (items.length == 1) return '$label solo tienes «${items.single.title}».';
    return '$label tienes ${items.length} actividades: ${items.take(3).map((t) => '«${t.title}»').join(', ')}${items.length > 3 ? '…' : ''}.';
  }

  static String? _routineAt(UserProfile profile, DateTime start, DateTime end) {
    final weekday = Weekday.values[start.weekday - 1];
    final from = start.hour * 60 + start.minute;
    final to = from + end.difference(start).inMinutes;
    for (final routine in profile.fixedRoutines) {
      final range = routine.timeRange;
      if (!range.weekdays.contains(weekday)) continue;
      if (range.startMinuteOfDay < to && from < range.endMinuteOfDay) return routine.name;
    }
    return null;
  }

  static bool _asleep(UserProfile profile, DateTime start, DateTime end) {
    final (wake, bed) = awake(profile);
    final from = start.hour * 60 + start.minute;
    final to = from + end.difference(start).inMinutes;
    // Fuera de las horas despierto: antes de levantarse o después de acostarse.
    return from < wake || to > bed;
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

String _dayPhrase(DateTime day, DateTime today) {
  const names = ['El lunes', 'El martes', 'El miércoles', 'El jueves', 'El viernes', 'El sábado', 'El domingo'];
  final diff = DateTime(day.year, day.month, day.day).difference(today).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Mañana';
  return '${names[day.weekday - 1]} ${day.day}';
}

/// Criterios del puntaje que valen lo mismo en todas las opciones: no
/// deciden y se muestran juntos en una línea.
List<String> sameCriteria(List<SlotScoreBreakdown> scores, {double tolerance = 3}) {
  if (scores.length < 2) return const [];
  final rows = <String, List<double>>{
    'Prioridad': [for (final s in scores) s.priority],
    'Satisfacción': [for (final s in scores) s.satisfaction],
    'Urgencia': [for (final s in scores) s.urgency],
    'Energía': [for (final s in scores) s.energyCompatibility],
    'Hora deseada': [for (final s in scores) s.temporalIntent],
    'Preferencias': [for (final s in scores) s.preferences],
    'Equilibrio': [for (final s in scores) s.categoryBalance],
  };
  return [
    for (final entry in rows.entries)
      if (entry.value.reduce((a, b) => a > b ? a : b) - entry.value.reduce((a, b) => a < b ? a : b) < tolerance) entry.key,
  ];
}
