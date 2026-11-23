// Qué hace: Define las categorías de vida y la memoria estadística por categoría y
//   por tipo de descanso.
// Usado por: algoritmo/conclusiones.dart, algoritmo/energia_estimada.dart,
//   algoritmo/memoria_por_categoria.dart, algoritmo/reglas_de_categorias.dart,
//   demostracion/escenario_de_una_semana.dart, estado/controlador_de_la_app.dart,
//   modelos/perfil.dart, pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/listas/pantallas/lo_que_moody_sabe_de_categoria.dart,
//   servicios/estilo_de_categorias.dart, servicios/guardar_ajustes.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: Son agregados que sobreviven al borrado de los registros individuales.
//   Task.category guarda el nombre de la categoría.
import 'dart:math' as math;

/// Categoría de vida y porcentaje de tiempo que el usuario quiere dedicarle.
///
/// El porcentaje es una preferencia de distribución; no tiene relación con la
/// prioridad de cada tarea (`Task.importance`).
class CategoryPreference {
  const CategoryPreference({
    required this.name,
    required this.sharePercent,
    this.archived = false,
    this.colorValue,
    this.icon,
  });

  final String name;

  /// Color elegido (ARGB). `null`: el que corresponde por su nombre.
  final int? colorValue;

  /// Clave del icono elegido (ver `CategoryStyle.icons`). `null`: por su nombre.
  final String? icon;

  /// Parte deseada del tiempo, de 0 a 100. Las archivadas tienen 0.
  final int sharePercent;

  /// Archivada: no se ofrece para tareas nuevas, pero su historial se conserva.
  final bool archived;

  CategoryPreference copyWith({String? name, int? sharePercent, bool? archived, int? colorValue, String? icon}) =>
      CategoryPreference(
        name: name ?? this.name,
        sharePercent: sharePercent ?? this.sharePercent,
        archived: archived ?? this.archived,
        colorValue: colorValue ?? this.colorValue,
        icon: icon ?? this.icon,
      );

  Map<String, Object?> toJson() => {
    'name': name,
    'sharePercent': sharePercent,
    'archived': archived,
    if (colorValue != null) 'colorValue': colorValue,
    if (icon != null) 'icon': icon,
  };

  factory CategoryPreference.fromJson(Map<String, dynamic> json) =>
      CategoryPreference(
        name: json['name'] as String? ?? '',
        sharePercent: (json['sharePercent'] as num?)?.toInt() ?? 0,
        archived: json['archived'] as bool? ?? false,
        colorValue: (json['colorValue'] as num?)?.toInt(),
        icon: json['icon'] as String?,
      );
}

/// Memoria agregada de una categoría. Solo guarda conteos y sumas, de modo que
/// se puede actualizar sin conservar cada tarea.
class CategoryStats {
  const CategoryStats({
    required this.category,
    this.durationSamples = 0,
    this.sumEstimatedMinutes = 0,
    this.sumActualMinutes = 0,
    this.sumError = 0,
    this.sumSquaredError = 0,
    this.investedMinutes = 0,
    this.completed = 0,
    this.completedLate = 0,
    this.notDone = 0,
    this.cancelled = 0,
    this.rescheduled = 0,
    this.accepted = 0,
    this.rejected = 0,
    this.energyGood = 0,
    this.energySame = 0,
    this.energySpentSum = 0,
    this.energySpentCount = 0,
    this.energyTired = 0,
    this.satisfactionSum = 0,
    this.satisfactionCount = 0,
    this.completedByPeriod = const {},
    this.missedByPeriod = const {},
  });

  final String category;

  /// Tareas con duración estimada y real conocidas.
  final int durationSamples;
  final double sumEstimatedMinutes;
  final double sumActualMinutes;

  /// Suma de (real − estimado) y de su cuadrado, para la media y la variabilidad.
  final double sumError;
  final double sumSquaredError;

  /// Minutos realmente dedicados, aunque no hubiera estimación.
  final double investedMinutes;

  final int completed;

  /// Subconjunto de [completed] terminado después de su límite u horario.
  final int completedLate;
  final int notDone;
  final int cancelled;
  final int rescheduled;

  /// Recomendaciones aceptadas y rechazadas en esta categoría.
  final int accepted;
  final int rejected;

