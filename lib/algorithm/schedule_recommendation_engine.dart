import 'available_slot_generator.dart';
import 'slot_scorer.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

enum RecommendationRole {
  best,           // A. Mejor recomendación del algoritmo
  alternative,    // B. Alternativa razonable
  userProposal,   // C. Propuesta del usuario (preferredStartAt)
}

class ScheduleRecommendation {
  const ScheduleRecommendation({
    required this.slot,
    required this.breakdown,
    required this.explanation,
    required this.role,
    this.userProposalConflict = false,
    this.userProposalAdjusted = false,
    this.originalUserProposal,
  });

  final AvailableSlot slot;
  final SlotScoreBreakdown breakdown;
  final String explanation;
  final RecommendationRole role;
  final bool userProposalConflict;
  final bool userProposalAdjusted;
  final AvailableSlot? originalUserProposal;

  bool get isUserProposal => role == RecommendationRole.userProposal;
  bool get isBest => role == RecommendationRole.best;
  bool get isAlternative => role == RecommendationRole.alternative;

  String get roleLabel {
    switch (role) {
      case RecommendationRole.best:
        return 'Recomendada';
      case RecommendationRole.alternative:
        return 'Alternativa';
      case RecommendationRole.userProposal:
        return 'Tu propuesta';
    }
  }

  // Role color as ARGB int for platform independence (UI layer converts to Color)
  int get roleColorArgb {
    switch (role) {
      case RecommendationRole.best:
        return 0xFF329B61; // greenDeep
      case RecommendationRole.alternative:
        return 0xFF4C91C2; // blueDeep
      case RecommendationRole.userProposal:
        return 0xFFCE7437; // amber/orange
    }
  }
}

class ScheduleRecommendationEngine {
  ScheduleRecommendationEngine({
    this.slotGenerator = const AvailableSlotGenerator(),
    SlotScorer? slotScorer,
    this.candidateStep = const Duration(minutes: 30),
    this.minimumStartSeparation = const Duration(hours: 1),
    this.maximumRecommendations = 3,
  }) : slotScorer = slotScorer ?? SlotScorer(),
       assert(candidateStep > Duration.zero),
       assert(minimumStartSeparation >= Duration.zero),
       assert(maximumRecommendations > 0);

  final AvailableSlotGenerator slotGenerator;
  final SlotScorer slotScorer;
  final Duration candidateStep;
  final Duration minimumStartSeparation;
  final int maximumRecommendations;

