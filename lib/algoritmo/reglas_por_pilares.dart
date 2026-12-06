// Qué hace: Reglas de la propuesta de diseño con la nota por pilares: el espacio
//   que quedó libre (P3, P3b), poca energía (EN1) y la mejor hora (AV4).
// Usado por: comun/navegacion/flujos.dart, estado/controlador_de_la_app.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart
// Depende de: algoritmo/espacios_libres.dart, algoritmo/recomendar_lugar.dart,
//   modelos/actividad.dart, modelos/estado_de_energia.dart, modelos/perfil.dart,
//   servicios/formato_de_hora.dart
// Notas: Dart puro. Nunca mueve nada: la persona confirma.
import '../modelos/estado_de_energia.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../servicios/formato_de_hora.dart';
import 'espacios_libres.dart';
import 'recomendar_lugar.dart';

/// Una tarea que podría ocupar el espacio que quedó libre (P3).
class FreedOption {
  const FreedOption({required this.task, required this.score, required this.minutes, this.current});

  final Task task;

  /// La nota de hacerla en el espacio libre.
  final PillarScore score;

  /// Lo que ocupa (su duración o la nominal).
  final int minutes;

  /// La nota donde está ahora, si tiene hora.
  final PillarScore? current;
}

/// P3 y P3b: qué hacer con el espacio que quedó libre al reprogramar.
class FreedSlotOffer {
  const FreedSlotOffer({required this.slot, required this.options, required this.anyOf, this.both});

  final AvailableSlot slot;

  /// Las que caben, de mayor a menor nota (máximo 3).
  final List<FreedOption> options;

  /// P3b: las dos primeras están a menos de 1 punto: «cualquiera de estas».
  final bool anyOf;

  /// P3b: las dos primeras caben juntas.
  final (FreedOption, FreedOption)? both;

  FreedOption get best => options.first;
}

/// EN1: qué hacer con una actividad de hoy cuando la energía está baja.
class EnergyDecision {
  const EnergyDecision({required this.task, required this.reason, this.moveTo, this.moveScore, this.stayScore});

  final Task task;

  /// Por qué, con la regla y las notas (nunca con el título).
  final String reason;

  /// Dónde moverla; `null` es «hazla hoy».
  final Placement? moveTo;
  final double? moveScore;
  final double? stayScore;

  bool get today => moveTo == null;
}

/// Las reglas de la propuesta de diseño que comparan lugares con la nota de 0 a 10.
extension PillarRules on PlacementAdvisor {
  static int minutesOf(Task task) => task.hasKnownDuration ? task.durationMinutes! : PlacementAdvisor.nominalMinutes;

  /// P3 y P3b. Tareas que caben en [freed]: sin hora, o con hora más tarde en
  /// los próximos 7 días y que ganan al adelantarse. Si una es 1 punto mejor,
  /// se recomienda; si no, «cualquiera de estas», y «las dos» si caben juntas.
  FreedSlotOffer? freedSlotOffer({
    required AvailableSlot freed,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
    double todayStart = 100,
    double todaySpent = 0,
  }) {
    if (!freed.end.isAfter(now)) return null;
    final start = freed.start.isBefore(now) ? _roundUp(now) : freed.start;
    final room = freed.end.difference(start).inMinutes;
    if (room < 10) return null;
    final horizon = DateTime(now.year, now.month, now.day + 7);
    final all = agenda.toList();
    final options = <FreedOption>[];
    for (final task in all) {
      if (task.isEvent || task.isNote || !task.isActive || task.isCompleted || task.isFixed) continue;
      final current = task.scheduledStart;
      if (current != null && !current.isAfter(freed.end)) continue;
      final date = task.scheduledDate;
      if (date != null && date.isAfter(horizon)) continue;
      final minutes = minutesOf(task);
      if (minutes > room) continue;
      final here = checkTime(task: task, start: start, agenda: all, profile: profile, now: now, energyState: energyState, todayStart: todayStart, todaySpent: todaySpent);
      if (!here.free || here.pillars == null) continue;
      PillarScore? there;
      if (current != null) {
        there = checkTime(task: task, start: current, agenda: all, profile: profile, now: now, energyState: energyState, todayStart: todayStart, todaySpent: todaySpent).pillars;
        // Solo se adelanta lo que gana (o queda igual) al moverse.
        if (there != null && here.pillars!.total < there.total) continue;
      }
      options.add(FreedOption(task: task, score: here.pillars!, minutes: minutes, current: there));
    }
    if (options.isEmpty) return null;
    options.sort((a, b) => b.score.total.compareTo(a.score.total));
    final shown = options.take(3).toList();
    final anyOf = shown.length > 1 && shown[0].score.total - shown[1].score.total < kRecommendGap;
    final both = anyOf && shown[0].minutes + shown[1].minutes <= room ? (shown[0], shown[1]) : null;
    return FreedSlotOffer(slot: AvailableSlot(start: start, end: freed.end), options: shown, anyOf: anyOf, both: both);
  }

