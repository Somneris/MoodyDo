// Qué hace: Aprendizaje por franja horaria: ajusta de forma acotada e idempotente
//   la compatibilidad de cada categoría y la energía por hora.
// Usado por: estado/controlador_de_la_app.dart
// Depende de: modelos/actividad.dart, modelos/perfil.dart
// Notas: Dart puro. Complementa a memoria_por_categoria.dart, que guarda los
//   agregados por categoría.
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';

/// Aprendizaje heurístico ligero que actualiza el historial del perfil con el
/// resultado de cada intento de tarea.
///
/// No usa ML entrenado. Cada feedback se registra una sola vez (clave
/// [Task.feedbackEventId]) como una muestra más en promedios por franja,
/// categoría y duración. Las muestras se guardan desde la primera
/// observación; lo que exige [minObservationsForAdjustment] es que una
/// franja se considere "aprendida" y se registre como ajuste. Una vez
/// aprendida, cada actualización solo puede mover el promedio
/// [maxAdjustmentPerUpdate] y el desvío acumulado respecto del valor en que
/// se aprendió no supera [maxTotalAdjustment], para que pocos días atípicos
/// no cambien de golpe las recomendaciones.
class ProfileLearning {
  const ProfileLearning({
    this.minObservationsForAdjustment = 3,
    this.maxAdjustmentPerUpdate = 0.05,
    this.maxTotalAdjustment = 0.20,
    this.maxProcessedIds = 500,
  }) : assert(minObservationsForAdjustment > 0),
       assert(maxAdjustmentPerUpdate > 0 && maxAdjustmentPerUpdate <= 1),
       assert(maxTotalAdjustment > 0 && maxTotalAdjustment <= 1),
       assert(maxProcessedIds > 0);

  /// Mínimo de observaciones para considerar aprendida una franja.
  final int minObservationsForAdjustment;

  /// Máximo cambio de un promedio aprendido por actualización (escala 0-1).
  final double maxAdjustmentPerUpdate;

  /// Máximo desvío acumulado de un promedio aprendido (escala 0-1).
  final double maxTotalAdjustment;

  /// Ids procesados que se conservan para evitar duplicados.
  final int maxProcessedIds;

  /// Clave idempotente para un intento: la misma tarea y el mismo instante de
  /// cierre producen siempre la misma clave.
  static String feedbackKey(Task task, DateTime attemptAt) =>
      '${task.id ?? 'draft'}@${attemptAt.toUtc().toIso8601String()}';