  /// Respuestas a "¿Cómo te sientes para continuar?".
  final int energyGood;
  final int energySame;

  /// Energía gastada al completar (suma y cuántas), para estimar el gasto
  /// esperado de la categoría sin preguntarlo.
  final double energySpentSum;
  final int energySpentCount;

  double? get averageEnergySpent => energySpentCount == 0 ? null : energySpentSum / energySpentCount;
  final int energyTired;

  /// Satisfacción esperada de las tareas registradas (escala 1–5).
  final double satisfactionSum;
  final int satisfactionCount;

  /// Conteo por franja del día (nombre de `ProductivePeriod`).
  final Map<String, int> completedByPeriod;
  final Map<String, int> missedByPeriod;

  /// Tareas con un resultado final.
  int get outcomes => completed + notDone + cancelled;

  double? get averageEstimatedMinutes =>
      durationSamples == 0 ? null : sumEstimatedMinutes / durationSamples;

  double? get averageActualMinutes =>
      durationSamples == 0 ? null : sumActualMinutes / durationSamples;

  /// Error medio con signo: positivo si suele tardar más de lo estimado.
  double? get meanErrorMinutes =>
      durationSamples == 0 ? null : sumError / durationSamples;

  /// Desviación estándar del error de estimación.
  double? get errorDeviationMinutes {
    if (durationSamples == 0) return null;
    final mean = sumError / durationSamples;
    final variance = sumSquaredError / durationSamples - mean * mean;
    return variance <= 0 ? 0 : math.sqrt(variance);
  }

  double? get completionRate {
    final decided = completed + notDone;
    return decided == 0 ? null : completed / decided;
  }

  double? get punctualityRate =>
      completed == 0 ? null : (completed - completedLate) / completed;

  /// Reprogramaciones por cada tarea con resultado o reprogramada.
  double? get rescheduleRate {
    final base = outcomes;
    return base == 0 ? null : rescheduled / base;
  }

  double? get averageSatisfaction =>
      satisfactionCount == 0 ? null : satisfactionSum / satisfactionCount;

  /// Franja con más tareas cumplidas, o `null` si no hay datos.
  String? get bestPeriod {
    String? best;
    var bestCount = 0;
    completedByPeriod.forEach((period, count) {
      if (count > bestCount) {
        best = period;
        bestCount = count;
      }
    });
    return best;
  }

  CategoryStats copyWith({
    String? category,
    int? durationSamples,
    double? sumEstimatedMinutes,
    double? sumActualMinutes,
    double? sumError,
    double? sumSquaredError,
    double? investedMinutes,
    int? completed,
    int? completedLate,
    int? notDone,
    int? cancelled,
    int? rescheduled,
    int? accepted,
    int? rejected,
    int? energyGood,
    int? energySame,
    double? energySpentSum,
    int? energySpentCount,
    int? energyTired,
    double? satisfactionSum,
    int? satisfactionCount,
    Map<String, int>? completedByPeriod,
    Map<String, int>? missedByPeriod,
  }) => CategoryStats(
    category: category ?? this.category,
    durationSamples: durationSamples ?? this.durationSamples,
    sumEstimatedMinutes: sumEstimatedMinutes ?? this.sumEstimatedMinutes,
    sumActualMinutes: sumActualMinutes ?? this.sumActualMinutes,
    sumError: sumError ?? this.sumError,
    sumSquaredError: sumSquaredError ?? this.sumSquaredError,
    investedMinutes: investedMinutes ?? this.investedMinutes,
    completed: completed ?? this.completed,
    completedLate: completedLate ?? this.completedLate,
    notDone: notDone ?? this.notDone,
    cancelled: cancelled ?? this.cancelled,
    rescheduled: rescheduled ?? this.rescheduled,
    accepted: accepted ?? this.accepted,
    rejected: rejected ?? this.rejected,
    energyGood: energyGood ?? this.energyGood,
    energySame: energySame ?? this.energySame,
    energySpentSum: energySpentSum ?? this.energySpentSum,
    energySpentCount: energySpentCount ?? this.energySpentCount,
    energyTired: energyTired ?? this.energyTired,
    satisfactionSum: satisfactionSum ?? this.satisfactionSum,
    satisfactionCount: satisfactionCount ?? this.satisfactionCount,
    completedByPeriod: completedByPeriod ?? this.completedByPeriod,
    missedByPeriod: missedByPeriod ?? this.missedByPeriod,
  );

