// Qué hace: Explica cada horario con datos reales: lo que hay antes y después, la
//   energía proyectada, la franja productiva, el historial de la categoría, la
//   carga del día y del siguiente, el límite y el equilibrio; y en qué pierde una
//   opción frente a la mejor.
// Usado por: algoritmo/recomendar_al_planificar.dart,
//   algoritmo/recomendar_lugar.dart,
//   pantallas/como_funciona/componentes/demostraciones_del_recorrido.dart
// Depende de: algoritmo/espacios_libres.dart, algoritmo/memoria_por_categoria.dart,
//   algoritmo/nota_de_un_horario.dart, modelos/actividad.dart, modelos/perfil.dart,
//   servicios/formato_de_hora.dart
// Notas: Dart puro. No decide nada: traduce a palabras lo que el puntaje ya
//   calculó.
import 'espacios_libres.dart';
import 'memoria_por_categoria.dart';
import 'nota_de_un_horario.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../servicios/formato_de_hora.dart';

/// Tipo de hecho que respalda (o pone en duda) un horario.
enum FactKind { requested, before, after, importantFirst, energy, period, history, reschedules, dayLoad, tomorrow, deadline, balance }

/// Si el hecho juega a favor, en contra o solo informa.
enum FactTone { positive, neutral, negative }

/// Un hecho concreto y comprobable sobre un horario: sale de la agenda, del
/// perfil o del historial, nunca de una suposición.
class ExplanationFact {
  const ExplanationFact({
    required this.kind,
    required this.tone,
    required this.text,
    required this.short,
    required this.weight,
  });

  final FactKind kind;
  final FactTone tone;

  /// Frase completa para el detalle («Antes tienes “Parcial” de 8:00 a 10:00»).
  final String text;

  /// Versión corta para el resumen («antes no tienes nada exigente»).
  final String short;

  /// Peso para ordenar: los más decisivos primero.
  final double weight;
}

/// Lo que se le muestra a la persona sobre un horario: un resumen, los hechos
/// que lo respaldan, el puntaje con sus partes y, si no es la mejor opción, en
/// qué pierde frente a ella.
class SlotExplanation {
  const SlotExplanation({
    required this.summary,
    required this.facts,
    required this.breakdown,
    this.before,
    this.after,
    this.tomorrowCount = 0,
    this.comparison = const [],
  });

  final String summary;
  final List<ExplanationFact> facts;
  final SlotScoreBreakdown breakdown;

  /// Actividades reales justo antes y después, para la línea animada.
  final Task? before;
  final Task? after;

  /// Actividades del día siguiente, si cuentan para la explicación.
  final int tomorrowCount;

  /// Motivos concretos por los que esta opción queda por debajo de la mejor.
  final List<String> comparison;

  double get score => breakdown.score;

  /// La explicación dice algo de orden (antes o después de otra cosa, o
  /// adelantarse a un día cargado): se puede contar con la línea animada.
  bool get tellsOrder => facts.any(
    (fact) =>
        fact.tone != FactTone.neutral &&
        (fact.kind == FactKind.importantFirst ||
            fact.kind == FactKind.tomorrow ||
            fact.kind == FactKind.before ||
            fact.kind == FactKind.after),
  );

  SlotExplanation withComparison(List<String> reasons) => SlotExplanation(
    summary: summary,
    facts: facts,
    breakdown: breakdown,
    before: before,
    after: after,
    tomorrowCount: tomorrowCount,
    comparison: reasons,
  );
}

/// Convierte el puntaje de un horario en palabras con datos reales. No decide
/// nada: explica lo que el algoritmo ya calculó y el contexto de la agenda.
class PlanExplainer {
  const PlanExplainer();

  /// Diferencia de puntaje a partir de la cual se avisa que hay algo mejor.
  static const noticeableGap = 10.0;

  /// Ventana en la que una actividad cuenta como «justo antes» o «después».
  static const neighbourWindow = Duration(hours: 3);

  /// Actividades o minutos a partir de los que un día se considera cargado.
  static const busyCount = 5;
  static const busyMinutes = 360;

  /// Muestras mínimas por franja para hablar del historial.
  static const minPeriodSamples = 3;

  static bool isDemanding(Task task) =>
      (task.complexity ?? 0) >= 4 || (task.satisfaction != null && task.satisfaction! <= 2) || task.importance == 3;