  ProfileLearningResult processFeedback({
    required Task task,
    required UserProfile profile,
    required TaskEnergyFeedback energyFeedback,
    required DateTime now,
    int? actualDurationMinutes,
    int? actualSatisfaction,
    TaskAttemptOutcome outcome = TaskAttemptOutcome.completed,
  }) {
    final eventId = task.feedbackEventId;
    if (eventId != null &&
        profile.history.processedFeedbackIds.contains(eventId)) {
      return ProfileLearningResult(
        profile: profile,
        adjustments: const [],
        recorded: false,
        skippedReason: 'Feedback ya procesado (id: $eventId)',
      );
    }

    final adjustments = <ProfileFeedbackAdjustment>[];
    var history = profile.history;
    final hour = task.scheduledHour;
    final weekday = task.scheduledDate == null
        ? null
        : Weekday.values[task.scheduledDate!.weekday - 1];

    // 1. Energía percibida por franja (solo cuando la tarea se intentó).
    if (hour != null && outcome != TaskAttemptOutcome.postponed) {
      final existing = _findEnergyPattern(history, hour, weekday);
      final target = '${weekday?.name ?? 'any'}-$hour';
      final update = _boundedAverage(
        oldAverage: existing?.averageEnergy,
        oldCount: existing?.sampleCount ?? 0,
        sample: _energyFeedbackToValue(energyFeedback),
        drift: _drift(history, ProfileAdjustmentType.energyPattern, target),
      );
      history = history.copyWith(
        hourlyEnergyPatterns: [
          ...history.hourlyEnergyPatterns.where(
            (p) => p.hourOfDay != hour || p.weekday != weekday,
          ),
          HourlyEnergyPattern(
            weekday: weekday,
            hourOfDay: hour,
            averageEnergy: update.value,
            sampleCount: update.count,
            updatedAt: now,
          ),
        ],
      );
      history = _recordAdjustment(
        history,
        adjustments,
        ProfileAdjustmentType.energyPattern,
        target,
        update,
        now,
      );
    }

    // 2. Compatibilidad categoría-hora: combina energía, satisfacción real y
    //    resultado del intento.
    final category = task.category?.trim();
    if (hour != null && category != null && category.isNotEmpty) {
      final existing = _findCompatibility(history, category, hour);
      final target = '$category-$hour';
      final update = _boundedAverage(
        oldAverage: existing?.compatibility,
        oldCount: existing?.sampleCount ?? 0,
        sample: _compatibilitySample(
          energyFeedback,
          actualSatisfaction,
          outcome,
        ),
        drift: _drift(history, ProfileAdjustmentType.preferredTime, target),
      );
      history = history.copyWith(
        taskTimeCompatibility: [
          ...history.taskTimeCompatibility.where(
            (c) => c.taskCategory != category || c.hourOfDay != hour,
          ),
          TaskTimeCompatibility(
            taskCategory: category,
            hourOfDay: hour,
            compatibility: update.value,
            sampleCount: update.count,
            updatedAt: now,
          ),
        ],
      );
      history = _recordAdjustment(
        history,
        adjustments,
        ProfileAdjustmentType.preferredTime,
        target,
        update,
        now,
      );
    }

    // 3. Duración real frente a estimada (estadística descriptiva, sin límite).
    final estimated = task.durationMinutes;
    if (actualDurationMinutes != null &&
        actualDurationMinutes > 0 &&
        estimated != null &&
        estimated > 0 &&
        outcome == TaskAttemptOutcome.completed) {
      final key = category == null || category.isEmpty ? 'General' : category;
      final existing = _findDuration(history, key);
      final count = existing?.sampleCount ?? 0;
      history = history.copyWith(
        durationHistory: [
          ...history.durationHistory.where((d) => d.taskCategory != key),
          TaskDurationHistory(
            taskCategory: key,
            averageEstimatedMinutes: _mean(
              existing?.averageEstimatedMinutes,
              count,
              estimated.toDouble(),
            ),
            averageActualMinutes: _mean(
              existing?.averageActualMinutes,
              count,
              actualDurationMinutes.toDouble(),
            ),
            sampleCount: count + 1,
            updatedAt: now,
          ),
        ],
      );
    }

    // 4. Comportamiento de completado: posponer o interrumpir cuenta como
    //    intento no completado.
    final completion = history.completionBehavior;
    final completed = outcome == TaskAttemptOutcome.completed;
    history = history.copyWith(
      completionBehavior: CompletionBehaviorHistory(
        completedTaskCount:
            (completion?.completedTaskCount ?? 0) + (completed ? 1 : 0),
        incompleteTaskCount:
            (completion?.incompleteTaskCount ?? 0) + (completed ? 0 : 1),
        updatedAt: now,
      ),
    );

    // 5. Registrar el id para no volver a contar este feedback.
    if (eventId != null) {
      final ids = [...history.processedFeedbackIds, eventId];
      history = history.copyWith(
        processedFeedbackIds: ids.length > maxProcessedIds
            ? ids.sublist(ids.length - maxProcessedIds)
            : ids,
      );
    }

    return ProfileLearningResult(
      profile: profile.copyWith(history: history),
      adjustments: List.unmodifiable(adjustments),
      recorded: true,
    );
  }

  /// Promedio aprendido de compatibilidad (0-1) para una categoría y hora, o
  /// `null` si aún no hay suficientes observaciones.
  double? learnedCompatibility(
    UserProfile profile,
    String category,
    int hour,
  ) {
    final entry = _findCompatibility(profile.history, category.trim(), hour);
    if (entry == null || entry.sampleCount < minObservationsForAdjustment) {
      return null;
    }
    return entry.compatibility;
  }

