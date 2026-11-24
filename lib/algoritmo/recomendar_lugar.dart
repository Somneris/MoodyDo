// Qué hace: El algoritmo como secretaria: revisa si un horario está libre (cruces,
//   rutina, sueño, vecinos) y, cuando hay que elegir, recomienda dónde: día,
//   jornada y antes o después de qué; la hora la elige la persona.
// Usado por: algoritmo/reglas_por_pilares.dart, estado/controlador_de_la_app.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart
// Depende de: algoritmo/curva_de_energia.dart, algoritmo/espacios_libres.dart,
//   algoritmo/explicar_recomendacion.dart, algoritmo/memoria_por_categoria.dart,
//   algoritmo/nota_de_un_horario.dart, algoritmo/nota_por_pilares.dart,
//   modelos/actividad.dart, modelos/estado_de_energia.dart, modelos/perfil.dart,
//   servicios/formato_de_hora.dart
// Notas: Dart puro. Puntúa huecos libres por jornada, no inicios de 15 en 15
//   minutos.
import 'espacios_libres.dart';
import 'memoria_por_categoria.dart';
import 'explicar_recomendacion.dart';
import 'curva_de_energia.dart';
import 'nota_por_pilares.dart';
import 'nota_de_un_horario.dart';

export 'nota_por_pilares.dart' show DayPart, PillarPoints, PillarScore, formatScore, kRecommendGap;
import '../modelos/estado_de_energia.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../servicios/formato_de_hora.dart';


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
    required this.pillars,
    this.before,
    this.after,
  });

  final DateTime day;
  final DayPart part;
  final AvailableSlot gap;
  final Task? before;
  final Task? after;
  final SlotExplanation explanation;

  /// La nota de 0 a 10, pilar por pilar.
  final PillarScore pillars;

  /// La nota de 0 a 10 con un decimal.
  double get score => pillars.total;

  /// Hora que Moody sugiere dentro del hueco: el inicio, o justo antes de lo
  /// que viene después si lo de antes es exigente.
  DateTime suggestedStart(int minutes) => gap.start;

  /// «antes de Gimnasio», «entre Clase y Gimnasio», «después de Clase» o
  /// «con la jornada libre».
  String get position {
    if (before != null && after != null) return 'entre **${before!.title}** y **${after!.title}**';
    if (after != null) return 'antes de **${after!.title}**';
    if (before != null) return 'después de **${before!.title}**';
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
    this.pillars,
    this.best,
  });

  /// La nota de 0 a 10 de esta hora, pilar por pilar.
  final PillarScore? pillars;

  /// El mejor lugar de ese día, para comparar («tu hora 5,2 · la mía 8,1»).
  final Placement? best;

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

/// Las salidas de un cruce.
enum ConflictChoice { otherMoment, moveOther, both, keepAnyway }

/// La salida recomendada en un cruce, la regla que se cumplió y por qué.
class ConflictAdvice {
  const ConflictAdvice(this.choice, this.rule, this.reason);

  final ConflictChoice choice;
  final int rule;
  final String reason;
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

  /// Diferencia de nota (de 0 a 10) a partir de la cual se recomienda otra
  /// opción: 1 punto.
  static const recommendGap = kRecommendGap;

