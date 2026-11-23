// Cubre: el aprendizaje por franja: muestras, duplicados y límites del ajuste.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/aprendizaje_por_franja.dart';
import 'package:moodydo/algoritmo/espacios_libres.dart';
import 'package:moodydo/algoritmo/nota_de_un_horario.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';

void main() {
  const learning = ProfileLearning();
  final base = DateTime(2026, 10, 19, 10);

  Task attempt(int n, {String category = 'Estudio', int hour = 10}) => Task(
    id: 'task-$n',
    title: 'Sesión $n',
    category: category,
    durationMinutes: 60,
    scheduledDate: DateTime(2026, 10, 19 + n),
    scheduledHour: hour,
    feedbackEventId: 'event-$n',
  );

  UserProfile feed(
    UserProfile profile,
    int count, {
    TaskEnergyFeedback feedback = TaskEnergyFeedback.good,
    TaskAttemptOutcome outcome = TaskAttemptOutcome.completed,
    int start = 0,
    int? actualDuration,
  }) {
    var current = profile;
    for (var i = start; i < start + count; i++) {
      current = learning
          .processFeedback(
            task: attempt(i),
            profile: current,
            energyFeedback: feedback,
            actualDurationMinutes: actualDuration,
            outcome: outcome,
            now: base.add(Duration(days: i)),
          )
          .profile;
    }
    return current;
  }

  test('records the first observation and marks it as processed', () {
    final result = learning.processFeedback(
      task: attempt(0),
      profile: UserProfile(),
      energyFeedback: TaskEnergyFeedback.good,
      now: base,
    );

    expect(result.hasChanges, isTrue);
    final history = result.profile.history;
    expect(history.taskTimeCompatibility.single.sampleCount, 1);
    expect(history.processedFeedbackIds, ['event-0']);
    expect(history.completionBehavior!.completedTaskCount, 1);
    expect(result.adjustments, isEmpty, reason: 'aún no hay 3 observaciones');
  });

  test('duplicate feedback is ignored', () {
    final once = feed(UserProfile(), 1);
    final twice = learning.processFeedback(
      task: attempt(0),
      profile: once,
      energyFeedback: TaskEnergyFeedback.good,
      now: base,
    );

    expect(twice.hasChanges, isFalse);
    expect(twice.profile.history.taskTimeCompatibility.single.sampleCount, 1);
    expect(twice.profile.history.completionBehavior!.completedTaskCount, 1);
  });

  test('counts completed and incomplete attempts separately', () {
    var profile = feed(UserProfile(), 2);
    profile = feed(
      profile,
      1,
      start: 2,
      outcome: TaskAttemptOutcome.interrupted,
    );
    profile = feed(profile, 1, start: 3, outcome: TaskAttemptOutcome.postponed);
    final behavior = profile.history.completionBehavior!;
    expect(behavior.completedTaskCount, 2);
    expect(behavior.incompleteTaskCount, 2);
  });

  test('after the threshold each update and the total drift are bounded', () {
    var profile = feed(UserProfile(), 3);
    final learned = profile.history.taskTimeCompatibility.single.compatibility;
    expect(learned, closeTo(1.0, 1e-9));

    profile = feed(profile, 1, start: 3, feedback: TaskEnergyFeedback.bad);
    final afterOne = profile.history.taskTimeCompatibility.single.compatibility;
    expect(learned - afterOne, closeTo(0.05, 1e-9));

    profile = feed(profile, 20, start: 4, feedback: TaskEnergyFeedback.bad);
    final afterMany = profile.history.taskTimeCompatibility.single.compatibility;
    expect(learned - afterMany, closeTo(0.20, 1e-9));

    final adjustment = profile.history.feedbackAdjustments.firstWhere(
      (a) => a.type == ProfileAdjustmentType.preferredTime,
    );
    expect(adjustment.adjustment, closeTo(-0.20, 1e-9));
    expect(
      profile.history.feedbackAdjustments
          .where((a) => a.type == ProfileAdjustmentType.preferredTime),
      hasLength(1),
      reason: 'un ajuste acumulado por objetivo, sin duplicados',
    );
  });

  test('duration history compares estimated and actual minutes', () {
    final profile = feed(UserProfile(), 2, actualDuration: 90);
    final duration = profile.history.durationHistory.single;
    expect(duration.averageEstimatedMinutes, 60);
    expect(duration.averageActualMinutes, 90);
    expect(duration.sampleCount, 2);
  });

  test('learned history influences slot scoring once established', () {
    final scorer = SlotScorer();
    final draft = Task(id: 'new', title: 'Nueva', category: 'Estudio', durationMinutes: 60);
    final slot = AvailableSlot(
      start: DateTime(2026, 11, 2, 10),
      end: DateTime(2026, 11, 2, 11),
    );

    double score(UserProfile profile) => scorer
        .score(
          task: draft,
          slot: slot,
          profile: profile,
          agenda: const [],
          now: DateTime(2026, 11, 1),
        )
        .score;

    final neutral = score(UserProfile());
    final fewSamples = score(feed(UserProfile(), 2, feedback: TaskEnergyFeedback.bad));
    final good = score(feed(UserProfile(), 3));
    final bad = score(feed(UserProfile(), 3, feedback: TaskEnergyFeedback.bad));

    expect(fewSamples, neutral, reason: 'menos de 3 muestras no influyen');
    expect(good, greaterThan(neutral));
    expect(bad, lessThan(neutral));
    // El peso de preferencias (10%) limita el efecto del aprendizaje.
    expect((good - bad).abs(), lessThanOrEqualTo(10));
  });

  test('feedback key is stable for the same attempt', () {
    final task = Task(id: 'x', title: 'X');
    final at = DateTime.utc(2026, 10, 19, 10);
    expect(
      ProfileLearning.feedbackKey(task, at),
      ProfileLearning.feedbackKey(task, at),
    );
  });
}
