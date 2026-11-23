// Cubre: el replanificador: posponer, interrumpir, conflictos y tareas fijas que
// nunca se mueven.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/mover_actividades.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';

void main() {
  final now = DateTime(2026, 10, 19, 8); // lunes
  final profile = UserProfile(
    usualAvailability: [
      WeeklyTimeRange(
        weekdays: Weekday.values.toSet(),
        startMinuteOfDay: 9 * 60,
        endMinuteOfDay: 18 * 60,
      ),
    ],
    fixedRoutines: [
      FixedRoutine(
        name: 'Almuerzo',
        timeRange: WeeklyTimeRange(
          weekdays: Weekday.values.toSet(),
          startMinuteOfDay: 12 * 60,
          endMinuteOfDay: 13 * 60,
        ),
      ),
    ],
  );

  Task scheduled(
    String id,
    int hour, {
    int duration = 60,
    TaskSchedulingFlexibility flexibility =
        TaskSchedulingFlexibility.reprogrammable,
    DateTime? day,
  }) => Task(
    id: id,
    title: 'Tarea $id',
    durationMinutes: duration,
    scheduledDate: day ?? DateTime(2026, 10, 19),
    scheduledHour: hour,
    scheduledMinute: 0,
    schedulingFlexibility: flexibility,
  );

  bool overlaps(Task a, Task b) =>
      a.scheduledStart!.isBefore(b.scheduledEnd!) &&
      a.scheduledEnd!.isAfter(b.scheduledStart!);

  List<Task> apply(List<Task> agenda, ReplanningProposal proposal) => [
    for (final task in agenda)
      proposal.changes.any((c) => c.taskId == task.id)
          ? task.withoutSchedule().scheduledAt(
              proposal.changes.firstWhere((c) => c.taskId == task.id).newSlot.start,
            )
          : task,
  ];

  group('postponed', () {
    test('moves the postponed task itself to a later free slot', () {
      final postponed = scheduled('p', 9);
      final agenda = [postponed, scheduled('a', 10), scheduled('b', 11)];

      final proposal = AgendaReplanner().replan(
        triggerTask: postponed,
        trigger: ReplanningTrigger.postponed,
        agenda: agenda,
        profile: profile,
        now: now,
      );

      expect(proposal.isValid, isTrue, reason: proposal.validationError);
      expect(proposal.changes, hasLength(1));
      final change = proposal.changes.single;
      expect(change.taskId, 'p');
      expect(change.newSlot.start.isBefore(DateTime(2026, 10, 19, 10)), isFalse);
      expect(change.isFixed, isFalse);
    });

    test('does not introduce conflicts with other tasks or routines', () {
      final postponed = scheduled('p', 9);
      final agenda = [
        postponed,
        scheduled('a', 10),
        scheduled('b', 11),
        scheduled('c', 13, flexibility: TaskSchedulingFlexibility.fixed),
        scheduled('d', 14),
      ];

      final proposal = AgendaReplanner().replan(
        triggerTask: postponed,
        trigger: ReplanningTrigger.postponed,
        agenda: agenda,
        profile: profile,
        now: now,
      );

      final result = apply(agenda, proposal);
      final moved = result.firstWhere((t) => t.id == 'p');
      for (final other in result.where((t) => t.id != 'p')) {
        expect(overlaps(moved, other), isFalse, reason: 'choca con ${other.id}');
      }
      expect(moved.scheduledStart!.hour, isNot(12));
    });

    test('never moves other fixed tasks and flags a fixed trigger', () {
      final fixedTrigger = scheduled(
        'p',
        9,
        flexibility: TaskSchedulingFlexibility.fixed,
      );
      final otherFixed = scheduled(
        'f',
        10,
        flexibility: TaskSchedulingFlexibility.fixed,
      );
      final proposal = AgendaReplanner().replan(
        triggerTask: fixedTrigger,
        trigger: ReplanningTrigger.postponed,
        agenda: [fixedTrigger, otherFixed],
        profile: profile,
        now: now,
      );

      expect(proposal.changes.map((c) => c.taskId), ['p']);
      expect(proposal.movesFixedTask, isTrue);
      expect(proposal.changes.single.isFixed, isTrue);
    });

    test('reports no viable slot instead of inventing one', () {
      final full = UserProfile(
        usualAvailability: [
          WeeklyTimeRange(
            weekdays: {Weekday.monday},
            startMinuteOfDay: 9 * 60,
            endMinuteOfDay: 10 * 60,
          ),
        ],
      );
      final postponed = scheduled('p', 9);
      final proposal = AgendaReplanner().replan(
        triggerTask: postponed,
        trigger: ReplanningTrigger.postponed,
        agenda: [
          postponed,
          // Los lunes siguientes también están ocupados.
          for (var week = 1; week <= 2; week++)
            scheduled(
              'busy$week',
              9,
              flexibility: TaskSchedulingFlexibility.fixed,
              day: DateTime(2026, 10, 19 + 7 * week),
            ),
        ],
        profile: full,
        now: now,
      );

      expect(proposal.isValid, isFalse);
      expect(proposal.hasChanges, isFalse);
      expect(proposal.validationError, isNotNull);
    });
  });

  test('interrupted task can be resumed from now', () {
    final interrupted = scheduled('i', 9);
    final proposal = AgendaReplanner().replan(
      triggerTask: interrupted,
      trigger: ReplanningTrigger.interrupted,
      agenda: [interrupted],
      profile: profile,
      now: DateTime(2026, 10, 19, 9, 20),
    );

    expect(proposal.isValid, isTrue);
    expect(
      proposal.changes.single.newSlot.start.isBefore(
        DateTime(2026, 10, 19, 9, 20),
      ),
      isFalse,
    );
  });

  group('conflict', () {
    test('moves overlapping reprogrammable tasks without new conflicts', () {
      final trigger = scheduled('t', 10, flexibility: TaskSchedulingFlexibility.fixed);
      final agenda = [trigger, scheduled('a', 10), scheduled('b', 10, duration: 30)];

      final proposal = AgendaReplanner().replan(
        triggerTask: trigger,
        trigger: ReplanningTrigger.conflict,
        agenda: agenda,
        profile: profile,
        now: now,
      );

      expect(proposal.isValid, isTrue, reason: proposal.validationError);
      expect(proposal.changes.map((c) => c.taskId).toSet(), {'a', 'b'});
      final result = apply(agenda, proposal);
      for (var i = 0; i < result.length; i++) {
        for (var j = i + 1; j < result.length; j++) {
          expect(overlaps(result[i], result[j]), isFalse);
        }
      }
    });

    test('refuses to move fixed tasks that overlap', () {
      final trigger = scheduled('t', 10);
      final fixed = scheduled('f', 10, flexibility: TaskSchedulingFlexibility.fixed);

      final proposal = AgendaReplanner().replan(
        triggerTask: trigger,
        trigger: ReplanningTrigger.conflict,
        agenda: [trigger, fixed],
        profile: profile,
        now: now,
      );

      expect(proposal.isValid, isFalse);
      expect(proposal.hasChanges, isFalse);
    });

    test('is deterministic for the same input', () {
      final trigger = scheduled('t', 10, flexibility: TaskSchedulingFlexibility.fixed);
      final agenda = [trigger, scheduled('a', 10), scheduled('b', 14)];
      final first = AgendaReplanner().replan(
        triggerTask: trigger,
        trigger: ReplanningTrigger.conflict,
        agenda: agenda,
        profile: profile,
        now: now,
      );
      final second = AgendaReplanner().replan(
        triggerTask: trigger,
        trigger: ReplanningTrigger.conflict,
        agenda: agenda,
        profile: profile,
        now: now,
      );
      expect(
        first.changes.map((c) => '${c.taskId}${c.newSlot.start}'),
        second.changes.map((c) => '${c.taskId}${c.newSlot.start}'),
      );
    });
  });
}