  _BoundedUpdate _boundedAverage({
    required double? oldAverage,
    required int oldCount,
    required double sample,
    required double drift,
  }) {
    final count = oldCount + 1;
    final raw = _mean(oldAverage, oldCount, sample);
    // Antes de alcanzar el umbral se acumula la estadística sin límites.
    if (oldAverage == null || oldCount < minObservationsForAdjustment) {
      return _BoundedUpdate(raw, count, 0, learned: count >= minObservationsForAdjustment);
    }
    var delta = (raw - oldAverage).clamp(
      -maxAdjustmentPerUpdate,
      maxAdjustmentPerUpdate,
    );
    final newDrift = (drift + delta).clamp(
      -maxTotalAdjustment,
      maxTotalAdjustment,
    );
    delta = newDrift - drift;
    return _BoundedUpdate(oldAverage + delta, count, delta, learned: true);
  }

  /// Guarda un único ajuste acumulado por tipo y objetivo, de modo que el
  /// historial no crece con cada feedback.
  UserProfileHistory _recordAdjustment(
    UserProfileHistory history,
    List<ProfileFeedbackAdjustment> adjustments,
    ProfileAdjustmentType type,
    String target,
    _BoundedUpdate update,
    DateTime now,
  ) {
    if (!update.learned) return history;
    final accumulated = ProfileFeedbackAdjustment(
      type: type,
      target: target,
      adjustment: _drift(history, type, target) + update.delta,
      sampleCount: update.count,
      updatedAt: now,
    );
    adjustments.add(accumulated);
    return history.copyWith(
      feedbackAdjustments: [
        ...history.feedbackAdjustments.where(
          (a) => a.type != type || a.target != target,
        ),
        accumulated,
      ],
    );
  }

  static double _drift(
    UserProfileHistory history,
    ProfileAdjustmentType type,
    String target,
  ) {
    for (final adjustment in history.feedbackAdjustments) {
      if (adjustment.type == type && adjustment.target == target) {
        return adjustment.adjustment;
      }
    }
    return 0;
  }

  static double _mean(double? oldAverage, int oldCount, double sample) {
    if (oldAverage == null || oldCount == 0) return sample;
    return (oldAverage * oldCount + sample) / (oldCount + 1);
  }

  static double _energyFeedbackToValue(TaskEnergyFeedback feedback) =>
      switch (feedback) {
        TaskEnergyFeedback.good => 1.0,
        TaskEnergyFeedback.normal => 0.7,
        TaskEnergyFeedback.tired => 0.4,
        TaskEnergyFeedback.bad => 0.1,
      };

  static double _compatibilitySample(
    TaskEnergyFeedback feedback,
    int? actualSatisfaction,
    TaskAttemptOutcome outcome,
  ) {
    final energy = _energyFeedbackToValue(feedback);
    final satisfaction = actualSatisfaction == null
        ? null
        : ((actualSatisfaction.clamp(1, 5) - 1) / 4);
    final base = satisfaction == null ? energy : (energy + satisfaction) / 2;
    return switch (outcome) {
      TaskAttemptOutcome.completed => base,
      TaskAttemptOutcome.interrupted => base * 0.5,
      TaskAttemptOutcome.postponed => base * 0.3,
    };
  }

  static HourlyEnergyPattern? _findEnergyPattern(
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

  static TaskTimeCompatibility? _findCompatibility(
    UserProfileHistory history,
    String category,
    int hour,
  ) {
    for (final entry in history.taskTimeCompatibility) {
      if (entry.taskCategory == category && entry.hourOfDay == hour) {
        return entry;
      }
    }
    return null;
  }

  static TaskDurationHistory? _findDuration(
    UserProfileHistory history,
    String category,
  ) {
    for (final entry in history.durationHistory) {
      if (entry.taskCategory == category) return entry;
    }
    return null;
  }
}

class _BoundedUpdate {
  const _BoundedUpdate(this.value, this.count, this.delta, {required this.learned});

  final double value;
  final int count;
  final double delta;
  final bool learned;
}

/// Resultado del procesamiento de feedback
class ProfileLearningResult {
  const ProfileLearningResult({
    required this.profile,
    required this.adjustments,
    required this.recorded,
    this.skippedReason,
  });

  final UserProfile profile;

  /// Ajustes acumulados de las franjas que ya superan el umbral.
  final List<ProfileFeedbackAdjustment> adjustments;

  /// `true` si el feedback se registró en el historial (no era duplicado).
  final bool recorded;
  final String? skippedReason;

  bool get hasChanges => recorded;
}