  SlotExplanation explain({
    required Task task,
    required AvailableSlot slot,
    required SlotScoreBreakdown breakdown,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    DateTime? requested,
  }) {
    final facts = <ExplanationFact>[];
    final others = agenda.where((other) => other.id != task.id && other.isActive && !other.isNote).toList();
    final category = task.category ?? 'esta categoría';

    // 1. La hora pedida.
    if (requested != null) {
      final gap = slot.start.difference(requested).inMinutes.abs();
      if (gap == 0) {
        facts.add(const ExplanationFact(
          kind: FactKind.requested,
          tone: FactTone.positive,
          text: 'Es la hora que me dijiste.',
          short: 'es la hora que pediste',
          weight: 9,
        ));
      } else {
        final sameDay = _sameDay(slot.start, requested);
        facts.add(ExplanationFact(
          kind: FactKind.requested,
          tone: FactTone.neutral,
          text: sameDay
              ? 'Queda a ${_span(gap)} de la hora que pediste.'
              : 'Es otro día, no el que pediste (${TimeFormat.clock(requested)}).',
          short: sameDay ? 'queda cerca de la hora que pediste' : 'es otro día',
          weight: 3,
        ));
      }
    }

    // 2. Lo que hay antes y después, el mismo día.
    final timed = others.where((other) => other.scheduledStart != null && other.scheduledEnd != null && _sameDay(other.scheduledStart!, slot.start)).toList()
      ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    Task? before;
    Task? after;
    for (final other in timed) {
      if (!other.scheduledEnd!.isAfter(slot.start) && slot.start.difference(other.scheduledEnd!) <= neighbourWindow) before = other;
      if (after == null && !other.scheduledStart!.isBefore(slot.end) && other.scheduledStart!.difference(slot.end) <= neighbourWindow) after = other;
    }
    final valued = task.importance == 3 || (task.satisfaction ?? 0) >= 4;
    if (before != null) {
      final demanding = isDemanding(before);
      final gap = slot.start.difference(before.scheduledEnd!).inMinutes;
      facts.add(ExplanationFact(
        kind: FactKind.before,
        tone: demanding && gap < 30 ? FactTone.negative : FactTone.neutral,
        text: 'Antes tienes «${before.title}» (${_range(before)})${demanding ? ', que es exigente' : ''}.',
        short: demanding ? 'vienes de «${before.title}», que es exigente' : 'antes tienes «${before.title}»',
        weight: demanding ? 6 : 2,
      ));
    } else {
      facts.add(const ExplanationFact(
        kind: FactKind.before,
        tone: FactTone.positive,
        text: 'Justo antes no tienes nada: llegas descansado.',
        short: 'antes no tienes nada',
        weight: 4,
      ));
    }
    if (after != null) {
      final demanding = isDemanding(after);
      if (demanding && valued) {
        facts.add(ExplanationFact(
          kind: FactKind.importantFirst,
          tone: FactTone.positive,
          text: 'Va antes de «${after.title}» (${_range(after)}), que es exigente: así lo importante queda hecho primero.',
          short: 'va antes de «${after.title}», que es exigente',
          weight: 7,
        ));
      } else {
        facts.add(ExplanationFact(
          kind: FactKind.after,
          tone: demanding ? FactTone.negative : FactTone.neutral,
          text: 'Después tienes «${after.title}» a las ${TimeFormat.clock(after.scheduledStart!)}${demanding ? ', que es exigente' : ''}.',
          short: demanding ? 'después tienes «${after.title}», que es exigente' : 'después tienes «${after.title}»',
          weight: demanding ? 5 : 1,
        ));
      }
    } else {
      facts.add(const ExplanationFact(
        kind: FactKind.after,
        tone: FactTone.positive,
        text: 'Después no tienes nada exigente cerca.',
        short: 'después no tienes nada exigente',
        weight: 3,
      ));
    }

    // 3. Energía proyectada a esa hora (la misma que usa el puntaje).
    final energy = breakdown.projectedEnergy;
    if (energy != null) {
      final value = energy.round();
      facts.add(ExplanationFact(
        kind: FactKind.energy,
        tone: value >= 60
            ? FactTone.positive
            : value >= 35
            ? FactTone.neutral
            : FactTone.negative,
        text: value >= 35 ? 'Llegarías con cerca de $value % de energía.' : 'Llegarías con poca energía (cerca de $value %).',
        short: value >= 60 ? 'tendrás buena energía ($value %)' : 'tendrás poca energía ($value %)',
        weight: value >= 60 ? 6 : (value < 35 ? 7 : 2),
      ));
    }

    // 4. Franja productiva declarada.
    final period = ProductivePeriod.ofHour(slot.start.hour);
    if (profile.productivePeriods.contains(period)) {
      facts.add(ExplanationFact(
        kind: FactKind.period,
        tone: FactTone.positive,
        text: 'Es una de tus franjas productivas (${period.label.toLowerCase()}, ${period.startHour}–${period.endHour} h).',
        short: 'es tu franja productiva',
        weight: 5,
      ));
    }

    // 5. Historial de la categoría en esa franja.
    final stats = CategoryMemory(profile).statsFor(task.category);
    if (stats != null) {
      final done = stats.completedByPeriod[period.name] ?? 0;
      final missed = stats.missedByPeriod[period.name] ?? 0;
      final total = done + missed;
      if (total >= minPeriodSamples) {
        final rate = done / total;
        if (rate >= 0.7 || rate < 0.5) {
          facts.add(ExplanationFact(
            kind: FactKind.history,
            tone: rate >= 0.7 ? FactTone.positive : FactTone.negative,
            text: rate >= 0.7
                ? 'En esta franja completaste $done de $total tareas de $category.'
                : 'En esta franja solo completaste $done de $total tareas de $category.',
            short: rate >= 0.7 ? 'en esta franja sueles cumplir ($done de $total)' : 'en esta franja te cuesta cumplir ($done de $total)',
            weight: rate >= 0.7 ? 6 : 7,
          ));
        }
      }
      final moved = stats.rescheduled;
      final base = stats.outcomes + moved;
      if (moved >= 3 && base >= 5 && moved / base >= 0.4) {
        facts.add(ExplanationFact(
          kind: FactKind.reschedules,
          tone: FactTone.neutral,
          text: 'Has reprogramado $moved de $base tareas de $category; por eso dejo algo de margen.',
          short: 'sueles mover las tareas de $category',
          weight: 2,
        ));
      }
    }

    // 6. Carga del día y del día siguiente.
    final day = DateTime(slot.start.year, slot.start.month, slot.start.day);
    final sameDay = others.where((other) => other.scheduledDate != null && _sameDay(other.scheduledDate!, day)).toList();
    final minutes = sameDay.fold<int>(0, (sum, other) => sum + (other.durationMinutes ?? 0));
    if (sameDay.length >= busyCount || minutes >= busyMinutes) {
      facts.add(ExplanationFact(
        kind: FactKind.dayLoad,
        tone: FactTone.negative,
        text: 'Ese día ya tienes ${sameDay.length} actividades (${_hours(minutes)}).',
        short: 'ese día ya está cargado',
        weight: 6,
      ));
    } else if (sameDay.length <= 1) {
      facts.add(ExplanationFact(
        kind: FactKind.dayLoad,
        tone: FactTone.positive,
        text: sameDay.isEmpty ? 'Ese día no tienes nada más.' : 'Ese día solo tienes «${sameDay.single.title}».',
        short: 'ese día está tranquilo',
        weight: 3,
      ));
    }
    final nextDay = day.add(const Duration(days: 1));
    final tomorrow = others.where((other) => other.scheduledDate != null && _sameDay(other.scheduledDate!, nextDay)).toList();
    final tomorrowMinutes = tomorrow.fold<int>(0, (sum, other) => sum + (other.durationMinutes ?? 0));
    var tomorrowCount = 0;
    if (tomorrow.length >= busyCount || tomorrowMinutes >= busyMinutes) {
      tomorrowCount = tomorrow.length;
      facts.add(ExplanationFact(
        kind: FactKind.tomorrow,
        tone: FactTone.positive,
        text: 'Al día siguiente tienes ${tomorrow.length} actividades (${_hours(tomorrowMinutes)}): mejor adelantarlo.',
        short: 'el día siguiente ya está cargado',
        weight: 5,
      ));
    }

    // 7. Fecha límite.
    final deadline = task.deadline;
    if (deadline != null) {
      final days = DateTime(deadline.year, deadline.month, deadline.day).difference(day).inDays;
      facts.add(ExplanationFact(
        kind: FactKind.deadline,
        tone: days >= 1 ? FactTone.positive : FactTone.negative,
        text: days >= 1
            ? 'Vence ${_dayName(deadline)}: quedarían $days ${days == 1 ? 'día' : 'días'} de margen.'
            : 'Vence ese mismo día: no queda margen si algo sale mal.',
        short: days >= 1 ? 'deja margen antes del límite' : 'queda justo en el límite',
        weight: days >= 1 ? 4 : 6,
      ));
    }

    // 8. Equilibrio entre categorías (ya calculado por el puntaje).
    if (task.category != null) {
      if (breakdown.categoryBalance >= 65) {
        facts.add(ExplanationFact(
          kind: FactKind.balance,
          tone: FactTone.positive,
          text: 'Estos días le has dado a $category menos tiempo del que quieres.',
          short: 'a $category le falta tiempo',
          weight: 2,
        ));
      } else if (breakdown.categoryBalance <= 35) {
        facts.add(ExplanationFact(
          kind: FactKind.balance,
          tone: FactTone.neutral,
          text: 'Estos días $category ya lleva más tiempo del que quieres.',
          short: '$category ya lleva mucho tiempo',
          weight: 2,
        ));
      }
    }

    facts.sort((a, b) => b.weight.compareTo(a.weight));
    return SlotExplanation(
      summary: _summary(facts),
      facts: facts,
      breakdown: breakdown,
      before: before,
      after: after,
      tomorrowCount: tomorrowCount,
    );
  }

