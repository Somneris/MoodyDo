class EnergyState {
  EnergyState({required num currentEnergy, DateTime? updatedAt})
    : currentEnergy = currentEnergy.clamp(minimum, maximum).toDouble(),
      updatedAt = updatedAt ?? DateTime.now();

  static const double minimum = 0;
  static const double maximum = 100;

  final double currentEnergy;
  final DateTime updatedAt;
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
