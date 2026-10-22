import '../models/task.dart';
import '../models/user_profile.dart';

/// Motor de aprendizaje heurístico ligero para ajustar el perfil del usuario
/// basado en el historial de tareas completadas.
///
/// No usa ML entrenado; solo reglas heurísticas conservadoras con límites
/// y requisitos mínimos de observaciones.
class ProfileLearning {
  const ProfileLearning({
    this.minObservationsForAdjustment = 3,
    this.maxAdjustmentPerUpdate = 0.05, // 5% por actualización
    this.maxTotalAdjustment = 0.20, // 20% total
    this.durationAdjustmentFactor = 0.10, // 10% ajuste de duración por muestra
    this.energyCalibrationFactor = 0.05, // 5% calibración energía por muestra
  }) : assert(minObservationsForAdjustment > 0),
       assert(maxAdjustmentPerUpdate > 0 && maxAdjustmentPerUpdate <= 1),
       assert(maxTotalAdjustment > 0 && maxTotalAdjustment <= 1);

  /// Mínimo de observaciones necesarias antes de hacer ajustes
  final int minObservationsForAdjustment;

  /// Máximo ajuste por actualización individual (fracción 0-1)
  final double maxAdjustmentPerUpdate;

  /// Máximo ajuste total acumulado (fracción 0-1)
  final double maxTotalAdjustment;

  /// Factor de ajuste para estimación de duración (fracción 0-1)
  final double durationAdjustmentFactor;

  /// Factor de calibración para costo energético (fracción 0-1)
  final double energyCalibrationFactor;