  /// En qué pierde [chosen] frente a [best], con los datos de cada uno.
  List<String> compare(SlotExplanation chosen, SlotExplanation best) {
    if (best.score - chosen.score < noticeableGap) return const [];
    final reasons = <String>[
      'La mejor opción tiene ${best.score.round()} puntos y esta ${chosen.score.round()}.',
    ];
    final bestKinds = {for (final fact in best.facts) if (fact.tone == FactTone.negative) fact.kind};
    for (final fact in chosen.facts) {
      if (fact.tone == FactTone.negative && !bestKinds.contains(fact.kind)) reasons.add(fact.text);
    }
    final mine = chosen.breakdown.projectedEnergy;
    final theirs = best.breakdown.projectedEnergy;
    if (mine != null && theirs != null && theirs - mine >= 10 && !reasons.any((r) => r.contains('energía'))) {
      reasons.add('Tendrías ${mine.round()} % de energía en lugar de ${theirs.round()} %.');
    }
    return reasons;
  }

  /// Resumen de una opción que no es la mejor: qué la distingue de la
  /// recomendada, para que las tres no digan lo mismo.
  String contrast(SlotExplanation option, SlotExplanation best, AvailableSlot slot, AvailableSlot bestSlot) {
    final bestPositive = {for (final fact in best.facts) if (fact.tone == FactTone.positive) fact.kind};
    final bestNegative = {for (final fact in best.facts) if (fact.tone == FactTone.negative) fact.kind};
    final own = option.facts.where((fact) => fact.tone == FactTone.positive && !bestPositive.contains(fact.kind)).map((fact) => fact.short).take(2).toList();
    final worse = option.facts.where((fact) => fact.tone == FactTone.negative && !bestNegative.contains(fact.kind)).map((fact) => fact.short).firstOrNull;
    final when = slot.start.isBefore(bestSlot.start) ? 'más temprano' : 'más tarde';
    if (own.isNotEmpty && worse != null) return 'A favor: ${own.join(' y ')}. En contra: $worse.';
    if (own.isNotEmpty) return 'Alternativa $when: ${own.join(' y ')}.';
    if (worse != null) return 'Alternativa $when, aunque $worse.';
    return 'Alternativa $when, con condiciones parecidas.';
  }

