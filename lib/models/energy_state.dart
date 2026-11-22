// Qué hace: Nivel de energía en un instante y resultado de actualizarlo.
// Usado por: algorithm/agenda_replanner.dart, algorithm/energy_calculator.dart,
//   algorithm/energy_estimator.dart, algorithm/pillar_rules.dart,
//   algorithm/placement_advisor.dart, algorithm/plan_advisor.dart,
//   algorithm/schedule_recommendation_engine.dart, algorithm/slot_scorer.dart,
//   services/app_settings_repository.dart, state/app_controller.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
class EnergyState {
  EnergyState({required num currentEnergy, DateTime? updatedAt})
    : currentEnergy = currentEnergy.clamp(minimum, maximum).toDouble(),
      updatedAt = updatedAt ?? DateTime.now();

  static const double minimum = 0;
  static const double maximum = 100;

  final double currentEnergy;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'currentEnergy': currentEnergy,
    'updatedAt': updatedAt.toIso8601String(),
  };

  static EnergyState? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final energy = json['currentEnergy'];
    final updatedAt = DateTime.tryParse(json['updatedAt'] as String? ?? '');
    if (energy is! num || updatedAt == null) return null;
    return EnergyState(currentEnergy: energy, updatedAt: updatedAt);
  }
}

class EnergyUpdate {
  const EnergyUpdate({
    required this.taskId,
    required this.energyBefore,
    required this.state,
    required this.timeWear,
    required this.estimatedTaskCost,
    required this.recovery,
    this.observedTaskCost,
  });

  final String? taskId;
  final double energyBefore;
  final EnergyState state;
  final double timeWear;
  final double estimatedTaskCost;
  final double recovery;
  final double? observedTaskCost;

  double get energyAfter => state.currentEnergy;
}
