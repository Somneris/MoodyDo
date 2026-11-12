// Cubre: el análisis de lo que pide el usuario (conflictos, margen, carga,
// alternativas viables, compromisos fijos, espacio liberado) y la influencia de
// prioridades, porcentajes, plazos y energía en la elección de horarios.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/available_slot_generator.dart';
import 'package:moodydo/algorithm/category_rules.dart';
import 'package:moodydo/algorithm/plan_advisor.dart';
import 'package:moodydo/algorithm/schedule_recommendation_engine.dart';
import 'package:moodydo/algorithm/slot_scorer.dart';
import 'package:moodydo/models/category.dart';
import 'package:moodydo/models/energy_state.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';

void main() {
  // Lunes 9 de noviembre de 2026, 07:00.
  final now = DateTime(2026, 11, 9, 7);
  final advisor = PlanAdvisor();
  final profile = UserProfile(
    categories: CategoryRules.defaults(),
    usualAvailability: [
      WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: 7 * 60, endMinuteOfDay: 22 * 60),
    ],
    fixedRoutines: [
      FixedRoutine(
        name: 'Almuerzo',
        timeRange: WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: 12 * 60, endMinuteOfDay: 13 * 60),
      ),
    ],
  );

  Task task(String id, {int? hour, int day = 9, int minutes = 60, bool fixed = false, String category = 'Estudio', int importance = 2, TaskType type = TaskType.task}) => Task(
    id: id,
    title: id,
    type: type,
    category: category,
    importance: importance,
    satisfaction: 3,
    durationMinutes: minutes,
    scheduledDate: hour == null ? null : DateTime(2026, 11, day),
    scheduledHour: hour,
    scheduledMinute: hour == null ? null : 0,
    schedulingFlexibility: fixed ? TaskSchedulingFlexibility.fixed : TaskSchedulingFlexibility.reprogrammable,
  );

  Task draftAt(int hour, {int minutes = 60, int day = 9}) => task('nuevo', hour: hour, day: day, minutes: minutes);

  PlanDecision evaluate(Task draft, List<Task> agenda, {UserProfile? using, EnergyState? energy}) =>
      advisor.evaluate(draft: draft, agenda: agenda, profile: using ?? profile, now: now, energyState: energy);

  bool collides(AvailableSlot slot, Task other) =>
      slot.start.isBefore(other.scheduledEnd!) && other.scheduledStart!.isBefore(slot.end);

  group('horario pedido', () {
    test('libre y sin inconvenientes: una confirmación sencilla', () {
      final decision = evaluate(draftAt(15), const []);
      expect(decision.status, PlanStatus.free);
      expect(decision.notices, isEmpty);
      expect(decision.options.single.kind, PlanOptionKind.requested);
    });

    test('18/19. un evento fijo nunca se ofrece para mover y las alternativas son viables', () {
      final meeting = task('Reunión', hour: 15, fixed: true, type: TaskType.event);
      final decision = evaluate(draftAt(15), [meeting]);
      expect(decision.status, PlanStatus.conflictFixed);
      expect(decision.message, contains('Reunión'));
      expect(decision.options, isNotEmpty);
      expect(decision.options.length, lessThanOrEqualTo(3));
      for (final option in decision.options) {
        expect(option.moves, isEmpty);
        expect(option.kind, isNot(PlanOptionKind.moveFlexible));
        expect(collides(option.slot!, meeting), isFalse, reason: option.label);
      }
    });

    test('18. con una flexible ofrece moverla, cerca y otro día, sin solapes', () {
      final flexible = task('Lectura', hour: 15);
      final decision = evaluate(draftAt(15), [flexible]);
      expect(decision.status, PlanStatus.conflictFlexible);
      final kinds = decision.options.map((o) => o.kind).toSet();
      expect(kinds, containsAll([PlanOptionKind.moveFlexible, PlanOptionKind.nearby, PlanOptionKind.otherDay]));
      final move = decision.options.firstWhere((o) => o.kind == PlanOptionKind.moveFlexible);
      expect(move.slot!.start, DateTime(2026, 11, 9, 15));
      expect(move.moves.single.taskId, 'Lectura');
      final target = move.moves.single.newSlot;
      expect(target.start.isBefore(move.slot!.end) && move.slot!.start.isBefore(target.end), isFalse);
      for (final option in decision.options.where((o) => o.kind != PlanOptionKind.moveFlexible)) {
        expect(collides(option.slot!, flexible), isFalse);
      }
    });

    test('la opción recomendada queda cerca de la hora pedida', () {
      final meeting = task('Reunión', hour: 15, fixed: true, type: TaskType.event);
      final decision = evaluate(draftAt(15), [meeting]);
      final recommended = decision.options.where((o) => o.kind == PlanOptionKind.recommended);
      expect(recommended, isNotEmpty);
      for (final option in recommended) {
        expect(option.slot!.start.difference(DateTime(2026, 11, 9, 15)).inDays.abs(), lessThanOrEqualTo(1));
      }
    });

    test('no ofrece mover la flexible si no tendría adónde ir', () {
      final tight = UserProfile(
        usualAvailability: [
          WeeklyTimeRange(weekdays: const {Weekday.monday}, startMinuteOfDay: 15 * 60, endMinuteOfDay: 16 * 60),
        ],
      );
      // El otro lunes del horizonte también está ocupado.
      final nextMonday = task('Clase', hour: 15, day: 16, fixed: true, type: TaskType.event);
      final decision = evaluate(draftAt(15), [task('Lectura', hour: 15), nextMonday], using: tight);
      expect(decision.options.where((o) => o.kind == PlanOptionKind.moveFlexible), isEmpty);
    });

    test('una rutina fija bloquea como un compromiso', () {
      final decision = evaluate(draftAt(12), const []);
      expect(decision.status, PlanStatus.conflictFixed);
      expect(decision.message, contains('Almuerzo'));
    });

    test('una hora pasada no se puede elegir', () {
      final decision = evaluate(task('nuevo', hour: 6), const []);
      expect(decision.status, PlanStatus.noRoom);
      expect(decision.options.every((o) => !o.slot!.start.isBefore(now)), isTrue);
    });

    test('pregunta si una actividad importante anterior terminará a tiempo', () {
      final previous = task('Examen', hour: 14, importance: 3, fixed: true, type: TaskType.event);
      final decision = evaluate(draftAt(15), [previous]);
      expect(decision.status, PlanStatus.free);
      expect(decision.notices.join(' '), contains('terminas a tiempo'));
      expect(decision.previous?.id, 'Examen');
    });

    test('fuera del horario habitual se permite con un aviso', () {
      final decision = evaluate(draftAt(23, minutes: 30), const []);
      expect(decision.options.first.kind, PlanOptionKind.requested);
      expect(decision.notices.join(' '), contains('fuera de tu horario'));
    });

    test('17. un día sobrecargado avisa y ofrece alternativas', () {
      final full = [
        for (final hour in [7, 9, 13, 15, 17, 19]) task('t$hour', hour: hour, minutes: 120, fixed: true, type: TaskType.event),
      ];
      final decision = evaluate(draftAt(21, minutes: 45), full);
      expect(decision.overloaded, isTrue);
      expect(decision.notices.join(' '), contains('cargado'));
      expect(decision.options.length, greaterThan(1));
    });

    test('avisa si una tarea importante se quedaría sin espacio antes de su límite', () {
      final urgent = Task(
        id: 'Entrega',
        title: 'Entrega',
        category: 'Estudio',
        importance: 3,
        satisfaction: 3,
        durationMinutes: 120,
        deadline: DateTime(2026, 11, 9, 10),
        schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      );
      final decision = evaluate(draftAt(8), [urgent]);
      expect(decision.notices.join(' '), contains('Entrega'));
    });

    test('16. advierte con energía baja en tareas exigentes, sin impedirlo', () {
      final hard = draftAt(15).copyWith(complexity: 5);
      final decision = evaluate(hard, const [], energy: EnergyState(currentEnergy: 20, updatedAt: now));
      expect(decision.notices.join(' '), contains('energía'));
      expect(decision.options.first.kind, PlanOptionKind.requested);
    });

    test('un evento de todo el día bloquea ese horario', () {
      final allDay = Task(id: 'Viaje', title: 'Viaje', type: TaskType.event, allDay: true, scheduledDate: DateTime(2026, 11, 9), schedulingFlexibility: TaskSchedulingFlexibility.fixed);
      final decision = evaluate(draftAt(15), [allDay]);
      expect(decision.status, PlanStatus.conflictFixed);
    });
  });

  group('sin hora', () {
    test('sin duración busca con un tamaño nominal y no lo anuncia como estimación', () {
      final decision = evaluate(Task(id: 'x', title: 'x', category: 'Estudio', importance: 2, satisfaction: 3), const []);
      expect(decision.estimatedDuration, PlanAdvisor.nominalMinutes);
      expect(decision.notices.where((n) => n.contains('duración estimada')), isEmpty);
      final timed = decision.options.where((option) => option.slot != null);
      expect(timed, isNotEmpty, reason: 'sin duración también recibe horarios');
    });

    test('a la hora pedida y sin duración se confirma esa hora', () {
      final decision = evaluate(Task(id: 'x', title: 'x', category: 'Estudio', importance: 2, satisfaction: 3, scheduledDate: DateTime(2026, 11, 10), scheduledHour: 9, scheduledMinute: 0), const []);
      final requested = decision.options.firstWhere((option) => option.slot != null);
      expect(requested.slot!.start, DateTime(2026, 11, 10, 9));
    });

    test('con fecha y sin duración propone horarios de ese día', () {
      final decision = evaluate(Task(id: 'x', title: 'x', category: 'Estudio', importance: 2, satisfaction: 3, scheduledDate: DateTime(2026, 11, 10)), const []);
      final timed = decision.options.where((option) => option.slot != null);
      expect(timed.every((option) => option.slot!.start.day == 10), isTrue);
    });

    test('un evento sin duración sigue pidiéndola', () {
      final decision = evaluate(
        Task(id: 'e', title: 'Cita', type: TaskType.event, category: 'Salud', importance: 2, satisfaction: 3, scheduledDate: DateTime(2026, 11, 10), scheduledHour: 10),
        const [],
      );
      expect(decision.status, PlanStatus.needsDuration);
    });

    test('con fecha, las opciones son de ese día más "sin hora"', () {
      final draft = task('x').copyWith(scheduledDate: DateTime(2026, 11, 11));
      final decision = evaluate(draft, const []);
      final timed = decision.options.where((o) => o.slot != null);
      expect(timed, isNotEmpty);
      expect(timed.every((o) => o.slot!.start.day == 11), isTrue);
      expect(decision.options.last.kind, PlanOptionKind.dateOnly);
    });
  });

  group('margen por categoría', () {
    final learned = profile.copyWith(
      history: UserProfileHistory(categoryStats: const [
        CategoryStats(category: 'Ocio y recreación', durationSamples: 4, sumEstimatedMinutes: 240, sumActualMinutes: 400, sumError: 160, sumSquaredError: 6400),
      ]),
    );

    test('15. el historial agranda el margen solo en su categoría', () {
      final ocio = task('nuevo', category: 'Ocio y recreación', minutes: 60);
      expect(evaluate(ocio, const [], using: learned).marginMinutes, 40);
      expect(evaluate(task('nuevo', category: 'Estudio'), const [], using: learned).marginMinutes, profile.defaultMarginMinutes);
    });

    test('15. el margen deja espacio antes de lo siguiente', () {
      // El lunes el hueco es de 80 min: con 40 de margen no caben 60 min.
      final tight = learned.copyWith(usualAvailability: [
        WeeklyTimeRange(weekdays: const {Weekday.monday}, startMinuteOfDay: 8 * 60, endMinuteOfDay: 9 * 60 + 20),
        WeeklyTimeRange(weekdays: const {Weekday.tuesday}, startMinuteOfDay: 8 * 60, endMinuteOfDay: 11 * 60),
      ], fixedRoutines: const []);
      final decision = evaluate(task('nuevo', category: 'Ocio y recreación'), const [], using: tight);
      expect(decision.options, isNotEmpty);
      expect(decision.options.every((o) => o.slot!.start.weekday == DateTime.tuesday), isTrue);
    });

    test('la tarea conserva su duración: el margen no la alarga', () {
      final decision = evaluate(task('nuevo', category: 'Ocio y recreación'), const [], using: learned);
      expect(decision.options.first.slot!.availableMinutes, 60);
    });

    test('avisa del patrón solo con registros suficientes', () {
      UserProfile withMoves(int moved, int done) => profile.copyWith(
        history: UserProfileHistory(categoryStats: [CategoryStats(category: 'Estudio', rescheduled: moved, completed: done)]),
      );
      expect(evaluate(draftAt(15), const [], using: withMoves(1, 0)).notices, isEmpty);
      expect(evaluate(draftAt(15), const [], using: withMoves(3, 1)).notices, isEmpty);
      expect(evaluate(draftAt(15), const [], using: withMoves(4, 3)).notices.join(' '), contains('sueles mover'));
    });
  });

  group('puntaje', () {
    final scorer = SlotScorer();
    final slotMonday = AvailableSlot(start: DateTime(2026, 11, 9, 15), end: DateTime(2026, 11, 9, 16));

    test('11. la categoría por debajo de su porcentaje puntúa más; es preferencia, no obligación', () {
      final weighted = profile.copyWith(categories: const [
        CategoryPreference(name: 'Estudio', sharePercent: 60),
        CategoryPreference(name: 'Trabajo', sharePercent: 30),
        CategoryPreference(name: 'Ocio', sharePercent: 10),
      ]);
      final agenda = [for (var i = 0; i < 4; i++) task('w$i', hour: 8 + i, category: 'Trabajo')];
      SlotScoreBreakdown forCategory(String name) => scorer.score(task: task('x', category: name), slot: slotMonday, profile: weighted, agenda: agenda, now: now);
      expect(forCategory('Estudio').categoryBalance, greaterThan(forCategory('Trabajo').categoryBalance));
      expect(forCategory('Estudio').score, greaterThan(forCategory('Trabajo').score));

      final urgent = task('x', category: 'Trabajo', importance: 3).copyWith(deadline: DateTime(2026, 11, 9, 18));
      final relaxed = task('x', category: 'Estudio', importance: 1);
      final urgentScore = scorer.score(task: urgent, slot: slotMonday, profile: weighted, agenda: agenda, now: now).score;
      final relaxedScore = scorer.score(task: relaxed, slot: slotMonday, profile: weighted, agenda: agenda, now: now).score;
      expect(urgentScore, greaterThan(relaxedScore), reason: 'un vencimiento pesa más que el porcentaje');
    });

    test('11. sin categoría activa el balance es neutral', () {
      final result = scorer.score(task: task('x', category: 'Otra'), slot: slotMonday, profile: profile, agenda: const [], now: now);
      expect(result.categoryBalance, SlotScorer.neutralScore);
    });

    test('10/12. la prioridad y el plazo adelantan la tarea', () {
      final engine = ScheduleRecommendationEngine();
      DateTime firstOf(Task candidate) => engine
          .recommend(task: candidate, profile: profile, agenda: const [], now: now)
          .first
          .slot
          .start;
      final high = firstOf(task('x', importance: 3));
      final low = firstOf(task('x', importance: 1));
      expect(high.isBefore(low) || high == low, isTrue);
      final urgent = firstOf(task('x', importance: 1).copyWith(deadline: DateTime(2026, 11, 10)));
      expect(urgent.isBefore(DateTime(2026, 11, 10)), isTrue);
      final scoreEarly = scorer.score(task: task('x', importance: 3), slot: slotMonday, profile: profile, agenda: const [], now: now);
      final later = AvailableSlot(start: DateTime(2026, 11, 20, 15), end: DateTime(2026, 11, 20, 16));
      final scoreLate = scorer.score(task: task('x', importance: 3), slot: later, profile: profile, agenda: const [], now: now);
      expect(scoreEarly.score, greaterThan(scoreLate.score));
    });

    test('16. una tarea exigente prefiere la franja productiva declarada', () {
      final productive = profile.copyWith(productivePeriods: const {ProductivePeriod.night});
      final hard = task('x').copyWith(complexity: 5);
      final inside = AvailableSlot(start: DateTime(2026, 11, 9, 20), end: DateTime(2026, 11, 9, 21));
      final outside = AvailableSlot(start: DateTime(2026, 11, 9, 9), end: DateTime(2026, 11, 9, 10));
      double preferences(AvailableSlot slot) => scorer.score(task: hard, slot: slot, profile: productive, agenda: const [], now: now).preferences;
      expect(preferences(inside), greaterThan(preferences(outside)));
    });
  });

  group('espacio liberado', () {
    final freed = AvailableSlot(start: DateTime(2026, 11, 13, 15), end: DateTime(2026, 11, 13, 17));

    test('20. propone una tarea útil que quepa y sea posterior o sin fecha', () {
      final pending = task('Informe', importance: 3, minutes: 90);
      final suggestion = advisor.freedSlotSuggestion(freed: freed, agenda: [pending], profile: profile, now: now);
      expect(suggestion?.task.id, 'Informe');
      expect(suggestion!.slot.start, freed.start);
      expect(suggestion.slot.availableMinutes, 90);
      expect(suggestion.message, contains('Informe'));
    });

    test('20. no propone fijas, eventos, cerradas, sin duración ni lo que no cabe', () {
      final agenda = [
        task('Fija', hour: 18, day: 14, fixed: true, importance: 3),
        task('Evento', hour: 18, day: 14, type: TaskType.event, importance: 3),
        task('Larga', importance: 3, minutes: 300),
        task('Hecha', importance: 3).copyWith(isCompleted: true),
        Task(id: 'SinDuración', title: 'SinDuración', importance: 3, schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable),
        task('Anterior', hour: 8, day: 12, importance: 3),
      ];
      expect(advisor.freedSlotSuggestion(freed: freed, agenda: agenda, profile: profile, now: now), isNull);
    });

    test('20. entre varias elige la de mayor prioridad', () {
      final suggestion = advisor.freedSlotSuggestion(
        freed: freed,
        agenda: [task('Media', importance: 2, minutes: 60), task('Alta', importance: 3, minutes: 60)],
        profile: profile,
        now: now,
      );
      expect(suggestion?.task.id, 'Alta');
    });

    test('un espacio ya pasado no se ofrece', () {
      final past = AvailableSlot(start: DateTime(2026, 11, 8, 15), end: DateTime(2026, 11, 8, 17));
      expect(advisor.freedSlotSuggestion(freed: past, agenda: [task('Alta', importance: 3)], profile: profile, now: now), isNull);
    });
  });

  group('fuera de horario', () {
    final sleeper = profile.copyWith(
      sleepWindow: const SleepWindow(bedtimeEarliest: 23 * 60, bedtimeLatest: 23 * 60, wakeEarliest: 6 * 60, wakeLatest: 6 * 60),
    );

    test('en horario de sueño se permite, avisando, pero nunca se recomienda', () {
      final decision = evaluate(draftAt(23), const [], using: sleeper);
      final requested = decision.options.firstWhere((option) => option.kind == PlanOptionKind.requested);
      expect(requested.outsideHours, 'sleep');
      expect(requested.label, startsWith('Agendar de todas formas'));
      expect(decision.notices.any((notice) => notice.contains('horario de sueño')), isTrue);
      for (final option in decision.options.where((option) => option.kind != PlanOptionKind.requested)) {
        expect(sleeper.sleepsAt(option.slot!.start), isFalse, reason: 'el algoritmo no propone horas de sueño');
      }
    });

    test('dentro de una rutina se ofrece como última opción', () {
      final decision = evaluate(draftAt(12), const []);
      expect(decision.message, contains('rutina «Almuerzo»'));
      final last = decision.options.last;
      expect(last.kind, PlanOptionKind.requested);
      expect(last.outsideHours, 'routine');
      expect(decision.options.length, greaterThan(1), reason: 'primero propone otros momentos');
    });

    test('sin hora pedida nunca propone el sueño ni las rutinas', () {
      final decision = evaluate(task('libre'), const [], using: sleeper);
      for (final option in decision.options.where((option) => option.slot != null)) {
        expect(sleeper.sleepsAt(option.slot!.start), isFalse);
        expect(option.slot!.start.hour == 12, isFalse, reason: 'el almuerzo bloquea');
        expect(option.outsideHours, isNull);
      }
    });
  });
}