  List<ScheduleRecommendation> recommend({
    required Task task,
    required UserProfile profile,
    required Iterable<Task> agenda,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final agendaTasks = agenda.toList(growable: false);
    final freeWindows = slotGenerator.generate(
      task: task,
      profile: profile,
      agenda: agendaTasks,
      now: now,
    );
    final durationMinutes = task.durationMinutes;
    if (durationMinutes == null || durationMinutes <= 0) {
      return const [];
    }

    // Step 1: Generate all valid candidates with scores
    final candidates = <_ScoredCandidate>[];
    final seenStarts = <DateTime>{};
    for (final freeWindow in freeWindows) {
      for (
        var start = freeWindow.start;
        !start.add(Duration(minutes: durationMinutes)).isAfter(freeWindow.end);
        start = start.add(candidateStep)
      ) {
        if (!seenStarts.add(start)) continue;
        final candidateSlot = AvailableSlot(
          start: start,
          end: start.add(Duration(minutes: durationMinutes)),
        );
        final breakdown = slotScorer.score(
          task: task,
          slot: candidateSlot,
          profile: profile,
          agenda: agendaTasks,
          now: now,
          energyState: energyState,
        );
        if (!breakdown.isTemporallyValid) continue;
        candidates.add(_ScoredCandidate(
          slot: candidateSlot,
          breakdown: breakdown,
          explanation: _explanation(breakdown, task, candidateSlot),
        ));
      }
    }

    if (candidates.isEmpty) return const [];

    // Sort by score descending, then by start time
    candidates.sort((a, b) {
      final scoreOrder = b.breakdown.score.compareTo(a.breakdown.score);
      return scoreOrder != 0 ? scoreOrder : a.slot.start.compareTo(b.slot.start);
    });

    // Step 2: Identify user's preferred slot (if any)
    _UserProposalResult? userProposalResult;
    if (task.preferredStartAt != null) {
      userProposalResult = _evaluateUserProposal(
        task: task,
        preferredStart: task.preferredStartAt!,
        durationMinutes: durationMinutes,
        freeWindows: freeWindows,
        candidates: candidates,
        profile: profile,
        agendaTasks: agendaTasks,
        now: now,
        energyState: energyState,
      );
    }

    // Step 3: Select best algorithm recommendation (Role A)
    final bestCandidate = candidates.first;
    final selected = <ScheduleRecommendation>[
      ScheduleRecommendation(
        slot: bestCandidate.slot,
        breakdown: bestCandidate.breakdown,
        explanation: bestCandidate.explanation,
        role: RecommendationRole.best,
      ),
    ];

    // Step 4: Add user proposal (Role C) early if valid and distinct from best
    AvailableSlot? userProposalSlot;
    bool userProposalAdded = false;
    if (userProposalResult != null) {
      // userProposalSlot is never null here because originalSlot is always non-null
      userProposalSlot = userProposalResult.adjustedSlot ?? userProposalResult.originalSlot;
      final isDuplicateOfBest =
          bestCandidate.slot.start == userProposalSlot.start &&
          bestCandidate.slot.end == userProposalSlot.end;

      if (!isDuplicateOfBest && userProposalResult.adjustedSlot != null) {
        // Valid adjusted proposal - add it now so alternatives avoid it
        final userProposalBreakdown = slotScorer.score(
          task: task,
          slot: userProposalSlot,
          profile: profile,
          agenda: agendaTasks,
          now: now,
          energyState: energyState,
        );
        final userProposalExplanation = _explanation(
          userProposalBreakdown,
          task,
          userProposalSlot,
          isUserProposal: true,
          hasConflict: userProposalResult.hasConflict,
          wasAdjusted: userProposalResult.wasAdjusted,
        );
        selected.add(
          ScheduleRecommendation(
            slot: userProposalSlot,
            breakdown: userProposalBreakdown,
            explanation: userProposalExplanation,
            role: RecommendationRole.userProposal,
            userProposalConflict: userProposalResult.hasConflict,
            userProposalAdjusted: userProposalResult.wasAdjusted,
            originalUserProposal: userProposalResult.originalSlot,
          ),
        );
        userProposalAdded = true;
      } else if (isDuplicateOfBest) {
        // User proposal coincides with best - enhance best's explanation
        selected[0] = ScheduleRecommendation(
          slot: selected[0].slot,
          breakdown: selected[0].breakdown,
          explanation: '${selected[0].explanation} Tu propuesta coincide con la recomendación del algoritmo.',
          role: RecommendationRole.best,
          userProposalConflict: false,
          userProposalAdjusted: false,
          originalUserProposal: userProposalResult.originalSlot,
        );
        userProposalAdded = true; // Considered handled
      }
      // If userProposalResult.adjustedSlot == null (impossible), we'll handle it after alternatives
    }

    // Step 5: Select reasonable alternatives (Role B) - separated from ALL selected so far
    final maxAlternatives = maximumRecommendations - selected.length;
    for (final candidate in candidates.skip(1)) {
      if (selected.where((r) => r.role == RecommendationRole.alternative).length >= maxAlternatives) {
        break;
      }
      final sufficientlySeparated = selected.every(
        (existing) =>
            candidate.slot.start.difference(existing.slot.start).abs() >=
            minimumStartSeparation,
      );
      if (!sufficientlySeparated) continue;
      selected.add(
        ScheduleRecommendation(
          slot: candidate.slot,
          breakdown: candidate.breakdown,
          explanation: candidate.explanation,
          role: RecommendationRole.alternative,
        ),
      );
    }

    // Step 6: Handle impossible user proposal (conflict, no adjustment)
    if (userProposalResult != null && !userProposalAdded) {
      // This means original proposal had conflict and no valid adjustment
      // Add it as a non-selectable conflict indicator (still show for transparency)
      final userProposalSlot = userProposalResult.originalSlot;
      final userProposalBreakdown = slotScorer.score(
        task: task,
        slot: userProposalSlot,
        profile: profile,
        agenda: agendaTasks,
        now: now,
        energyState: energyState,
      );
      final userProposalExplanation = _explanation(
        userProposalBreakdown,
        task,
        userProposalSlot,
        isUserProposal: true,
        hasConflict: true,
        wasAdjusted: false,
      );
      selected.add(
        ScheduleRecommendation(
          slot: userProposalSlot,
          breakdown: userProposalBreakdown,
          explanation: userProposalExplanation,
          role: RecommendationRole.userProposal,
          userProposalConflict: true,
          userProposalAdjusted: false,
          originalUserProposal: userProposalResult.originalSlot,
        ),
      );
    }

    // Limit to maximumRecommendations
    if (selected.length > maximumRecommendations) {
      return List.unmodifiable(selected.take(maximumRecommendations));
    }
    return List.unmodifiable(selected);
  }

  static _UserProposalResult? _evaluateUserProposal({
    required Task task,
    required DateTime preferredStart,
    required int durationMinutes,
    required List<AvailableSlot> freeWindows,
    required List<_ScoredCandidate> candidates,
    required UserProfile profile,
    required List<Task> agendaTasks,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final preferredEnd = preferredStart.add(Duration(minutes: durationMinutes));
    final originalSlot = AvailableSlot(start: preferredStart, end: preferredEnd);

    // Check if the original proposal fits in the user's USUAL AVAILABILITY (raw, before subtracting tasks)
    // This determines if the preferred time is "within availability" vs "impossible"
    bool fitsInUsualAvailability = false;
    for (final range in profile.usualAvailability) {
      final weekday = _weekdayFromDateTime(preferredStart);
      if (!range.weekdays.contains(weekday)) continue;
      final startMinutes = preferredStart.hour * 60 + preferredStart.minute;
      final endMinutes = startMinutes + durationMinutes;
      if (startMinutes >= range.startMinuteOfDay && endMinutes <= range.endMinuteOfDay) {
        fitsInUsualAvailability = true;
        break;
      }
    }

    // Also check if it conflicts with any scheduled task
    bool hasConflict = false;
    for (final scheduledTask in agendaTasks) {
      if (scheduledTask.isCompleted) continue;
      final taskStart = scheduledTask.scheduledDate != null && scheduledTask.scheduledHour != null
          ? DateTime(
              scheduledTask.scheduledDate!.year,
              scheduledTask.scheduledDate!.month,
              scheduledTask.scheduledDate!.day,
              scheduledTask.scheduledHour!,
              scheduledTask.scheduledMinute ?? 0,
            )
          : null;
      if (taskStart == null) continue;
      final taskEnd = scheduledTask.durationMinutes != null && scheduledTask.durationMinutes! > 0
          ? taskStart.add(Duration(minutes: scheduledTask.durationMinutes!))
          : taskStart.add(const Duration(hours: 1));
      if (preferredStart.isBefore(taskEnd) && preferredEnd.isAfter(taskStart)) {
        hasConflict = true;
        break;
      }
    }

    if (fitsInUsualAvailability) {
      if (!hasConflict) {
        // Within availability and no conflict -> valid
        return _UserProposalResult(
          originalSlot: originalSlot,
          adjustedSlot: originalSlot,
          hasConflict: false,
          wasAdjusted: false,
        );
      }

      // Within availability but conflicts with a task -> try to find nearby adjustment
      final adjustedSlot = _findNearestValidSlot(
        preferredStart: preferredStart,
        durationMinutes: durationMinutes,
        freeWindows: freeWindows,
        agendaTasks: agendaTasks,
      );

      if (adjustedSlot != null) {
        return _UserProposalResult(
          originalSlot: originalSlot,
          adjustedSlot: adjustedSlot,
          hasConflict: true,
          wasAdjusted: true,
        );
      }

      // Conflict but no adjustment possible
      return _UserProposalResult(
        originalSlot: originalSlot,
        adjustedSlot: null,
        hasConflict: true,
        wasAdjusted: false,
      );
    }

    // Preferred time is OUTSIDE usual availability -> no adjustment, show as impossible
    return _UserProposalResult(
      originalSlot: originalSlot,
      adjustedSlot: null,
      hasConflict: true,
      wasAdjusted: false,
    );
  }

  static Weekday _weekdayFromDateTime(DateTime dt) {
    return Weekday.values[dt.weekday - 1];
  }

  static AvailableSlot? _findNearestValidSlot({
    required DateTime preferredStart,
    required int durationMinutes,
    required List<AvailableSlot> freeWindows,
    required List<Task> agendaTasks,
  }) {
    AvailableSlot? bestSlot;
    int bestDiffMinutes = 999999;

    for (final window in freeWindows) {
      // Search forward and backward from preferred start within this window
      final windowStart = window.start;
      final windowEnd = window.end;
      final requiredDuration = Duration(minutes: durationMinutes);

      // Try start times at candidateStep intervals within the window
      for (var start = windowStart;
          !start.add(requiredDuration).isAfter(windowEnd);
          start = start.add(const Duration(minutes: 30))) {
        final end = start.add(requiredDuration);

        // Check conflict with agenda
        bool hasConflict = false;
        for (final scheduledTask in agendaTasks) {
          if (scheduledTask.isCompleted) continue;
          final taskStart = scheduledTask.scheduledDate != null && scheduledTask.scheduledHour != null
              ? DateTime(
                  scheduledTask.scheduledDate!.year,
                  scheduledTask.scheduledDate!.month,
                  scheduledTask.scheduledDate!.day,
                  scheduledTask.scheduledHour!,
                  scheduledTask.scheduledMinute ?? 0,
                )
              : null;
          if (taskStart == null) continue;
          final taskEnd = scheduledTask.durationMinutes != null && scheduledTask.durationMinutes! > 0
              ? taskStart.add(Duration(minutes: scheduledTask.durationMinutes!))
              : taskStart.add(const Duration(hours: 1));
          if (start.isBefore(taskEnd) && end.isAfter(taskStart)) {
            hasConflict = true;
            break;
          }
        }
        if (hasConflict) continue;

        final diffMinutes = start.difference(preferredStart).inMinutes.abs();
        if (diffMinutes < bestDiffMinutes) {
          bestDiffMinutes = diffMinutes;
          bestSlot = AvailableSlot(start: start, end: end);
        }
      }
    }

    return bestSlot;
  }

  static String _explanation(
    SlotScoreBreakdown score,
    Task task,
    AvailableSlot slot, {
    bool isUserProposal = false,
    bool hasConflict = false,
    bool wasAdjusted = false,
  }) {
    final reasons = <String>[];

    if (isUserProposal) {
      if (hasConflict && wasAdjusted) {
        reasons.add('ajustado desde tu hora preferida por un conflicto');
      } else if (hasConflict && !wasAdjusted) {
        return 'Tu horario preferido tiene un conflicto y no hay ajuste cercano viable.';
      } else {
        reasons.add('coincide con tu hora preferida');
      }
    } else {
      if (score.priority >= 66) {
        reasons.add('prioridad alta');
      } else if (score.priority >= 33) {
        reasons.add('prioridad media');
      }
      if (score.energyCompatibility >= 75 && score.projectedEnergy != null) {
        reasons.add('energía estimada suficiente');
      } else if (score.energyCompatibility < 40 && score.projectedEnergy != null) {
        reasons.add('demanda energética moderada para ese momento');
      }
      if (score.urgency >= 70) reasons.add('deadline cercano');
      if (score.preferences >= 75) reasons.add('coincide con tus preferencias');
      if (score.temporalIntent >= 75) reasons.add('cerca de tu hora preferida');
    }

    if (reasons.isEmpty) return 'Horario factible según tu disponibilidad.';
    return 'Conveniente por ${reasons.take(2).join(' y ')}.';
  }
}

class _ScoredCandidate {
  const _ScoredCandidate({
    required this.slot,
    required this.breakdown,
    required this.explanation,
  });

  final AvailableSlot slot;
  final SlotScoreBreakdown breakdown;
  final String explanation;
}

class _UserProposalResult {
  const _UserProposalResult({
    required this.originalSlot,
    this.adjustedSlot,
    required this.hasConflict,
    required this.wasAdjusted,
  });

  final AvailableSlot originalSlot;
  final AvailableSlot? adjustedSlot;
  final bool hasConflict;
  final bool wasAdjusted;
}
