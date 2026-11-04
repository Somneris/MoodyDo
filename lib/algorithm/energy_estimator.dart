// Qué hace: estima la energía disponible del usuario: punto de partida según su
//   sueño, reporte del día, desgaste, franjas productivas, respuestas tras las
//   tareas y descansos, cuya recuperación aprende por tipo.
// Usado por: state/app_controller.dart, screens/profile_screen.dart
// Depende de: algorithm/energy_calculator.dart, models/energy_state.dart,
//   models/category.dart, models/task.dart, models/user_profile.dart
// Notas: Dart puro. Es una herramienta de planificación, no una medición médica:
//   el reporte del usuario siempre manda sobre la estimación.
import 'energy_calculator.dart';
import '../models/category.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

class EnergyEstimator {
  const EnergyEstimator({this.calculator = const EnergyCalculator()});

  final EnergyCalculator calculator;

  /// Ajuste por estar dentro de una franja productiva declarada. Es pequeño: la
  /// productividad habitual no equivale a la energía física.
  static const productiveBonus = 4.0;

  /// Respuestas a "¿Cómo te sientes para continuar?".
  static const goodResponse = 5.0;
  static const tiredResponse = -10.0;

  /// Recuperación máxima de un solo descanso.
  static const maxRecovery = 45.0;

  /// Descansos observados para confiar en lo aprendido.
  static const minRestSamples = 3;

  /// Estimación bajo la que se pregunta cómo se siente.
  static const lowEnergy = 25.0;

  /// Respuestas por categoría para reconocer un efecto positivo.
  static const minPositiveSamples = 5;

  /// Referencia de partida según las horas de descanso posibles. Es un punto de
  /// partida neutro que los reportes corrigen, nunca un 100 % asumido.
  double baseline(SleepWindow window) {
    final hours = window.midHours;
    if (hours >= 7.5) return 70;
    if (hours >= 6.5) return 62;
    if (hours >= 5.5) return 54;
    return 46;
  }

  /// Energía estimada en [now], o `null` si no hay reporte ni horarios de sueño.
  double? estimate({
    required UserProfile profile,
    required EnergyState? state,
    required DateTime now,
  }) {
    double? value;
    if (state != null && _sameDay(state.updatedAt, now) && !now.isBefore(state.updatedAt)) {
      value = calculator.update(state: state, at: now).energyAfter;
    } else if (state != null && now.isBefore(state.updatedAt)) {
      value = state.currentEnergy;
    } else if (profile.sleepWindow != null) {
      value = _sinceWaking(profile.sleepWindow!, now);
    } else if (state != null) {
      // Reporte de otro día, sin horarios de sueño: se usa con su desgaste,
      // sin dejar que el tiempo lo lleve a cero.
      value = calculator.update(state: state, at: now).energyAfter;
      if (value < 40) value = 40;
    }
    if (value == null) return null;
    final productive = profile.productivePeriods.contains(ProductivePeriod.ofHour(now.hour));
    return (value + (productive ? productiveBonus : 0))
        .clamp(EnergyState.minimum, EnergyState.maximum)
        .toDouble();
  }

  double _sinceWaking(SleepWindow window, DateTime now) {
    final wake = (window.wakeEarliest + window.wakeLatest) ~/ 2;
    final minutes = now.hour * 60 + now.minute;
    final awakeHours = minutes > wake ? (minutes - wake) / 60 : 0.0;
    return (baseline(window) - awakeHours * calculator.rules.timeWearPerHour)
        .clamp(EnergyState.minimum, EnergyState.maximum)
        .toDouble();
  }

  /// Cambio por la respuesta tras una tarea. "Igual" no modifica nada. Con
  /// historial suficiente de buenas respuestas, una tarea disfrutable suma un
  /// poco; sin ese respaldo no se asume ningún efecto.
  double responseDelta(TaskEnergyFeedback feedback, {Task? task, CategoryStats? stats}) {
    final delta = switch (feedback) {
      TaskEnergyFeedback.good => goodResponse,
      TaskEnergyFeedback.normal => 0.0,
      TaskEnergyFeedback.tired || TaskEnergyFeedback.bad => tiredResponse,
    };
    if (feedback == TaskEnergyFeedback.good && task != null && stats != null) {
      final responses = stats.energyGood + stats.energySame + stats.energyTired;
      final supported = responses >= minPositiveSamples && stats.energyGood / responses >= 0.6;
      if (supported && (task.satisfaction ?? 0) >= 4) return delta + 2;
    }
    return delta;
  }

  /// Puntos por hora que recupera un descanso. Usa lo aprendido del usuario si
  /// hay muestras; si no, un valor inicial por tipo.
  double recoveryPerHour(RestKind kind, RestStats? stats) {
    if (stats != null && stats.observedSamples >= minRestSamples) {
      return stats.averageRecoveryPerHour!.clamp(0, 40).toDouble();
    }
    return switch (kind) {
      RestKind.sleep => 8,
      RestKind.nap => 20,
      RestKind.pause => 15,
    };
  }

  double recoveryFor(RestKind kind, int minutes, RestStats? stats) =>
      (recoveryPerHour(kind, stats) * minutes / 60).clamp(0, maxRecovery).toDouble();

  /// Compara un reporte con la energía previa al descanso para aprender cuánto
  /// recupera. Devuelve los puntos por hora observados, sin valores negativos.
  double observedRecoveryPerHour({
    required double before,
    required double reported,
    required int minutes,
  }) {
    if (minutes <= 0) return 0;
    final gained = reported - before;
    return gained <= 0 ? 0 : gained / (minutes / 60);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