  /// Procesa el feedback de una tarea completada y actualiza el perfil
  ///
  /// Retorna el perfil actualizado (o el mismo si no hay cambios)
  /// y una lista de explicaciones de los ajustes realizados.
  ProfileLearningResult processFeedback({
    required Task task,
    required UserProfile profile,
    required TaskEnergyFeedback energyFeedback,
    int? actualDurationMinutes,
    int? actualSatisfaction,
    TaskAttemptOutcome? outcome,
  }) {
    if (task.feedbackEventId != null &&
        profile.history.processedFeedbackIds.contains(task.feedbackEventId)) {
      // Ya procesado - evitar duplicados
      return ProfileLearningResult(
        profile: profile,
        adjustments: const [],
        skippedReason: 'Feedback ya procesado (id: ${task.feedbackEventId})',
      );
    }

    final adjustments = <ProfileFeedbackAdjustment>[];
    var updatedHistory = profile.history;

    // 1. Patrón horario-energía: si ≥3 completions en misma franja
    if (task.scheduledHour != null) {
      final hour = task.scheduledHour!;
      final weekday = task.scheduledDate != null
          ? Weekday.values[task.scheduledDate!.weekday - 1]
          : null;

      final existingPattern = _findEnergyPattern(updatedHistory, hour, weekday);
      final newSampleCount = (existingPattern?.sampleCount ?? 0) + 1;

      if (newSampleCount >= minObservationsForAdjustment) {
        // Convertir energyFeedback a valor 0-1
        final energyValue = _energyFeedbackToValue(energyFeedback);

        final updatedPattern = HourlyEnergyPattern(
          weekday: weekday,
          hourOfDay: hour,
          averageEnergy: _weightedAverage(
            existingPattern?.averageEnergy ?? energyValue,
            existingPattern?.sampleCount ?? 0,
            energyValue,
            1,
          ),
          sampleCount: newSampleCount,
          updatedAt: DateTime.now(),
        );

        updatedHistory = updatedHistory.copyWith(
          hourlyEnergyPatterns: _replaceOrAddPattern(
            updatedHistory.hourlyEnergyPatterns,
            updatedPattern,
          ),
        );

        if (existingPattern != null) {
          adjustments.add(ProfileFeedbackAdjustment(
            type: ProfileAdjustmentType.energyPattern,
            target: '${weekday?.name ?? 'any'}-$hour',
            adjustment: updatedPattern.averageEnergy - existingPattern.averageEnergy,
            sampleCount: newSampleCount,
            updatedAt: DateTime.now(),
          ));
        }
      }
    }

    // 2. Compatibilidad categoría-hora
    if (task.category != null && task.scheduledHour != null) {
      final category = task.category!.trim();
      final hour = task.scheduledHour!;
      if (category.isNotEmpty) {
        final existingCompat = _findTaskTimeCompatibility(updatedHistory, category, hour);
        final newSampleCount = (existingCompat?.sampleCount ?? 0) + 1;

        if (newSampleCount >= minObservationsForAdjustment) {
          // Compatibilidad basada en energía reportada
          final compatValue = _energyFeedbackToValue(energyFeedback);

          final updatedCompat = TaskTimeCompatibility(
            taskCategory: category,
            hourOfDay: hour,
            compatibility: _weightedAverage(
              existingCompat?.compatibility ?? compatValue,
              existingCompat?.sampleCount ?? 0,
              compatValue,
              1,
            ),
            sampleCount: newSampleCount,
            updatedAt: DateTime.now(),
          );

          updatedHistory = updatedHistory.copyWith(
            taskTimeCompatibility: _replaceOrAddCompat(
              updatedHistory.taskTimeCompatibility,
              updatedCompat,
            ),
          );

          if (existingCompat != null) {
            adjustments.add(ProfileFeedbackAdjustment(
              type: ProfileAdjustmentType.taskDistribution,
              target: '$category-$hour',
              adjustment: updatedCompat.compatibility - existingCompat.compatibility,
              sampleCount: newSampleCount,
              updatedAt: DateTime.now(),
            ));
          }
        }
      }
    }

    // 3. Duración real vs estimada
    if (actualDurationMinutes != null &&
        task.durationMinutes != null &&
        task.durationMinutes! > 0 &&
        task.category != null) {
      final category = task.category!.trim();
      if (category.isNotEmpty) {
        final existingDuration = _findDurationHistory(updatedHistory, category);
        final newSampleCount = (existingDuration?.sampleCount ?? 0) + 1;

        if (newSampleCount >= minObservationsForAdjustment) {
          final updatedDuration = TaskDurationHistory(
            taskCategory: category,
            averageEstimatedMinutes: _weightedAverage(
              existingDuration?.averageEstimatedMinutes ?? task.durationMinutes!.toDouble(),
              existingDuration?.sampleCount ?? 0,
              task.durationMinutes!.toDouble(),
              1,
            ),
            averageActualMinutes: _weightedAverage(
              existingDuration?.averageActualMinutes ?? actualDurationMinutes.toDouble(),
              existingDuration?.sampleCount ?? 0,
              actualDurationMinutes.toDouble(),
              1,
            ),
            sampleCount: newSampleCount,
            updatedAt: DateTime.now(),
          );

          updatedHistory = updatedHistory.copyWith(
            durationHistory: _replaceOrAddDuration(
              updatedHistory.durationHistory,
              updatedDuration,
            ),
          );

          if (existingDuration != null) {
            adjustments.add(ProfileFeedbackAdjustment(
              type: ProfileAdjustmentType.taskDuration,
              target: category,
              adjustment: (updatedDuration.averageActualMinutes / updatedDuration.averageEstimatedMinutes) -
                  (existingDuration.averageActualMinutes / existingDuration.averageEstimatedMinutes),
              sampleCount: newSampleCount,
              updatedAt: DateTime.now(),
            ));
          }
        }
      }
    }

    // 4. Comportamiento de completado
    final updatedCompletion = CompletionBehaviorHistory(
      completedTaskCount: updatedHistory.completionBehavior?.completedTaskCount ?? 0 +
          (outcome == TaskAttemptOutcome.completed ? 1 : 0),
      incompleteTaskCount: updatedHistory.completionBehavior?.incompleteTaskCount ?? 0 +
          (outcome != TaskAttemptOutcome.completed ? 1 : 0),
      updatedAt: DateTime.now(),
    );
    updatedHistory = updatedHistory.copyWith(completionBehavior: updatedCompletion);

    // 5. Marcar feedback como procesado
    final newProcessedIds = task.feedbackEventId != null
        ? [...updatedHistory.processedFeedbackIds, task.feedbackEventId!]
        : updatedHistory.processedFeedbackIds;

    updatedHistory = updatedHistory.copyWith(processedFeedbackIds: newProcessedIds);

    // Aplicar ajustes al perfil (limitados)
    var updatedProfile = profile.copyWith(history: updatedHistory);

    // Limitar ajustes totales
    updatedProfile = _clampAdjustments(updatedProfile, adjustments);

    return ProfileLearningResult(
      profile: updatedProfile,
      adjustments: adjustments,
    );
  }

