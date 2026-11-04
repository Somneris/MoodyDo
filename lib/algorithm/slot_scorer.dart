// Qué hace: Función de puntuación: da de 0 a 100 a una franja según prioridad,
//   energía, urgencia, hora deseada, satisfacción, preferencias y balance de
//   categorías.
// Usado por: algorithm/plan_advisor.dart,
//   algorithm/schedule_recommendation_engine.dart
// Depende de: algorithm/available_slot_generator.dart,
//   algorithm/energy_calculator.dart, models/energy_state.dart, models/task.dart,
//   models/user_profile.dart
// Notas: Dart puro. Los pesos están en SlotScoringWeights y deben sumar 1.
import 'available_slot_generator.dart';
import 'energy_calculator.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

class SlotScoringWeights {
  SlotScoringWeights({
    this.priority = 0.22,
    this.energyCompatibility = 0.18,
    this.urgency = 0.18,
    this.satisfaction = 0.10,
    this.preferences = 0.10,
    this.temporalIntent = 0.14,
    this.categoryBalance = 0.08,
  }) {
    final weights = [
      priority,
      energyCompatibility,
      urgency,
      satisfaction,
      preferences,
      temporalIntent,
      categoryBalance,
    ];
    if (weights.any((weight) => !weight.isFinite || weight < 0) ||
        (weights.reduce((sum, weight) => sum + weight) - 1).abs() > 1e-9) {
      throw ArgumentError('Scoring weights must be nonnegative and sum to 1.');
    }
  }

  final double priority;
  final double energyCompatibility;
  final double urgency;
  final double satisfaction;
  final double preferences;
  final double temporalIntent;
  final double categoryBalance;

  double get sum =>
      priority +
      energyCompatibility +
      urgency +
      satisfaction +
      preferences +
      temporalIntent +
      categoryBalance;
}

class SlotScoringConfig {
  SlotScoringConfig({
    SlotScoringWeights? weights,
    this.satisfactionMinimum = 1,
    this.satisfactionMaximum = 5,
    this.urgencyHorizon = const Duration(days: 7),
    this.learnedMinimumSamples = 3,
  }) : weights = weights ?? SlotScoringWeights() {
    if (satisfactionMinimum >= satisfactionMaximum) {
      throw ArgumentError('Satisfaction minimum must be less than maximum.');
    }
    if (urgencyHorizon <= Duration.zero) {
      throw ArgumentError.value(urgencyHorizon, 'urgencyHorizon');
    }
  }

  final SlotScoringWeights weights;
  final int satisfactionMinimum;
  final int satisfactionMaximum;
  final Duration urgencyHorizon;

  /// Observaciones mínimas para que el historial aprendido influya.
  final int learnedMinimumSamples;
}

class SlotScoreBreakdown {
  SlotScoreBreakdown({
    required this.score,
    required this.priority,
    required this.energyCompatibility,
    required this.urgency,
    required this.satisfaction,
    required this.preferences,
    required this.temporalIntent,
    required this.categoryBalance,
    required this.categoryBalanceContribution,
    required this.priorityContribution,
    required this.energyContribution,
    required this.urgencyContribution,
    required this.satisfactionContribution,
    required this.preferencesContribution,
    required this.temporalIntentContribution,
    required this.isTemporallyValid,
    required this.invalidationReason,
    required this.projectedEnergy,
    required this.estimatedTaskEnergyCost,
    required List<String> neutralizedInputs,
    this.learnedFit,
    this.perceivedEnergyFit,
  }) : neutralizedInputs = List.unmodifiable(neutralizedInputs);

  final double score;
  final double priority;
  final double energyCompatibility;
  final double urgency;
  final double satisfaction;
  final double preferences;
  final double temporalIntent;

  /// Qué tanto ayuda la tarea a acercarse a la distribución deseada (0–100).
  final double categoryBalance;
  final double categoryBalanceContribution;
  final double priorityContribution;
  final double energyContribution;
  final double urgencyContribution;
  final double satisfactionContribution;
  final double preferencesContribution;
  final double temporalIntentContribution;
  final bool isTemporallyValid;
  final String? invalidationReason;
  final double? projectedEnergy;
  final double? estimatedTaskEnergyCost;
  final List<String> neutralizedInputs;

