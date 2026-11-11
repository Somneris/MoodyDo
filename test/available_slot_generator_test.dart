// Cubre: el generador de espacios: duración, bloqueos, rutinas, límites y
// horizonte.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/available_slot_generator.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';

void main() {
  final monday = DateTime(2026, 10, 19);
  final generator = const AvailableSlotGenerator(horizonDays: 1);

  test('returns windows only when they fit the estimated task duration', () {
    final slots = generator.generate(
      task: _task(durationMinutes: 120),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: const [],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, hasLength(1));
    expect(slots.single.start, DateTime(2026, 10, 19, 9));
    expect(slots.single.end, DateTime(2026, 10, 19, 12));
    expect(slots.single.availableMinutes, greaterThanOrEqualTo(120));
  });

  test('returns no window when the duration is missing or too long', () {
    final profile = _profile([_range(Weekday.monday, 9 * 60, 10 * 60)]);

    expect(
      generator.generate(
        task: _task(durationMinutes: 61),
        profile: profile,
        agenda: const [],
        now: DateTime(2026, 10, 19, 8),
      ),
      isEmpty,
    );
    expect(
      generator.generate(
        task: _task(durationMinutes: null),
        profile: profile,
        agenda: const [],
        now: DateTime(2026, 10, 19, 8),
      ),
      isEmpty,
    );
  });

  test('subtracts scheduled events and tasks without overlapping them', () {
    final slots = generator.generate(
      task: _task(durationMinutes: 30),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: [
        _task(
          id: 'event',
          type: TaskType.event,
          scheduledDate: monday,
          scheduledHour: 10,
          durationMinutes: 60,
        ),
        _task(
          id: 'assigned-task',
          scheduledDate: monday,
          scheduledHour: 11,
          durationMinutes: 30,
        ),
      ],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, hasLength(2));
    expect(slots[0].start, DateTime(2026, 10, 19, 9));
    expect(slots[0].end, DateTime(2026, 10, 19, 10));
    expect(slots[1].start, DateTime(2026, 10, 19, 11, 30));
    expect(slots[1].end, DateTime(2026, 10, 19, 12));
  });

  test('fixed routines are treated as occupied time', () {
    final profile = UserProfile(
      usualAvailability: [_range(Weekday.monday, 9 * 60, 13 * 60)],
      fixedRoutines: [
        FixedRoutine(
          name: 'Rutina',
          timeRange: _range(Weekday.monday, 10 * 60, 11 * 60),
        ),
      ],
    );
    final slots = generator.generate(
      task: _task(durationMinutes: 30),
      profile: profile,
      agenda: const [],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, hasLength(2));
    expect(slots.first.end, DateTime(2026, 10, 19, 10));
    expect(slots.last.start, DateTime(2026, 10, 19, 11));
  });

  test('without sleep or availability it uses the default awake hours', () {
    final slots = generator.generate(
      task: _task(),
      profile: UserProfile(),
      agenda: const [],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, isNotEmpty);
    for (final slot in slots) {
      expect(slot.start.hour * 60 + slot.start.minute, greaterThanOrEqualTo(UserProfile.defaultAwakeStart));
      expect(slot.end.hour * 60 + slot.end.minute, lessThanOrEqualTo(UserProfile.defaultAwakeEnd));
    }
  });

  test('the awake hours come from the sleep window, every day', () {
    const sleep = SleepWindow(bedtimeEarliest: 23 * 60, bedtimeLatest: 23 * 60, wakeEarliest: 6 * 60, wakeLatest: 6 * 60);
    final profile = UserProfile(
      sleepWindow: sleep,
      // La disponibilidad antigua deja de mandar cuando se conoce el sueño.
      usualAvailability: [_range(Weekday.monday, 9 * 60, 10 * 60)],
    );
    final range = profile.planningAvailability.single;
    expect(range.weekdays, Weekday.values.toSet());
    expect(range.startMinuteOfDay, 6 * 60);
    expect(range.endMinuteOfDay, 23 * 60);
    expect(profile.sleepsAt(DateTime(2026, 10, 19, 23, 30)), isTrue);
    expect(profile.sleepsAt(DateTime(2026, 10, 19, 5, 59)), isTrue);
    expect(profile.sleepsAt(DateTime(2026, 10, 19, 6)), isFalse);

    final slots = generator.generate(task: _task(), profile: profile, agenda: const [], now: DateTime(2026, 10, 19, 5));
    expect(slots.first.start, DateTime(2026, 10, 19, 6));
  });

  test('going to bed after midnight keeps the day available until 24:00', () {
    const sleep = SleepWindow(bedtimeEarliest: 60, bedtimeLatest: 60, wakeEarliest: 8 * 60, wakeLatest: 8 * 60);
    final range = UserProfile(sleepWindow: sleep).planningAvailability.single;
    expect(range.startMinuteOfDay, 8 * 60);
    expect(range.endMinuteOfDay, 24 * 60);
  });

  test('returns no candidates when the agenda occupies all availability', () {
    final slots = generator.generate(
      task: _task(durationMinutes: 30),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: [
        _task(
          id: 'busy',
          scheduledDate: monday,
          scheduledHour: 9,
          durationMinutes: 180,
        ),
      ],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, isEmpty);
  });

  test('date-only events conservatively occupy their entire day', () {
    final slots = generator.generate(
      task: _task(),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: [_task(id: 'all-day', scheduledDate: monday, type: TaskType.event)],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, isEmpty);
  });

  test('tasks without time or duration do not block (unknown duration)', () {
    final profile = _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]);
    final dateOnly = generator.generate(
      task: _task(),
      profile: profile,
      agenda: [_task(id: 'friday-ish', scheduledDate: monday)],
      now: DateTime(2026, 10, 19, 8),
    );
    final noDuration = generator.generate(
      task: _task(),
      profile: profile,
      agenda: [_task(id: 'no-duration', scheduledDate: monday, scheduledHour: 10, durationMinutes: null)],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(dateOnly.single.availableMinutes, 180);
    expect(noDuration.single.availableMinutes, 180);
  });

  test('events with time and duration block exactly their slot', () {
    final slots = generator.generate(
      task: _task(),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: [_task(id: 'meeting', scheduledDate: monday, scheduledHour: 10, type: TaskType.event)],
      now: DateTime(2026, 10, 19, 8),
    );
    expect(slots.map((s) => '${s.start.hour}-${s.end.hour}'), ['9-10', '11-12']);
  });

  test('returns no candidates for a scheduled agenda item without a date', () {
    final slots = generator.generate(
      task: _task(),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: [_task(id: 'ambiguous', scheduledHour: 10)],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, isEmpty);
  });

  test(
    'clips windows to the deadline and rejects deadlines that are too close',
    () {
      final profile = _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]);
      final tooClose = generator.generate(
        task: _task(
          durationMinutes: 120,
          deadline: DateTime(2026, 10, 19, 10, 30),
        ),
        profile: profile,
        agenda: const [],
        now: DateTime(2026, 10, 19, 8),
      );
      final valid = generator.generate(
        task: _task(durationMinutes: 120, deadline: DateTime(2026, 10, 19, 11)),
        profile: profile,
        agenda: const [],
        now: DateTime(2026, 10, 19, 8),
      );

      expect(tooClose, isEmpty);
      expect(valid, hasLength(1));
      expect(valid.single.end, DateTime(2026, 10, 19, 11));
    },
  );

  test('accepts a feasible window when no deadline exists', () {
    final slots = generator.generate(
      task: _task(deadline: null),
      profile: _profile([_range(Weekday.monday, 9 * 60, 10 * 60)]),
      agenda: const [],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, hasLength(1));
  });

  test(
    'does not propose past time and starts at now within current availability',
    () {
      final slots = generator.generate(
        task: _task(durationMinutes: 30),
        profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
        agenda: const [],
        now: DateTime(2026, 10, 19, 10, 15),
      );

      expect(slots, hasLength(1));
      expect(slots.single.start, DateTime(2026, 10, 19, 10, 15));
    },
  );

  test('searches availability on later days within the configured horizon', () {
    final slots = generator.generate(
      task: _task(),
      profile: _profile([_range(Weekday.tuesday, 9 * 60, 12 * 60)]),
      agenda: const [],
      now: DateTime(2026, 10, 19, 10),
    );

    expect(slots, hasLength(1));
    expect(slots.single.start, DateTime(2026, 10, 20, 9));
  });

  test(
    'merges weekly ranges that touch across midnight without duplicates',
    () {
      final slots = generator.generate(
        task: _task(durationMinutes: 180),
        profile: _profile([
          _range(Weekday.monday, 22 * 60, 1440),
          _range(Weekday.tuesday, 0, 2 * 60),
        ]),
        agenda: const [],
        now: DateTime(2026, 10, 19, 21),
      );

      expect(slots, hasLength(1));
      expect(slots.single.start, DateTime(2026, 10, 19, 22));
      expect(slots.single.end, DateTime(2026, 10, 20, 2));
    },
  );

  test('touching blockers do not create an overlap or a false gap', () {
    final slots = generator.generate(
      task: _task(durationMinutes: 30),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: [
        _task(
          id: 'first',
          scheduledDate: monday,
          scheduledHour: 9,
          durationMinutes: 60,
        ),
        _task(
          id: 'second',
          scheduledDate: monday,
          scheduledHour: 10,
          durationMinutes: 60,
        ),
      ],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, hasLength(1));
    expect(slots.single.start, DateTime(2026, 10, 19, 11));
    expect(slots.single.end, DateTime(2026, 10, 19, 12));
  });

  test('does not propose moving an already scheduled target task', () {
    final scheduledTask = _task(scheduledDate: monday, scheduledHour: 10);
    final originalDate = scheduledTask.scheduledDate;
    final originalHour = scheduledTask.scheduledHour;
    final slots = generator.generate(
      task: scheduledTask,
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: [scheduledTask],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, isEmpty);
    expect(scheduledTask.scheduledDate, originalDate);
    expect(scheduledTask.scheduledHour, originalHour);
  });

  test('does not generate candidates for completed tasks', () {
    final slots = generator.generate(
      task: _task(isCompleted: true),
      profile: _profile([_range(Weekday.monday, 9 * 60, 12 * 60)]),
      agenda: const [],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, isEmpty);
  });

  test('respects a configurable search horizon', () {
    final shortHorizon = const AvailableSlotGenerator(horizonDays: 1);
    final slots = shortHorizon.generate(
      task: _task(),
      profile: _profile([_range(Weekday.wednesday, 9 * 60, 12 * 60)]),
      agenda: const [],
      now: DateTime(2026, 10, 19, 8),
    );

    expect(slots, isEmpty);
  });

  test('reprogrammable tasks also block slot generation', () {
    final agenda = [
      _task(
        id: 'reprogrammable',
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 10,
      ).copyWith(schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable),
    ];
    final slots = const AvailableSlotGenerator().generate(
      task: _task(),
      profile: _profile([_range(Weekday.monday, 9 * 60, 13 * 60)]),
      agenda: agenda,
      now: DateTime(2026, 10, 19, 8),
    );

    // Una recomendación nunca se solapa con otra tarea agendada: moverla
    // requiere una replanificación confirmada.
    expect(slots.any((s) => s.start.hour == 9), isTrue);
    expect(
      slots.any(
        (s) =>
            s.start.isBefore(DateTime(2026, 10, 19, 11)) &&
            s.end.isAfter(DateTime(2026, 10, 19, 10)),
      ),
      isFalse,
    );
  });

  test('fixed tasks still block slot generation', () {
    final agenda = [
      _task(
        id: 'fixed',
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 10,
      ).copyWith(schedulingFlexibility: TaskSchedulingFlexibility.fixed),
    ];
    final slots = const AvailableSlotGenerator().generate(
      task: _task(),
      profile: _profile([_range(Weekday.monday, 9 * 60, 13 * 60)]),
      agenda: agenda,
      now: DateTime(2026, 10, 19, 8),
    );

    // Fixed task at 10:00-11:00 should block that slot
    // But 9:00-10:00 and 11:00-12:00 should be available
    expect(slots.any((s) => s.start.hour == 9), isTrue);
    expect(slots.any((s) => s.start.hour == 10), isFalse);
    expect(slots.any((s) => s.start.hour == 11), isTrue);
  });
}

UserProfile _profile(List<WeeklyTimeRange> availability) =>
    UserProfile(usualAvailability: availability);

WeeklyTimeRange _range(Weekday day, int start, int end) => WeeklyTimeRange(
  weekdays: {day},
  startMinuteOfDay: start,
  endMinuteOfDay: end,
);

Task _task({
  String? id,
  int? durationMinutes = 60,
  DateTime? deadline,
  DateTime? scheduledDate,
  int? scheduledHour,
  TaskType type = TaskType.task,
  bool isCompleted = false,
}) => Task(
  id: id,
  title: 'Tarea de prueba',
  durationMinutes: durationMinutes,
  deadline: deadline,
  scheduledDate: scheduledDate,
  scheduledHour: scheduledHour,
  type: type,
  isCompleted: isCompleted,
);
