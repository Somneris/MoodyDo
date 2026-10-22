import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/schedule_recommendation_engine.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';

void main() {
  final now = DateTime(2026, 10, 19, 8);
  final task = Task(
    id: 'draft',
    title: 'Preparar entrega',
    durationMinutes: 60,
    importance: 2,
    satisfaction: 3,
  );

  test('returns up to three distinct valid options sorted by score', () {
    final engine = ScheduleRecommendationEngine(
      candidateStep: const Duration(minutes: 30),
      minimumStartSeparation: const Duration(hours: 1),
    );
    final profile = UserProfile(
      usualAvailability: [_range(Weekday.monday, 9 * 60, 13 * 60)],
      preferredTimeRanges: [_range(Weekday.monday, 9 * 60, 10 * 60)],
    );

    final recommendations = engine.recommend(
      task: task,
      profile: profile,
      agenda: const [],
      now: now,
    );

    expect(recommendations, hasLength(3));
    expect(
      recommendations.map((option) => option.slot.start).toSet(),
      hasLength(3),
    );
    expect(
      recommendations[0].breakdown.score,
      greaterThanOrEqualTo(recommendations[1].breakdown.score),
    );
    expect(
      recommendations[1].breakdown.score,
      greaterThanOrEqualTo(recommendations[2].breakdown.score),
    );
    expect(recommendations.first.slot.start, DateTime(2026, 10, 19, 9));
    expect(
      recommendations.every((option) => option.breakdown.isTemporallyValid),
      isTrue,
    );
    expect(
      recommendations.every((option) => option.explanation.isNotEmpty),
      isTrue,
    );
  });

  test('returns no recommendations when availability is not configured', () {
    final recommendations = ScheduleRecommendationEngine().recommend(
      task: task,
      profile: UserProfile(),
      agenda: const [],
      now: now,
    );

    expect(recommendations, isEmpty);
  });

  test('does not return slots that cannot finish before the deadline', () {
    final recommendations = ScheduleRecommendationEngine().recommend(
      task: Task(
        id: 'draft',
        title: 'Preparar entrega',
        durationMinutes: 60,
        deadline: DateTime(2026, 10, 19, 9, 30),
      ),
      profile: UserProfile(
        usualAvailability: [_range(Weekday.monday, 9 * 60, 12 * 60)],
      ),
      agenda: const [],
      now: now,
    );

    expect(recommendations, isEmpty);
  });

  test('returns best recommendation with role label when no user preference', () {
    final engine = ScheduleRecommendationEngine(
      candidateStep: const Duration(minutes: 30),
      minimumStartSeparation: const Duration(hours: 1),
    );
    final profile = UserProfile(
      usualAvailability: [_range(Weekday.monday, 9 * 60, 13 * 60)],
      preferredTimeRanges: [_range(Weekday.monday, 9 * 60, 10 * 60)],
    );

    final recommendations = engine.recommend(
      task: task,
      profile: profile,
      agenda: const [],
      now: now,
    );

    expect(recommendations.first.role, RecommendationRole.best);
    expect(recommendations.first.roleLabel, 'Recomendada');
  });

  test('includes user proposal as separate role when preferredStartAt provided and valid', () {
    final engine = ScheduleRecommendationEngine(
      candidateStep: const Duration(minutes: 30),
      minimumStartSeparation: const Duration(hours: 1),
    );
    final profile = UserProfile(
      usualAvailability: [_range(Weekday.monday, 9 * 60, 13 * 60)],
      preferredTimeRanges: [_range(Weekday.monday, 9 * 60, 10 * 60)],
    );
    // User prefers 11:00 - different from algorithm's top pick (9:00)
    final preferredStart = DateTime(2026, 10, 19, 11, 0);
    final taskWithPreference = Task(
      id: 'draft',
      title: 'Preparar entrega',
      durationMinutes: 60,
      importance: 2,
      satisfaction: 3,
      preferredStartAt: preferredStart,
    );

    final recommendations = engine.recommend(
      task: taskWithPreference,
      profile: profile,
      agenda: const [],
      now: now,
    );

    // Should have best (9:00) + alternative (10:00 or 10:30) + user proposal (11:00) = 3
    expect(recommendations.length, 3);
    final userProposal = recommendations.firstWhere((r) => r.role == RecommendationRole.userProposal);
    expect(userProposal.roleLabel, 'Tu propuesta');
    expect(userProposal.slot.start, preferredStart);
    expect(userProposal.userProposalConflict, false);
    expect(userProposal.userProposalAdjusted, false);
  });

  test('user proposal matches best recommendation shows combined label', () {
    final engine = ScheduleRecommendationEngine(
      candidateStep: const Duration(minutes: 30),
      minimumStartSeparation: const Duration(hours: 1),
    );
    final profile = UserProfile(
      usualAvailability: [_range(Weekday.monday, 9 * 60, 13 * 60)],
      preferredTimeRanges: [_range(Weekday.monday, 9 * 60, 10 * 60)],
    );
    // Preferred time aligns with highest scoring slot (9:00)
    final preferredStart = DateTime(2026, 10, 19, 9, 0);
    final taskWithPreference = Task(
      id: 'draft',
      title: 'Preparar entrega',
      durationMinutes: 60,
      importance: 2,
      satisfaction: 3,
      preferredStartAt: preferredStart,
    );

    final recommendations = engine.recommend(
      task: taskWithPreference,
      profile: profile,
      agenda: const [],
      now: now,
    );

    // Should have best (with user proposal note) + up to 2 alternatives = 3
    expect(recommendations.length, 3);
    expect(recommendations.first.role, RecommendationRole.best);
    expect(recommendations.first.explanation, contains('Tu propuesta coincide'));
    expect(recommendations.any((r) => r.role == RecommendationRole.userProposal), isFalse);
  });

  test('user proposal with conflict shows adjusted slot and conflict flag', () {
    final engine = ScheduleRecommendationEngine(
      candidateStep: const Duration(minutes: 30),
      minimumStartSeparation: const Duration(hours: 1),
    );
    final profile = UserProfile(
      usualAvailability: [_range(Weekday.monday, 9 * 60, 13 * 60)],
      preferredTimeRanges: [_range(Weekday.monday, 9 * 60, 10 * 60)],
    );
    // Existing task at 11:00-12:00
    final existingTask = Task(
      id: 'existing',
      title: 'Reunión',
      durationMinutes: 60,
      scheduledDate: DateTime(2026, 10, 19),
      scheduledHour: 11,
      scheduledMinute: 0,
    );
    // User wants 11:30 (conflicts with existing)
    final preferredStart = DateTime(2026, 10, 19, 11, 30);
    final taskWithPreference = Task(
      id: 'draft',
      title: 'Preparar entrega',
      durationMinutes: 60,
      importance: 2,
      satisfaction: 3,
      preferredStartAt: preferredStart,
    );

    final recommendations = engine.recommend(
      task: taskWithPreference,
      profile: profile,
      agenda: [existingTask],
      now: now,
    );

    final userProposal = recommendations.firstWhere((r) => r.role == RecommendationRole.userProposal);
    expect(userProposal.userProposalConflict, true);
    expect(userProposal.userProposalAdjusted, true);
    // Adjusted slot should not conflict (e.g., 9:00, 10:00, or 12:00)
    expect(userProposal.slot.start.hour, isNot(11));
    // Original proposal preserved for explanation
    expect(userProposal.originalUserProposal?.start, preferredStart);
  });

  test('user proposal impossible returns conflict explanation without selectable slot', () {
    final engine = ScheduleRecommendationEngine(
      candidateStep: const Duration(minutes: 30),
      minimumStartSeparation: const Duration(hours: 1),
    );
    final profile = UserProfile(
      usualAvailability: [_range(Weekday.monday, 9 * 60, 10 * 60)], // Only 9-10 available
    );
    // User wants 14:00 (outside availability)
    final preferredStart = DateTime(2026, 10, 19, 14, 0);
    final taskWithPreference = Task(
      id: 'draft',
      title: 'Preparar entrega',
      durationMinutes: 60,
      importance: 2,
      satisfaction: 3,
      preferredStartAt: preferredStart,
    );

    final recommendations = engine.recommend(
      task: taskWithPreference,
      profile: profile,
      agenda: const [],
      now: now,
    );

    final userProposal = recommendations.firstWhere((r) => r.role == RecommendationRole.userProposal);
    expect(userProposal.userProposalConflict, true);
    expect(userProposal.userProposalAdjusted, false);
    // The user proposal slot should be the original (unadjusted) but marked as conflict
    expect(userProposal.slot.start, preferredStart);
    expect(userProposal.explanation, contains('conflicto'));
  });
}

WeeklyTimeRange _range(Weekday weekday, int start, int end) => WeeklyTimeRange(
  weekdays: {weekday},
  startMinuteOfDay: start,
  endMinuteOfDay: end,
);