  /// Compatibilidad aprendida (0-100) de la franja según el historial, o
  /// `null` si todavía no hay suficientes observaciones.
  final double? learnedFit;

  /// Coincidencia (0-100) con los periodos de energía alta/baja declarados.
  final double? perceivedEnergyFit;
}

class SlotScorer {
  SlotScorer({
    SlotScoringConfig? config,
    this.energyCalculator = const EnergyCalculator(),
  }) : config = config ?? SlotScoringConfig();

  static const double neutralScore = 50;

  final SlotScoringConfig config;
  final EnergyCalculator energyCalculator;

  SlotScoreBreakdown score({
    required Task task,
    required AvailableSlot slot,
    required UserProfile profile,
    required Iterable<Task> agenda,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final agendaTasks = agenda.toList(growable: false);
    final invalidationReason = _invalidationReason(task, slot, now);
    final neutralizedInputs = <String>[];

    final priority = _priorityScore(task.importance, neutralizedInputs);
    final satisfaction = _satisfactionScore(
      task.satisfaction,
      neutralizedInputs,
    );
    final urgency = _urgencyScore(task.deadline, now);
    final energy = _energyScore(
      task: task,
      slot: slot,
      energyState: energyState,
      neutralizedInputs: neutralizedInputs,
    );
    final learnedFit = _learnedFit(task, slot, profile);
    final perceivedEnergyFit = _perceivedEnergyFit(task, slot, profile);
    final preferences = _preferenceScore(
      task: task,
      slot: slot,
      profile: profile,
      agenda: agendaTasks,
      neutralizedInputs: neutralizedInputs,
      extraValues: [?learnedFit, ?perceivedEnergyFit, ?_productiveFit(task, slot, profile)],
    );
    final temporalIntent = _temporalIntentScore(
      task: task,
      slot: slot,
      now: now,
      priority: priority,
      urgency: urgency,
      neutralizedInputs: neutralizedInputs,
    );
    final categoryBalance = _categoryBalanceScore(
      task: task,
      slot: slot,
      profile: profile,
      agenda: agendaTasks,
      neutralizedInputs: neutralizedInputs,
    );
    final weights = config.weights;
    final priorityContribution = priority * weights.priority;
    final energyContribution = energy.score * weights.energyCompatibility;
    final urgencyContribution = urgency * weights.urgency;
    final satisfactionContribution = satisfaction * weights.satisfaction;
    final preferencesContribution = preferences * weights.preferences;
    final temporalIntentContribution = temporalIntent * weights.temporalIntent;
    final categoryBalanceContribution = categoryBalance * weights.categoryBalance;
    final weightedScore =
        (priorityContribution +
                energyContribution +
                urgencyContribution +
                satisfactionContribution +
                preferencesContribution +
                temporalIntentContribution +
                categoryBalanceContribution)
            .clamp(0, 100)
            .toDouble();

    return SlotScoreBreakdown(
      score: invalidationReason == null ? weightedScore : 0,
      priority: priority,
      energyCompatibility: energy.score,
      urgency: urgency,
      satisfaction: satisfaction,
      preferences: preferences,
      temporalIntent: temporalIntent,
      categoryBalance: categoryBalance,
      categoryBalanceContribution: categoryBalanceContribution,
      priorityContribution: priorityContribution,
      energyContribution: energyContribution,
      urgencyContribution: urgencyContribution,
      satisfactionContribution: satisfactionContribution,
      preferencesContribution: preferencesContribution,
      temporalIntentContribution: temporalIntentContribution,
      isTemporallyValid: invalidationReason == null,
      invalidationReason: invalidationReason,
      projectedEnergy: energy.projectedEnergy,
      estimatedTaskEnergyCost: energy.taskCost,
      neutralizedInputs: neutralizedInputs,
      learnedFit: learnedFit,
      perceivedEnergyFit: perceivedEnergyFit,
    );
  }

  /// Historial aprendido por [ProfileLearning]: compatibilidad de la categoría
  /// a esa hora y energía media reportada en la franja. Solo cuenta cuando hay
  /// [SlotScoringConfig.learnedMinimumSamples] observaciones.
  double? _learnedFit(Task task, AvailableSlot slot, UserProfile profile) {
    final history = profile.history;
    final hour = slot.start.hour;
    final weekday = Weekday.values[slot.start.weekday - 1];
    final minimum = config.learnedMinimumSamples;
    final values = <double>[];

    final category = task.category?.trim().toLowerCase();
    if (category != null && category.isNotEmpty) {
      for (final entry in history.taskTimeCompatibility) {
        if (entry.hourOfDay == hour &&
            entry.sampleCount >= minimum &&
            entry.taskCategory.trim().toLowerCase() == category) {
          values.add(entry.compatibility.clamp(0, 1) * 100);
          break;
        }
      }
    }

    HourlyEnergyPattern? pattern;
    for (final entry in history.hourlyEnergyPatterns) {
      if (entry.hourOfDay != hour || entry.sampleCount < minimum) continue;
      if (entry.weekday == weekday) {
        pattern = entry;
        break;
      }
      if (entry.weekday == null) pattern ??= entry;
    }
    if (pattern != null) values.add(pattern.averageEnergy.clamp(0, 1) * 100);

    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double? _perceivedEnergyFit(
    Task task,
    AvailableSlot slot,
    UserProfile profile,
  ) {
    final duration = task.durationMinutes;
    if (duration == null || duration <= 0) return null;
    final high = profile.perceivedHighEnergyPeriods;
    final low = profile.perceivedLowEnergyPeriods;
    if (high.isEmpty && low.isEmpty) return null;
    final end = slot.start.add(Duration(minutes: duration));
    final highOverlap = high.isEmpty ? 0 : _rangeOverlapScore(slot.start, end, high);
    final lowOverlap = low.isEmpty ? 0 : _rangeOverlapScore(slot.start, end, low);
    return (50 + (highOverlap - lowOverlap) / 2).clamp(0, 100).toDouble();
  }

  /// Franjas productivas declaradas. Pesan más en las tareas exigentes y son
  /// una preferencia: no impiden usar otras horas.
  double? _productiveFit(Task task, AvailableSlot slot, UserProfile profile) {
    if (profile.productivePeriods.isEmpty) return null;
    final inPeriod = profile.productivePeriods.contains(
      ProductivePeriod.ofHour(slot.start.hour),
    );
    final demanding = (task.complexity ?? 0) >= 4;
    if (inPeriod) return 100;
    return demanding ? 20 : 45;
  }

  /// Compara el porcentaje deseado de la categoría con el tiempo que realmente
  /// recibe en los 14 días que terminan el día de la franja. Es neutral si la
  /// tarea no tiene categoría activa o aún no hay tiempo registrado.
  double _categoryBalanceScore({
    required Task task,
    required AvailableSlot slot,
    required UserProfile profile,
    required List<Task> agenda,
    required List<String> neutralizedInputs,
  }) {
    final key = task.category?.trim().toLowerCase();
    double? desired;
    for (final category in profile.categories) {
      if (!category.archived && category.name.trim().toLowerCase() == key) {
        desired = category.sharePercent.toDouble();
      }
    }
    if (desired == null) {
      neutralizedInputs.add('task.category.share');
      return neutralScore;
    }
    final lastDay = DateTime(slot.start.year, slot.start.month, slot.start.day);
    final firstDay = DateTime(lastDay.year, lastDay.month, lastDay.day - 13);
    var total = 0.0;
    var mine = 0.0;
    for (final other in agenda) {
      final date = other.scheduledDate;
      final name = other.category?.trim().toLowerCase();
      if (date == null ||
          name == null ||
          name.isEmpty ||
          other.isNote ||
          other.resolution != null ||
          _isSameTask(task, other) ||
          date.isBefore(firstDay) ||
          date.isAfter(lastDay)) {
        continue;
      }
      final minutes = (other.actualDurationMinutes ?? other.durationMinutes ?? 0).toDouble();
      total += minutes;
      if (name == key) mine += minutes;
    }
    if (total <= 0) {
      neutralizedInputs.add('category.minutes');
      return neutralScore;
    }
    return (neutralScore + 2 * (desired - mine / total * 100)).clamp(0, 100).toDouble();
  }

  double _priorityScore(int? importance, List<String> neutralizedInputs) {
    if (importance == null || importance < 1 || importance > 3) {
      neutralizedInputs.add('importance');
      return neutralScore;
    }
    return (importance - 1) / 2 * 100;
  }

  double _satisfactionScore(int? satisfaction, List<String> neutralizedInputs) {
    if (satisfaction == null ||
        satisfaction < config.satisfactionMinimum ||
        satisfaction > config.satisfactionMaximum) {
      neutralizedInputs.add('satisfaction');
      return neutralScore;
    }
    return (satisfaction - config.satisfactionMinimum) /
        (config.satisfactionMaximum - config.satisfactionMinimum) *
        100;
  }

  double _urgencyScore(DateTime? deadline, DateTime now) {
    if (deadline == null) return neutralScore;
    if (!deadline.isAfter(now)) return 100;
    final remaining = deadline.difference(now).inMicroseconds;
    final horizon = config.urgencyHorizon.inMicroseconds;
    return (1 - (remaining / horizon).clamp(0, 1)) * 100;
  }

  _EnergyScore _energyScore({
    required Task task,
    required AvailableSlot slot,
    required EnergyState? energyState,
    required List<String> neutralizedInputs,
  }) {
    if (energyState == null) {
      neutralizedInputs.add('energyState');
      return const _EnergyScore(neutralScore);
    }
    if (task.complexity == null || task.complexity! <= 0) {
      neutralizedInputs.add('task.complexity');
      return const _EnergyScore(neutralScore);
    }

    try {
      final projectedEnergy = energyCalculator
          .update(state: energyState, at: slot.start)
          .energyAfter;
      final taskCost = energyCalculator.estimateTaskCost(task);
      final compatibility = taskCost == 0
          ? 100.0
          : (projectedEnergy / taskCost * 100).clamp(0, 100).toDouble();
      return _EnergyScore(
        compatibility,
        projectedEnergy: projectedEnergy,
        taskCost: taskCost,
      );
    } on ArgumentError {
      neutralizedInputs.add('energyState.updatedAt');
      return const _EnergyScore(neutralScore);
    }
  }

  double _preferenceScore({
    required Task task,
    required AvailableSlot slot,
    required UserProfile profile,
    required List<Task> agenda,
    required List<String> neutralizedInputs,
    List<double> extraValues = const [],
  }) {
    final values = <double>[...extraValues];
    final durationMinutes = task.durationMinutes;
    if (durationMinutes == null || durationMinutes <= 0) {
      neutralizedInputs.add('task.durationMinutes');
      return neutralScore;
    }
    final taskEnd = slot.start.add(Duration(minutes: durationMinutes));

    if (profile.preferredTimeRanges.isNotEmpty) {
      values.add(
        _rangeOverlapScore(slot.start, taskEnd, profile.preferredTimeRanges),
      );
    }
    if (profile.avoidedTimeRanges.isNotEmpty) {
      values.add(
        100 -
            _rangeOverlapScore(slot.start, taskEnd, profile.avoidedTimeRanges),
      );
    }

    final dayTasks = agenda
        .where(
          (other) =>
              !_isSameTask(task, other) &&
              _sameDate(other.scheduledDate, slot.start) &&
              other.isActive,
        )
        .toList();
    final distribution = profile.taskDistributionPreferences;

    if (distribution.spreadTasksAcrossDay != null) {
      final spreadScore = 100 / (dayTasks.length + 1);
      values.add(
        distribution.spreadTasksAcrossDay! ? spreadScore : 100 - spreadScore,
      );
    }

    if (distribution.groupSimilarTasks != null) {
      final category = task.category?.trim();
      if (category == null || category.isEmpty) {
        neutralizedInputs.add('task.category');
        values.add(neutralScore);
      } else {
        final hasSimilarTask = dayTasks.any(
          (other) =>
              other.category?.trim().toLowerCase() == category.toLowerCase(),
        );
        final shouldGroup = distribution.groupSimilarTasks!;
        values.add(hasSimilarTask == shouldGroup ? 100 : 0);
      }
    }

    if (distribution.alternateHighAndLowEffort != null) {
      final previousTask = _previousTask(slot.start, dayTasks);
      if (task.complexity == null || previousTask?.complexity == null) {
        neutralizedInputs.add('task.complexity/previousTask.complexity');
        values.add(neutralScore);
      } else {
        final complexityDiffers = task.complexity != previousTask!.complexity;
        values.add(
          complexityDiffers == distribution.alternateHighAndLowEffort ? 100 : 0,
        );
      }
    }

    final preferredBreakMinutes = distribution.preferredBreakMinutes;
    if (preferredBreakMinutes != null) {
      final previousTask = _previousTask(slot.start, dayTasks);
      final previousEnd = previousTask == null
          ? null
          : _scheduledTaskEnd(previousTask);
      if (preferredBreakMinutes < 0) {
        neutralizedInputs.add('preferredBreakMinutes');
        values.add(neutralScore);
      } else if (previousEnd == null || slot.start.isBefore(previousEnd)) {
        neutralizedInputs.add('preferredBreakMinutes.previousTask');
        values.add(neutralScore);
      } else if (preferredBreakMinutes == 0) {
        values.add(100);
      } else {
        values.add(
          (slot.start.difference(previousEnd).inMicroseconds /
                  Duration.microsecondsPerMinute /
                  preferredBreakMinutes *
                  100)
              .clamp(0, 100)
              .toDouble(),
        );
      }
    }

    if (distribution.maximumConsecutiveHighEffortTasks != null) {
      neutralizedInputs.add('maximumConsecutiveHighEffortTasks');
      values.add(neutralScore);
    }

    if (values.isEmpty) {
      neutralizedInputs.add('profile.preferences');
      return neutralScore;
    }
    return values.reduce((sum, value) => sum + value) / values.length;
  }

  double _temporalIntentScore({
    required Task task,
    required AvailableSlot slot,
    required DateTime now,
    required double priority,
    required double urgency,
    required List<String> neutralizedInputs,
  }) {
    final preferredStart = task.preferredStartAt;
    if (preferredStart == null) {
      neutralizedInputs.add('task.preferredStartAt');
      // Sin hora pedida, lo importante o urgente tiende a ubicarse antes. La
      // prioridad y la urgencia son iguales en todas las franjas de una tarea;
      // sin esto no influirían en cuál se elige.
      final pressure = [
        (priority - neutralScore) / neutralScore * 0.6,
        (urgency - neutralScore) / neutralScore,
      ].reduce((a, b) => a > b ? a : b).clamp(0.0, 1.0);
      if (pressure == 0) return neutralScore;
      final hoursAhead = slot.start.difference(now).inMinutes / 60;
      final closeness = (1 - hoursAhead / (14 * 24)).clamp(0.0, 1.0);
      return neutralScore + neutralScore * pressure * closeness;
    }

    final diffMinutes = slot.start.difference(preferredStart).inMinutes.abs();

    if (diffMinutes == 0) {
      return 100;
    }

    if (diffMinutes <= 15) {
      return 90;
    }

    if (diffMinutes <= 30) {
      return 75;
    }

    if (diffMinutes <= 60) {
      return 55;
    }

    if (diffMinutes <= 120) {
      return 35;
    }

    if (diffMinutes <= 240) {
      return 20;
    }

    return 10;
  }

  double _rangeOverlapScore(
    DateTime taskStart,
    DateTime taskEnd,
    List<WeeklyTimeRange> weeklyRanges,
  ) {
    final firstDay = DateTime(
      taskStart.year,
      taskStart.month,
      taskStart.day,
    ).subtract(const Duration(days: 1));
    final lastDay = DateTime(
      taskEnd.year,
      taskEnd.month,
      taskEnd.day,
    ).add(const Duration(days: 1));
    final intervals = <_TimeInterval>[];

    for (
      var day = firstDay;
      !day.isAfter(lastDay);
      day = day.add(const Duration(days: 1))
    ) {
      final weekday = Weekday.values[day.weekday - 1];
      for (final range in weeklyRanges) {
        if (!range.weekdays.contains(weekday)) continue;
        final midnight = DateTime(day.year, day.month, day.day);
        intervals.add(
          _TimeInterval(
            midnight.add(Duration(minutes: range.startMinuteOfDay)),
            midnight.add(Duration(minutes: range.endMinuteOfDay)),
          ),
        );
      }
    }

    final merged = _mergeIntervals(intervals);
    var overlap = Duration.zero;
    for (final interval in merged) {
      final start = interval.start.isAfter(taskStart)
          ? interval.start
          : taskStart;
      final end = interval.end.isBefore(taskEnd) ? interval.end : taskEnd;
      if (end.isAfter(start)) overlap += end.difference(start);
    }
    final total = taskEnd.difference(taskStart);
    return (overlap.inMicroseconds / total.inMicroseconds * 100)
        .clamp(0, 100)
        .toDouble();
  }

  static String? _invalidationReason(
    Task task,
    AvailableSlot slot,
    DateTime now,
  ) {
    if (task.isClosed) return 'taskCompleted';
    if (task.scheduledDate != null ||
        task.scheduledHour != null ||
        task.scheduledMinute != null) {
      return 'taskAlreadyScheduled';
    }
    final durationMinutes = task.durationMinutes;
    if (durationMinutes == null || durationMinutes <= 0) {
      return 'taskDurationMissingOrInvalid';
    }
    if (!slot.end.isAfter(slot.start)) return 'slotHasNoDuration';
    if (slot.start.isBefore(now)) return 'slotStartsInThePast';
    final taskEnd = slot.start.add(Duration(minutes: durationMinutes));
    if (taskEnd.isAfter(slot.end)) return 'slotTooShort';
    final deadline = task.deadline;
    if (deadline != null && taskEnd.isAfter(deadline)) {
      return 'taskWouldMissDeadline';
    }
    return null;
  }

  static bool _sameDate(DateTime? date, DateTime other) =>
      date != null &&
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;

  static bool _isSameTask(Task task, Task other) =>
      identical(task, other) || (task.id != null && task.id == other.id);

  static Task? _previousTask(DateTime start, List<Task> dayTasks) {
    final scheduled =
        dayTasks.where((task) {
          final date = task.scheduledDate;
          final hour = task.scheduledHour;
          if (date == null || hour == null) return false;
          final taskStart = DateTime(
            date.year,
            date.month,
            date.day,
            hour,
            task.scheduledMinute ?? 0,
          );
          return taskStart.isBefore(start);
        }).toList()..sort((a, b) {
          final aDate = a.scheduledDate!;
          final bDate = b.scheduledDate!;
          final aStart = DateTime(
            aDate.year,
            aDate.month,
            aDate.day,
            a.scheduledHour!,
            a.scheduledMinute ?? 0,
          );
          final bStart = DateTime(
            bDate.year,
            bDate.month,
            bDate.day,
            b.scheduledHour!,
            b.scheduledMinute ?? 0,
          );
          return bStart.compareTo(aStart);
        });
    return scheduled.isEmpty ? null : scheduled.first;
  }

  static DateTime? _scheduledTaskEnd(Task task) {
    final date = task.scheduledDate;
    final hour = task.scheduledHour;
    final duration = task.durationMinutes;
    if (date == null || hour == null || duration == null || duration <= 0) {
      return null;
    }
    return DateTime(
      date.year,
      date.month,
      date.day,
      hour,
      task.scheduledMinute ?? 0,
    ).add(Duration(minutes: duration));
  }

  static List<_TimeInterval> _mergeIntervals(List<_TimeInterval> intervals) {
    if (intervals.isEmpty) return const [];
    final sorted = List<_TimeInterval>.of(intervals)
      ..sort((a, b) => a.start.compareTo(b.start));
    final merged = <_TimeInterval>[];
    var current = sorted.first;
    for (final next in sorted.skip(1)) {
      if (!next.start.isAfter(current.end)) {
        current = _TimeInterval(
          current.start,
          next.end.isAfter(current.end) ? next.end : current.end,
        );
      } else {
        merged.add(current);
        current = next;
      }
    }
    merged.add(current);
    return merged;
  }
}

class _EnergyScore {
  const _EnergyScore(this.score, {this.projectedEnergy, this.taskCost});

  final double score;
  final double? projectedEnergy;
  final double? taskCost;
}

class _TimeInterval {
  const _TimeInterval(this.start, this.end);

  final DateTime start;
  final DateTime end;
}
