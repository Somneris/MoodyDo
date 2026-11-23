// Qué hace: Nivel de energía en un instante y resultado de actualizarlo.
// Usado por: algoritmo/energia_estimada.dart, algoritmo/gasto_de_energia.dart,
//   algoritmo/motor_de_horarios.dart, algoritmo/mover_actividades.dart,
//   algoritmo/nota_de_un_horario.dart, algoritmo/recomendar_al_planificar.dart,
//   algoritmo/recomendar_lugar.dart, algoritmo/reglas_por_pilares.dart,
//   estado/controlador_de_la_app.dart, servicios/guardar_ajustes.dart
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