  final PillarScorer pillarScorer = const PillarScorer();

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
    DayPart? requested,
    double todayStart = 100,
    double todaySpent = 0,
  }) {
    final sized = _sized(task, profile).withoutSchedule();
    final minutes = sized.durationMinutes!;
    final all = agenda.toList();
    final others = all.where((other) => other.id != task.id && other.isActive && !other.isNote).toList();
    final free = slotGenerator.generate(task: sized, profile: profile, agenda: others, now: now);
    final gaps = <(DateTime, DayPart, AvailableSlot)>[];
    for (final day in days) {
      for (final window in dayParts(day, profile, now)) {
        if (part != null && window.part != part) continue;
        for (final slot in free) {
          final start = slot.start.isAfter(window.start) ? slot.start : window.start;
          final end = slot.end.isBefore(window.end) ? slot.end : window.end;
          if (end.difference(start).inMinutes < minutes || end.difference(start).inMinutes < minimumGapMinutes) continue;
          gaps.add((day, window.part, AvailableSlot(start: start, end: end)));
        }
      }
    }
    final earliest = gaps.isEmpty ? null : gaps.map((g) => g.$3.start).reduce((a, b) => a.isBefore(b) ? a : b);
    final candidates = [
      for (final (day, windowPart, gap) in gaps)
        _placement(sized, day, windowPart, gap, others, profile, now, energyState, minutes,
            history: all, earliest: earliest, requested: requested ?? part, todayStart: todayStart, todaySpent: todaySpent),
    ];
    // Mayor nota primero; si empatan, la más temprana.
    candidates.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.gap.start.compareTo(b.gap.start);
    });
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

  /// Lo que ya se habrá gastado ese día antes de [start]: lo real de hoy y el
  /// gasto base de lo planificado que termina antes.
  double _spentBefore(DateTime start, List<Task> others, DateTime now, double todaySpent) {
    final day = DateTime(start.year, start.month, start.day);
    final today = DateTime(now.year, now.month, now.day);
    var spent = day == today ? todaySpent : 0.0;
    for (final other in others) {
      final s = other.scheduledStart;
      final e = other.scheduledEnd;
      if (s == null || e == null || other.allDay || !_sameDay(s, day) || e.isAfter(start)) continue;
      if (day == today && !e.isAfter(now)) continue;
      spent += EnergyCurve.baseSpend(other);
    }
    return spent;
  }

  PillarScore _pillars(Task task, DateTime start, DateTime end, List<Task> others, UserProfile profile, DateTime now,
      {required List<Task> history, DateTime? earliest, DayPart? requested, double todayStart = 100, double todaySpent = 0}) {
    final today = DateTime(now.year, now.month, now.day);
    final isToday = DateTime(start.year, start.month, start.day) == today;
    return pillarScorer.score(
      task: task,
      start: start,
      end: end,
      now: now,
      profile: profile,
      agenda: others,
      history: history,
      earliest: earliest,
      requested: requested,
      startEnergy: isToday ? todayStart : 100,
      spentBefore: _spentBefore(start, others, now, todaySpent),
    );
  }

  Placement _placement(Task task, DateTime day, DayPart part, AvailableSlot gap, List<Task> others, UserProfile profile, DateTime now, EnergyState? energyState, int minutes,
      {required List<Task> history, DateTime? earliest, DayPart? requested, double todayStart = 100, double todaySpent = 0}) {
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
    final pillars = _pillars(task, gap.start, gap.start.add(Duration(minutes: minutes)), others, profile, now,
        history: history, earliest: earliest, requested: requested, todayStart: todayStart, todaySpent: todaySpent);
    return Placement(day: DateTime(day.year, day.month, day.day), part: part, gap: gap, before: before, after: after, explanation: explanation, pillars: pillars);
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
    double todayStart = 100,
    double todaySpent = 0,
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
    final all = agenda.toList();
    final pillars = _pillars(scoring, start, end, others, profile, now, history: all, todayStart: todayStart, todaySpent: todaySpent);
    Placement? better;
    Placement? best;
    if (!task.isEvent) {
      final day = DateTime(start.year, start.month, start.day);
      final options = placementsFor(task: task, days: [day], agenda: agenda, profile: profile, now: now, energyState: energyState, limit: 1, todayStart: todayStart, todaySpent: todaySpent);
      if (options.isNotEmpty) best = options.first;
      // Se recomienda otra hora solo si es al menos 1 punto mejor.
      if (best != null && best.score - pillars.total >= recommendGap && !(!start.isBefore(best.gap.start) && start.isBefore(best.gap.end))) {
        better = best;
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
      pillars: pillars,
      best: best,
    );
  }

  /// Qué recomendar cuando una hora choca con algo. Se revisan cinco reglas
  /// en orden y gana la primera que se cumpla:
  /// 1. lo otro es fijo (evento fijo o rutina) y ese día hay otro hueco: otro
  ///    momento;
  /// 2. lo otro es una tarea flexible, de igual o menor importancia, con otro
  ///    buen lugar en 7 días: moverla;
  /// 3. las dos duran 30 min o menos: las dos a la vez;
  /// 4. ese día no hay otro hueco y vence ese día: guardarla igual;
  /// 5. si no: otro momento.
  ConflictAdvice adviseConflict({
    required Task task,
    required TimeCheck check,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    double todayStart = 100,
    double todaySpent = 0,
  }) {
    final day = DateTime(check.start.year, check.start.month, check.start.day);
    final sameDay = placementsFor(task: task, days: [day], agenda: agenda, profile: profile, now: now, limit: 1, todayStart: todayStart, todaySpent: todaySpent);
    final hasGap = sameDay.isNotEmpty;
    final fixed = check.routine != null || check.conflicts.any((other) => other.isFixed);
    if (fixed && hasGap) {
      final gap = sameDay.first.gap;
      final end = TimeFormat.clock(gap.end);
      return ConflictAdvice(ConflictChoice.otherMoment, 1, 'Lo otro es fijo y ese día tienes libre de ${TimeFormat.clock(gap.start)} a $end${end.endsWith('.') ? '' : '.'}');
    }
    if (check.routine == null && check.conflicts.length == 1) {
      final other = check.conflicts.single;
      if (!other.isFixed && !other.isEvent && (other.importance ?? 2) <= (task.importance ?? 2)) {
        final today = DateTime(now.year, now.month, now.day);
        final days = [for (var i = 0; i < 7; i++) DateTime(today.year, today.month, today.day + i)];
        final spots = placementsFor(task: other, days: days, agenda: agenda, profile: profile, now: now, limit: 1, todayStart: todayStart, todaySpent: todaySpent);
        if (spots.isNotEmpty) {
          return ConflictAdvice(ConflictChoice.moveOther, 2, '**${other.title}** es flexible, no es más importante y tiene otro buen lugar.');
        }
      }
    }
    bool short(Task t) => t.hasKnownDuration && t.durationMinutes! <= 30;
    if (check.routine == null && check.conflicts.isNotEmpty && short(task) && check.conflicts.every(short)) {
      return const ConflictAdvice(ConflictChoice.both, 3, 'Las dos duran 30 min o menos: se pueden hacer a la vez.');
    }
    final deadline = task.deadline;
    final due = deadline != null && _sameDay(deadline, day);
    if (!hasGap && due) {
      return const ConflictAdvice(ConflictChoice.keepAnyway, 4, 'Ese día no queda otro hueco y vence ese día.');
    }
    return const ConflictAdvice(ConflictChoice.otherMoment, 5, 'Buscar otro momento no cambia nada de lo que ya tienes.');
  }

  /// Cómo está un día, en una frase («El martes tienes 3 actividades…»).
  String describeDay(DateTime day, Iterable<Task> agenda, DateTime now, {String? exceptId}) {
    final items = agenda.where((t) => t.id != exceptId && t.isActive && !t.isNote && t.scheduledDate != null && _sameDay(t.scheduledDate!, day)).toList()
      ..sort((a, b) => (a.scheduledStart ?? a.scheduledDate!).compareTo(b.scheduledStart ?? b.scheduledDate!));
    final label = _dayPhrase(day, DateTime(now.year, now.month, now.day));
    if (items.isEmpty) return '$label lo tienes libre.';
    if (items.length == 1) return '$label solo tienes ${items.single.title}.';
    return '$label tienes ${items.length} actividades: ${items.take(3).map((t) => '${t.title}').join(', ')}${items.length > 3 ? '…' : ''}.';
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