  static String _summary(List<ExplanationFact> facts) {
    final positives = facts.where((fact) => fact.tone == FactTone.positive).take(2).map((fact) => fact.short).toList();
    if (positives.isEmpty) {
      final negative = facts.where((fact) => fact.tone == FactTone.negative).map((fact) => fact.short).firstOrNull;
      return negative == null ? 'Es un espacio libre que respeta tu sueño, tus rutinas y tu agenda.' : 'Cabe, pero $negative.';
    }
    final text = positives.join(' y ');
    return '${text[0].toUpperCase()}${text.substring(1)}.';
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static String _range(Task task) => '${TimeFormat.clock(task.scheduledStart!)}–${TimeFormat.clock(task.scheduledEnd!)}';

  static String _span(int minutes) => minutes < 60 ? '$minutes min' : (minutes % 60 == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h ${minutes % 60} min');

  static String _hours(int minutes) {
    if (minutes <= 0) return 'sin duración conocida';
    final hours = minutes / 60;
    return hours < 1 ? '$minutes min' : '${hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1).replaceAll('.', ',')} h';
  }

  static String _dayName(DateTime date) {
    const names = ['el lunes', 'el martes', 'el miércoles', 'el jueves', 'el viernes', 'el sábado', 'el domingo'];
    return '${names[date.weekday - 1]} ${date.day}';
  }
}
