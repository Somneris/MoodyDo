// Cubre: la función de puntuación: normalización, pesos, energía, urgencia y hora
// deseada.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/available_slot_generator.dart';
import 'package:moodydo/algorithm/energy_calculator.dart';
import 'package:moodydo/algorithm/slot_scorer.dart';
import 'package:moodydo/models/energy_state.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';

void main() {
  final now = DateTime(2026, 10, 19, 8);
  final scorer = SlotScorer();

  SlotScoreBreakdown evaluate({
    Task? task,
    AvailableSlot? slot,
    UserProfile? profile,
    Iterable<Task> agenda = const [],
    EnergyState? energyState,
    DateTime? at,
    SlotScorer? usingScorer,
  }) => (usingScorer ?? scorer).score(
    task: task ?? _task(),
    slot: slot ?? _slot(),
    profile: profile ?? UserProfile(),
    agenda: agenda,
    now: at ?? now,
    energyState: energyState,
  );

  test('normalizes importance from its current 1-3 range', () {
    expect(evaluate(task: _task(importance: 1)).priority, 0);
    expect(evaluate(task: _task(importance: 2)).priority, 50);
    expect(evaluate(task: _task(importance: 3)).priority, 100);
  });

  test(
    'normalizes satisfaction using its configurable provisional 1-5 range',
    () {
      expect(evaluate(task: _task(satisfaction: 1)).satisfaction, 0);
      expect(evaluate(task: _task(satisfaction: 3)).satisfaction, 50);
      expect(evaluate(task: _task(satisfaction: 5)).satisfaction, 100);
    },
  );

  test(
    'uses neutral satisfaction when missing or outside its configured range',
    () {
      final missing = evaluate(task: _task(satisfaction: null));
      final invalid = evaluate(task: _task(satisfaction: 6));

      expect(missing.satisfaction, SlotScorer.neutralScore);
      expect(invalid.satisfaction, SlotScorer.neutralScore);
      expect(missing.neutralizedInputs, contains('satisfaction'));
      expect(invalid.neutralizedInputs, contains('satisfaction'));
    },
  );

  test('closer deadlines receive higher urgency', () {
    final soon = evaluate(
      task: _task(deadline: now.add(const Duration(days: 1))),
    );
    final later = evaluate(
      task: _task(deadline: now.add(const Duration(days: 6))),
    );

    expect(soon.urgency, greaterThan(later.urgency));
  });

  test('uses neutral urgency when a task has no deadline', () {
    expect(evaluate(task: _task(deadline: null)).urgency, 50);
  });

  test(
    'handles missing task duration without throwing or scoring it valid',
    () {
      final result = evaluate(task: _task(durationMinutes: null));

      expect(result.isTemporallyValid, isFalse);
      expect(result.score, 0);
      expect(result.preferences, 50);
      expect(result.neutralizedInputs, contains('task.durationMinutes'));
    },
  );

  test('energy compatibility reuses projected energy and task cost rules', () {
    final energyScorer = SlotScorer(
      energyCalculator: const EnergyCalculator(
        rules: EnergyRules(
          timeWearPerHour: 0,
          taskCostPerComplexityPoint: 10,
          positiveMoodCostMultiplier: 1,
          neutralMoodCostMultiplier: 1,
          negativeMoodCostMultiplier: 1,
          recoveryPerHour: 0,
        ),
      ),
    );
    final enough = evaluate(
      task: _task(complexity: 2),
      energyState: EnergyState(currentEnergy: 30, updatedAt: now),
      usingScorer: energyScorer,
    );
    final insufficient = evaluate(
      task: _task(complexity: 2),
      energyState: EnergyState(currentEnergy: 10, updatedAt: now),
      usingScorer: energyScorer,
    );

    expect(enough.energyCompatibility, 100);
    expect(enough.projectedEnergy, 30);
    expect(enough.estimatedTaskEnergyCost, 20);
    expect(insufficient.energyCompatibility, 50);
    expect(insufficient.isTemporallyValid, isTrue);
  });

  test(
    'uses neutral energy compatibility when required data is unavailable',
    () {
      final noState = evaluate(task: _task(complexity: 2));
      final noComplexity = evaluate(
        task: _task(complexity: null),
        energyState: EnergyState(currentEnergy: 50, updatedAt: now),
      );

      expect(noState.energyCompatibility, 50);
      expect(noComplexity.energyCompatibility, 50);
      expect(noState.neutralizedInputs, contains('energyState'));
      expect(noComplexity.neutralizedInputs, contains('task.complexity'));
    },
  );

  test('preferred time ranges improve preference compatibility', () {
    final profile = UserProfile(
      preferredTimeRanges: [_range(Weekday.monday, 9 * 60, 12 * 60)],
    );
    final preferred = evaluate(
      profile: profile,
      slot: _slot(start: DateTime(2026, 10, 19, 9)),
    );
    final outside = evaluate(
      profile: profile,
      slot: _slot(start: DateTime(2026, 10, 19, 13)),
    );

    expect(preferred.preferences, 100);
    expect(outside.preferences, 0);
  });

  test('avoided periods reduce, but do not invalidate, preference score', () {
    final profile = UserProfile(
      avoidedTimeRanges: [_range(Weekday.monday, 9 * 60, 10 * 60)],
    );
    final avoided = evaluate(
      profile: profile,
      slot: _slot(start: DateTime(2026, 10, 19, 9)),
    );

    expect(avoided.preferences, 0);
    expect(avoided.isTemporallyValid, isTrue);
    expect(avoided.score, greaterThan(0));
  });

  test('scores distribution preferences from the assigned agenda', () {
    final profile = UserProfile(
      taskDistributionPreferences: const TaskDistributionPreferences(
        spreadTasksAcrossDay: true,
        groupSimilarTasks: true,
      ),
    );
    final agenda = [
      _task(
        id: 'same-category',
        category: 'Estudio',
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 7,
      ),
      _task(
        id: 'other-category',
        category: 'Trabajo',
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 8,
      ),
    ];
    final result = evaluate(
      task: _task(category: 'Estudio'),
      profile: profile,
      agenda: agenda,
    );

    expect(result.preferences, closeTo((100 / 3 + 100) / 2, 0.001));
  });

  test('scores preferred break time from the previous task end', () {
    final profile = UserProfile(
      taskDistributionPreferences: const TaskDistributionPreferences(
        preferredBreakMinutes: 30,
      ),
    );
    final previousTask = _task(
      id: 'previous',
      scheduledDate: DateTime(2026, 10, 19),
      scheduledHour: 8,
      durationMinutes: 60,
    );
    final onPreference = evaluate(
      profile: profile,
      agenda: [previousTask],
      slot: _slot(start: DateTime(2026, 10, 19, 9, 30)),
    );
    final shorterBreak = evaluate(
      profile: profile,
      agenda: [previousTask],
      slot: _slot(start: DateTime(2026, 10, 19, 9, 15)),
    );

    expect(onPreference.preferences, 100);
    expect(shorterBreak.preferences, 50);
  });

  test('returns neutral preferences when the profile has no preferences', () {
    final result = evaluate(profile: UserProfile());

    expect(result.preferences, 50);
    expect(result.neutralizedInputs, contains('profile.preferences'));
  });

  test('does not score an invalid or past deadline slot as valid', () {
    final overdueTask = _task(
      importance: 3,
      satisfaction: 5,
      complexity: 10,
      deadline: now.subtract(const Duration(minutes: 1)),
    );
    final overdue = evaluate(task: overdueTask);
    final pastSlot = evaluate(
      slot: _slot(
        start: now.subtract(const Duration(hours: 1)),
        end: now.subtract(const Duration(minutes: 30)),
      ),
    );

    expect(overdue.isTemporallyValid, isFalse);
    expect(overdue.score, 0);
    expect(overdue.invalidationReason, 'taskWouldMissDeadline');
    expect(pastSlot.isTemporallyValid, isFalse);
    expect(pastSlot.score, 0);
  });

  test('keeps the weighted breakdown consistent with the total', () {
    final result = evaluate(task: _task(importance: 1));
    final weights = scorer.config.weights;
    final expected =
        result.priority * weights.priority +
        result.energyCompatibility * weights.energyCompatibility +
        result.urgency * weights.urgency +
        result.satisfaction * weights.satisfaction +
        result.preferences * weights.preferences +
        result.temporalIntent * weights.temporalIntent +
        result.categoryBalance * weights.categoryBalance;

    expect(result.score, closeTo(expected, 1e-9));
    expect(result.priorityContribution, result.priority * weights.priority);
    expect(
      result.energyContribution,
      result.energyCompatibility * weights.energyCompatibility,
    );
    expect(result.urgencyContribution, result.urgency * weights.urgency);
    expect(
      result.satisfactionContribution,
      result.satisfaction * weights.satisfaction,
    );
    expect(
      result.preferencesContribution,
      result.preferences * weights.preferences,
    );
    expect(
      result.temporalIntentContribution,
      result.temporalIntent * weights.temporalIntent,
    );
    expect(weights.sum, closeTo(1, 1e-9));
  });

  test('clamps overall score and handles invalid importance neutrally', () {
    final result = evaluate(task: _task(importance: 8, satisfaction: 5));

    expect(result.priority, SlotScorer.neutralScore);
    expect(result.neutralizedInputs, contains('importance'));
    expect(result.score, inInclusiveRange(0, 100));
  });

  test('is deterministic for the same inputs and configuration', () {
    final task = _task(importance: 3, satisfaction: 4, complexity: 2);
    final energy = EnergyState(currentEnergy: 45, updatedAt: now);
    final first = evaluate(task: task, energyState: energy);
    final second = evaluate(task: task, energyState: energy);

    expect(second.score, first.score);
    expect(second.energyCompatibility, first.energyCompatibility);
    expect(second.preferences, first.preferences);
  });

  test('rejects weights that do not sum to one', () {
    expect(() => SlotScoringWeights(priority: 0.5), throwsArgumentError);
  });

  group('temporal intent scoring', () {
    final preferredStart = DateTime(2026, 10, 19, 9, 0);

    test('exact match gives maximum score', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart),
      );

      expect(result.temporalIntent, 100);
      expect(result.temporalIntentContribution, closeTo(14, 1e-9)); // 100 * 0.14
    });

    test('within 15 minutes gives high score', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart.add(const Duration(minutes: 10))),
      );

      expect(result.temporalIntent, 90);
    });

    test('within 30 minutes gives good score', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart.add(const Duration(minutes: 25))),
      );

      expect(result.temporalIntent, 75);
    });

    test('within 1 hour gives moderate score', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart.add(const Duration(minutes: 45))),
      );

      expect(result.temporalIntent, 55);
    });

    test('within 2 hours gives low score', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart.add(const Duration(minutes: 90))),
      );

      expect(result.temporalIntent, 35);
    });

    test('within 4 hours gives very low score', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart.add(const Duration(minutes: 180))),
      );

      expect(result.temporalIntent, 20);
    });

    test('beyond 4 hours gives minimal score', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart.add(const Duration(minutes: 300))),
      );

      expect(result.temporalIntent, 10);
    });

    test('no preferredStartAt uses neutral score and neutralizes input', () {
      final result = evaluate(
        task: _task(durationMinutes: 60),
        slot: _slot(start: DateTime(2026, 10, 19, 9)),
      );

      expect(result.temporalIntent, SlotScorer.neutralScore);
      expect(result.neutralizedInputs, contains('task.preferredStartAt'));
    });

    test('works symmetrically for slots before preferred time', () {
      final result = evaluate(
        task: _task(
          preferredStartAt: preferredStart,
          durationMinutes: 60,
        ),
        slot: _slot(start: preferredStart.subtract(const Duration(minutes: 10))),
      );

      expect(result.temporalIntent, 90);
    });
  });
}

Task _task({
  String? id,
  int? importance = 2,
  int? satisfaction = 3,
  int? complexity = 2,
  int? durationMinutes = 60,
  String? category,
  DateTime? deadline,
  DateTime? scheduledDate,
  int? scheduledHour,
  DateTime? preferredStartAt,
  bool isCompleted = false,
}) => Task(
  id: id,
  title: 'Tarea de prueba',
  importance: importance,
  satisfaction: satisfaction,
  complexity: complexity,
  category: category,
  deadline: deadline,
  durationMinutes: durationMinutes,
  scheduledDate: scheduledDate,
  scheduledHour: scheduledHour,
  preferredStartAt: preferredStartAt,
  isCompleted: isCompleted,
);

AvailableSlot _slot({DateTime? start, DateTime? end}) => AvailableSlot(
  start: start ?? DateTime(2026, 10, 19, 9),
  end: end ?? DateTime(2026, 10, 19, 12),
);

WeeklyTimeRange _range(Weekday weekday, int start, int end) => WeeklyTimeRange(
  weekdays: {weekday},
  startMinuteOfDay: start,
  endMinuteOfDay: end,
);
