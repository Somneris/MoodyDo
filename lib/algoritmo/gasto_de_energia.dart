// Qué hace: Cálculo base de la energía: desgaste por tiempo, costo de una tarea
//   según dificultad, ánimo y duración, y recuperación.
// Usado por: algoritmo/energia_estimada.dart, algoritmo/nota_de_un_horario.dart,
//   estado/controlador_de_la_app.dart
// Depende de: modelos/actividad.dart, modelos/estado_de_energia.dart
// Notas: Dart puro.
import '../modelos/estado_de_energia.dart';
import '../modelos/actividad.dart';

class EnergyRules {
  const EnergyRules({
    this.timeWearPerHour = 2,
    this.taskCostPerComplexityPoint = 5,
    this.positiveMoodCostMultiplier = 0.8,
    this.neutralMoodCostMultiplier = 1,
    this.negativeMoodCostMultiplier = 1.25,
    this.recoveryPerHour = 5,
  }) : assert(timeWearPerHour >= 0),
       assert(taskCostPerComplexityPoint >= 0),
       assert(positiveMoodCostMultiplier >= 0),
       assert(neutralMoodCostMultiplier >= 0),
       assert(negativeMoodCostMultiplier >= 0),
       assert(recoveryPerHour >= 0);

  final double timeWearPerHour;
  final double taskCostPerComplexityPoint;
  final double positiveMoodCostMultiplier;
  final double neutralMoodCostMultiplier;
  final double negativeMoodCostMultiplier;
  final double recoveryPerHour;
}

class EnergyCalculator {
  const EnergyCalculator({this.rules = const EnergyRules()});

  final EnergyRules rules;

  double estimateTaskCost(Task task) {
    final complexity = task.complexity;
    if (complexity == null || complexity <= 0) return 0;

    final moodMultiplier = switch (task.mood) {
      Mood.happy || Mood.fun => rules.positiveMoodCostMultiplier,
      Mood.tired || Mood.stressed => rules.negativeMoodCostMultiplier,
      Mood.neutral || null => rules.neutralMoodCostMultiplier,
    };
    // Una tarea larga cuesta más que una corta de la misma dificultad; la
    // referencia es una hora, con límites para no exagerar en los extremos.
    final duration = task.durationMinutes;
    final durationFactor = duration == null || duration <= 0
        ? 1.0
        : (duration / 60).clamp(0.5, 2.0).toDouble();
    return complexity * rules.taskCostPerComplexityPoint * moodMultiplier * durationFactor;
  }

  EnergyUpdate update({
    required EnergyState state,
    required DateTime at,
    Task? completedTask,
    Duration recoveryDuration = Duration.zero,
    double? observedTaskCost,
  }) {
    if (at.isBefore(state.updatedAt)) {
      throw ArgumentError.value(at, 'at', 'Cannot update energy in the past.');
    }
    if (recoveryDuration.isNegative) {
      throw ArgumentError.value(
        recoveryDuration,
        'recoveryDuration',
        'Recovery duration cannot be negative.',
      );
    }

    final elapsed = at.difference(state.updatedAt);
    if (recoveryDuration > elapsed) {
      throw ArgumentError.value(
        recoveryDuration,
        'recoveryDuration',
        'Recovery cannot exceed the elapsed time.',
      );
    }
    if (observedTaskCost != null && observedTaskCost < 0) {
      throw ArgumentError.value(
        observedTaskCost,
        'observedTaskCost',
        'Observed cost cannot be negative.',
      );
    }

    const microsecondsPerHour = Duration.microsecondsPerSecond * 60 * 60;
    final elapsedHours = elapsed.inMicroseconds / microsecondsPerHour;
    final recoveryHours = recoveryDuration.inMicroseconds / microsecondsPerHour;
    final timeWear = elapsedHours * rules.timeWearPerHour;
    final recovery = recoveryHours * rules.recoveryPerHour;
    final estimatedTaskCost = completedTask == null
        ? 0.0
        : estimateTaskCost(completedTask);
    final energyAfter =
        (state.currentEnergy - timeWear - estimatedTaskCost + recovery)
            .clamp(EnergyState.minimum, EnergyState.maximum)
            .toDouble();

    return EnergyUpdate(
      taskId: completedTask?.id,
      energyBefore: state.currentEnergy,
      state: EnergyState(currentEnergy: energyAfter, updatedAt: at),
      timeWear: timeWear,
      estimatedTaskCost: estimatedTaskCost,
      recovery: recovery,
      observedTaskCost: observedTaskCost,
    );
  }
}