  Map<String, Object?> toJson() => {
    'category': category,
    'durationSamples': durationSamples,
    'sumEstimatedMinutes': sumEstimatedMinutes,
    'sumActualMinutes': sumActualMinutes,
    'sumError': sumError,
    'sumSquaredError': sumSquaredError,
    'investedMinutes': investedMinutes,
    'completed': completed,
    'completedLate': completedLate,
    'notDone': notDone,
    'cancelled': cancelled,
    'rescheduled': rescheduled,
    'accepted': accepted,
    'rejected': rejected,
    'energyGood': energyGood,
    'energySame': energySame,
    'energySpentSum': energySpentSum,
    'energySpentCount': energySpentCount,
    'energyTired': energyTired,
    'satisfactionSum': satisfactionSum,
    'satisfactionCount': satisfactionCount,
    'completedByPeriod': completedByPeriod,
    'missedByPeriod': missedByPeriod,
  };

  factory CategoryStats.fromJson(Map<String, dynamic> json) => CategoryStats(
    category: json['category'] as String? ?? '',
    durationSamples: _int(json['durationSamples']),
    sumEstimatedMinutes: _double(json['sumEstimatedMinutes']),
    sumActualMinutes: _double(json['sumActualMinutes']),
    sumError: _double(json['sumError']),
    sumSquaredError: _double(json['sumSquaredError']),
    investedMinutes: _double(json['investedMinutes']),
    completed: _int(json['completed']),
    completedLate: _int(json['completedLate']),
    notDone: _int(json['notDone']),
    cancelled: _int(json['cancelled']),
    rescheduled: _int(json['rescheduled']),
    accepted: _int(json['accepted']),
    rejected: _int(json['rejected']),
    energyGood: _int(json['energyGood']),
    energySame: _int(json['energySame']),
    energySpentSum: _double(json['energySpentSum']),
    energySpentCount: _int(json['energySpentCount']),
    energyTired: _int(json['energyTired']),
    satisfactionSum: _double(json['satisfactionSum']),
    satisfactionCount: _int(json['satisfactionCount']),
    completedByPeriod: _counts(json['completedByPeriod']),
    missedByPeriod: _counts(json['missedByPeriod']),
  );
}

enum RestKind { sleep, nap, pause }

/// Memoria agregada de los descansos de un tipo.
class RestStats {
  const RestStats({
    required this.kind,
    this.count = 0,
    this.totalMinutes = 0,
    this.observedSamples = 0,
    this.sumRecoveryPerHour = 0,
  });

  final RestKind kind;
  final int count;
  final int totalMinutes;

  /// Descansos cuya recuperación se pudo comparar con un reporte posterior.
  final int observedSamples;
  final double sumRecoveryPerHour;

  double? get averageRecoveryPerHour =>
      observedSamples == 0 ? null : sumRecoveryPerHour / observedSamples;

  RestStats copyWith({
    int? count,
    int? totalMinutes,
    int? observedSamples,
    double? sumRecoveryPerHour,
  }) => RestStats(
    kind: kind,
    count: count ?? this.count,
    totalMinutes: totalMinutes ?? this.totalMinutes,
    observedSamples: observedSamples ?? this.observedSamples,
    sumRecoveryPerHour: sumRecoveryPerHour ?? this.sumRecoveryPerHour,
  );

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'count': count,
    'totalMinutes': totalMinutes,
    'observedSamples': observedSamples,
    'sumRecoveryPerHour': sumRecoveryPerHour,
  };

  static RestStats? fromJson(Map<String, dynamic> json) {
    for (final kind in RestKind.values) {
      if (kind.name == json['kind']) {
        return RestStats(
          kind: kind,
          count: _int(json['count']),
          totalMinutes: _int(json['totalMinutes']),
          observedSamples: _int(json['observedSamples']),
          sumRecoveryPerHour: _double(json['sumRecoveryPerHour']),
        );
      }
    }
    return null;
  }
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

double _double(Object? value) => (value as num?)?.toDouble() ?? 0;

Map<String, int> _counts(Object? value) => value is Map
    ? value.map((key, count) => MapEntry('$key', (count as num?)?.toInt() ?? 0))
    : const {};