  /// EN1: con poca energía, para cada actividad que queda hoy:
  /// - hoy, si vence hoy o mañana, o si es alta y no hay un lugar mejor antes
  ///   de su límite;
  /// - moverla, si es baja o media y hay un lugar al menos 1 punto mejor en
  ///   los próximos 3 días.
  List<EnergyDecision> lowEnergyPlan({
    required List<Task> pending,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
    double todayStart = 100,
    double todaySpent = 0,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final all = agenda.toList();
    final decisions = <EnergyDecision>[];
    for (final task in pending) {
      if (task.isCompleted || !task.isActive || task.isNote) continue;
      if (task.isEvent && task.isFixed) continue;
      final deadline = task.deadline;
      final dueDay = deadline == null ? null : DateTime(deadline.year, deadline.month, deadline.day);
      if (dueDay != null && !dueDay.isAfter(today.add(const Duration(days: 1)))) {
        decisions.add(EnergyDecision(task: task, reason: 'Vence ${dueDay == today ? 'hoy' : 'mañana'}: conviene hacerla hoy.'));
        continue;
      }
      // Lo que vale hacerla hoy donde está (o en el mejor hueco de hoy).
      double? stay;
      final start = task.scheduledStart;
      if (start != null) {
        stay = checkTime(task: task, start: start, agenda: all, profile: profile, now: now, energyState: energyState, todayStart: todayStart, todaySpent: todaySpent).pillars?.total;
      } else {
        final todayBest = placementsFor(task: task, days: [today], agenda: all, profile: profile, now: now, energyState: energyState, limit: 1, todayStart: todayStart, todaySpent: todaySpent);
        stay = todayBest.isEmpty ? null : todayBest.first.score;
      }
      var days = [for (var i = 1; i <= 3; i++) today.add(Duration(days: i))];
      if (dueDay != null) days = days.where((d) => d.isBefore(dueDay)).toList();
      final later = days.isEmpty
          ? const <Placement>[]
          : placementsFor(task: task, days: days, agenda: all, profile: profile, now: now, energyState: energyState, limit: 1, todayStart: todayStart, todaySpent: todaySpent);
      final best = later.isEmpty ? null : later.first;
      final high = (task.importance ?? 2) >= 3;
      final stayText = stay == null ? 'hoy no le queda un buen lugar' : '${start == null ? 'hoy' : 'hoy a las ${TimeFormat.clock(start)}'}, ${formatScore(stay)}';
      if (high) {
        final better = best != null && (stay == null || best.score - stay >= kRecommendGap);
        decisions.add(
          better
              ? EnergyDecision(
                  task: task,
                  moveTo: best,
                  moveScore: best.score,
                  stayScore: stay,
                  reason: 'Es alta, pero ${_when(best, today)} tiene ${formatScore(best.score)} y $stayText.',
                )
              : EnergyDecision(task: task, stayScore: stay, reason: 'Es alta y no hay un lugar mejor antes de su límite.'),
        );
        continue;
      }
      if (best != null && (stay == null || best.score - stay >= kRecommendGap)) {
        decisions.add(
          EnergyDecision(
            task: task,
            moveTo: best,
            moveScore: best.score,
            stayScore: stay,
            reason: 'Es ${(task.importance ?? 2) <= 1 ? 'baja' : 'media'} y no vence pronto. ${_capitalize(_when(best, today))} tiene ${formatScore(best.score)}; $stayText.',
          ),
        );
      } else {
        decisions.add(EnergyDecision(task: task, stayScore: stay, reason: 'En los próximos 3 días no hay un lugar 1 punto mejor.'));
      }
    }
    return decisions;
  }

  /// AV4: un lugar ese mismo día al menos 1 punto mejor que la hora elegida.
  Placement? betterPlace({
    required Task task,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
    double todayStart = 100,
    double todaySpent = 0,
  }) {
    final start = task.scheduledStart;
    if (start == null || task.isEvent || task.isFixed || !start.isAfter(now)) return null;
    return checkTime(task: task, start: start, agenda: agenda, profile: profile, now: now, energyState: energyState, todayStart: todayStart, todaySpent: todaySpent).better;
  }

  static DateTime _roundUp(DateTime at) {
    final minutes = (at.minute + 4) ~/ 5 * 5;
    return DateTime(at.year, at.month, at.day, at.hour).add(Duration(minutes: minutes));
  }

  static String _when(Placement place, DateTime today) {
    final diff = DateTime(place.day.year, place.day.month, place.day.day).difference(today).inDays;
    final day = diff == 1 ? 'mañana' : 'el ${const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'][place.day.weekday - 1]}';
    return '$day a las ${TimeFormat.clock(place.gap.start)}';
  }

  static String _capitalize(String text) => text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
}