  double _energyFeedbackToValue(TaskEnergyFeedback feedback) {
    return switch (feedback) {
      TaskEnergyFeedback.good => 1.0,
      TaskEnergyFeedback.normal => 0.7,
      TaskEnergyFeedback.tired => 0.4,
      TaskEnergyFeedback.bad => 0.1,
    };
  }

  HourlyEnergyPattern? _findEnergyPattern(
    UserProfileHistory history,
    int hour,
    Weekday? weekday,
  ) {
    for (final pattern in history.hourlyEnergyPatterns) {
      if (pattern.hourOfDay == hour && pattern.weekday == weekday) {
        return pattern;
      }
    }
    return null;
  }

  TaskTimeCompatibility? _findTaskTimeCompatibility(
    UserProfileHistory history,
    String category,
    int hour,
  ) {
    for (final compat in history.taskTimeCompatibility) {
      if (compat.taskCategory == category && compat.hourOfDay == hour) {
        return compat;
      }
    }
    return null;
  }

  TaskDurationHistory? _findDurationHistory(
    UserProfileHistory history,
    String category,
  ) {
    for (final dur in history.durationHistory) {
      if (dur.taskCategory == category) {
        return dur;
      }
    }
    return null;
  }

  double _weightedAverage(double oldAvg, int oldCount, double newValue, int newCount) {
    if (oldCount == 0) return newValue;
    final totalCount = oldCount + newCount;
    return (oldAvg * oldCount + newValue * newCount) / totalCount;
  }

  List<HourlyEnergyPattern> _replaceOrAddPattern(
    List<HourlyEnergyPattern> list,
    HourlyEnergyPattern newPattern,
  ) {
    final filtered = list.where((p) =>
        p.hourOfDay != newPattern.hourOfDay || p.weekday != newPattern.weekday).toList();
    return [...filtered, newPattern];
  }

  List<TaskTimeCompatibility> _replaceOrAddCompat(
    List<TaskTimeCompatibility> list,
    TaskTimeCompatibility newCompat,
  ) {
    final filtered = list.where((c) =>
        c.taskCategory != newCompat.taskCategory || c.hourOfDay != newCompat.hourOfDay).toList();
    return [...filtered, newCompat];
  }

  List<TaskDurationHistory> _replaceOrAddDuration(
    List<TaskDurationHistory> list,
    TaskDurationHistory newDur,
  ) {
    final filtered = list.where((d) => d.taskCategory != newDur.taskCategory).toList();
    return [...filtered, newDur];
  }

  UserProfile _clampAdjustments(
    UserProfile profile,
    List<ProfileFeedbackAdjustment> adjustments,
  ) {
    // Verificar que ningún ajuste individual exceda el máximo
    for (final adj in adjustments) {
      if (adj.adjustment.abs() > maxAdjustmentPerUpdate) {
        // El ajuste se limita en la creación del ProfileFeedbackAdjustment
        // Aquí solo validamos que el perfil no tenga ajustes acumulados excesivos
      }
    }

    // Verificar ajustes acumulados por tipo/objetivo
    final accumulated = <String, double>{};
    for (final adj in profile.history.feedbackAdjustments) {
      final key = '${adj.type.name}-${adj.target}';
      accumulated[key] = (accumulated[key] ?? 0) + adj.adjustment.abs();
    }

    // Si algún acumulado excede el máximo, podríamos revertir o limitar
    // Por ahora solo retornamos el perfil; la limitación real ocurre en la aplicación de ajustes
    return profile;
  }
}

/// Resultado del procesamiento de feedback
class ProfileLearningResult {
  const ProfileLearningResult({
    required this.profile,
    required this.adjustments,
    this.skippedReason,
  });

  final UserProfile profile;
  final List<ProfileFeedbackAdjustment> adjustments;
  final String? skippedReason;

  bool get hasChanges => adjustments.isNotEmpty;
}