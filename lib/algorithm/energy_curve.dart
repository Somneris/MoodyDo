// Qué hace: La energía del día con reglas fijas: empieza según «¿Cómo amaneciste?»,
//   baja hasta 5 % a la hora de dormir (a la mitad en modo Focus), resta el gasto
//   de lo completado y suma los descansos.
// Usado por: algorithm/pillar_scorer.dart, algorithm/placement_advisor.dart,
//   algorithm/slot_scorer.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/anillo_energia.dart,
//   pantallas/s01_reposo/reposo.dart, pantallas/s06_marcar/completar.dart,
//   pantallas/s06_marcar/pagina_energia.dart, pantallas/s06_marcar/preguntas.dart,
//   state/app_controller.dart
// Depende de: algorithm/category_memory.dart, models/task.dart,
//   models/user_profile.dart
// Notas: Dart puro. Da el gasto esperado por categoría y las palabras de cada nivel
//   (alta, buena, media, baja, muy baja).
import 'category_memory.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

/// La energía del día con reglas fijas, como en un juego:
///
/// - Al despertar (mitad del margen) vale lo que dijo en «¿Cómo amaneciste?»
///   (100, 85 o 70); sin respuesta, 100.
/// - Baja en línea recta hasta [endOfDay] a la hora de acostarse (mitad del
///   margen). En sus franjas productivas (modo Focus) baja a la mitad de
///   velocidad; la pendiente se calcula para llegar igual a [endOfDay].
/// - Completar resta su gasto: tarea [taskCost], evento [eventBase] más
///   [eventPerHour] por hora (máximo [eventMax]), multiplicado por la carita.
/// - Un descanso suma [restPer30] cada 30 minutos, hasta [restMaxPerDay].
///
/// La energía no se pregunta durante el día.
class EnergyCurve {
  EnergyCurve(this.profile);

  final UserProfile profile;

  static const endOfDay = 5.0;
  static const focusFactor = 0.5;
  static const taskCost = 3.0;
  static const eventBase = 6.0;
  static const eventPerHour = 2.0;
  static const eventMax = 16.0;
  static const restPer30 = 8.0;
  static const restMaxPerDay = 16.0;

  /// «¿Cómo amaneciste?»: superfeliz, normal, cansado.
  static const morningGreat = 100.0;
  static const morningNormal = 85.0;
  static const morningTired = 70.0;

  /// Multiplicador del gasto según la carita al completar.
  static double faceMultiplier(TaskEnergyFeedback face) => switch (face) {
    TaskEnergyFeedback.good => 1.0,
    TaskEnergyFeedback.normal => 1.25,
    TaskEnergyFeedback.tired || TaskEnergyFeedback.bad => 1.5,
  };

  /// Gasto de completar [task] con esa carita (y, si se conoce, su duración).
  static double spend(Task task, TaskEnergyFeedback face, {int? actualMinutes}) =>
      (baseSpend(task, minutes: actualMinutes) * faceMultiplier(face)).clamp(0, eventMax * 1.5).toDouble();

  /// Gasto sin carita: tarea fija, evento según su duración.
  static double baseSpend(Task task, {int? minutes}) {
    if (!task.isEvent) return taskCost;
    final hours = (minutes ?? task.durationMinutes ?? 60) / 60;
    return (eventBase + eventPerHour * hours).clamp(eventBase, eventMax).toDouble();
  }

  /// Gasto esperado: el promedio real de la categoría (con 3 o más), o el
  /// gasto base del tipo.
  double expectedSpend(Task task) {
    final stats = CategoryMemory(profile).statsFor(task.category);
    if (stats != null && stats.energySpentCount >= CategoryMemory.minDurationSamples) return stats.averageEnergySpent!;
    return baseSpend(task);
  }

  /// Minutos del día entre despertar y dormir (mitad de cada margen).
  (int, int) get awakeRange {
    final sleep = profile.sleepWindow;
    if (sleep == null) return (UserProfile.defaultAwakeStart, UserProfile.defaultAwakeEnd);
    final wake = sleep.wakeMinute;
    final bed = sleep.bedMinute <= wake ? 24 * 60 : sleep.bedMinute;
    return (wake, bed);
  }

  bool _focusMinute(int minute) =>
      profile.productivePeriods.any((p) => minute >= p.startHour * 60 && minute < p.endHour * 60);

  /// ¿Está en modo Focus a esa hora?
  bool inFocus(DateTime at) => _focusMinute(at.hour * 60 + at.minute);

  /// Minutos normales y en Focus entre dos minutos del día.
  (int, int) _split(int from, int to) {
    var normal = 0;
    var focus = 0;
    for (var m = from; m < to; m++) {
      _focusMinute(m) ? focus++ : normal++;
    }
    return (normal, focus);
  }

  /// Puntos que baja por hora fuera de Focus, para llegar a [endOfDay].
  double ratePerHour({double start = 100}) {
    final (wake, bed) = awakeRange;
    final (normal, focus) = _split(wake, bed);
    final hours = normal / 60 + focus * focusFactor / 60;
    if (hours <= 0) return 0;
    return (start - endOfDay) / hours;
  }

  /// Puntos que baja por hora en Focus.
  double focusRatePerHour({double start = 100}) => ratePerHour(start: start) * focusFactor;

  /// Descenso por tiempo entre el despertar y [at] (mismo día).
  double decayUntil(DateTime at, {double start = 100}) {
    final (wake, bed) = awakeRange;
    final minute = (at.hour * 60 + at.minute).clamp(wake, bed);
    final (normal, focus) = _split(wake, minute);
    final rate = ratePerHour(start: start);
    return rate * normal / 60 + rate * focusFactor * focus / 60;
  }

  /// Energía a esa hora con lo que ya se gastó y descansó ese día.
  double at(DateTime at, {double start = 100, double spent = 0, int restMinutes = 0}) {
    final rest = (restMinutes / 30 * restPer30).clamp(0, restMaxPerDay);
    return (start - decayUntil(at, start: start) - spent + rest).clamp(0, 100).toDouble();
  }

  /// Energía de otro día a esa hora, sin gastos (para planificar a futuro).
  double projected(DateTime at) => this.at(at);

  /// La energía en palabras: alta, buena, media, baja o muy baja.
  static String levelWord(double energy) {
    if (energy >= 70) return 'alta';
    if (energy >= 50) return 'buena';
    if (energy >= 35) return 'media';
    if (energy >= 15) return 'baja';
    return 'muy baja';
  }

  /// El gasto en palabras: leve, moderado, alto o muy alto.
  static String spendWord(double spend) {
    if (spend <= 3.5) return 'leve';
    if (spend <= 7.5) return 'moderado';
    if (spend <= 11.5) return 'alto';
    return 'muy alto';
  }
}
