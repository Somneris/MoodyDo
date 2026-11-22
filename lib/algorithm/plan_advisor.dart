// Qué hace: Entrada única del algoritmo al planificar: revisa lo pedido contra la
//   agenda, la carga del día, la energía y la memoria, y devuelve avisos breves y
//   hasta tres opciones viables.
// Usado por: algorithm/algorithm_topics.dart, pantallas/flujos.dart,
//   pantallas/s03_planificar/conversacion.dart, pantallas/s07_agenda/detalle.dart,
//   pantallas/s10_cuenta/como_funciona.dart, state/app_controller.dart
// Depende de: algorithm/agenda_replanner.dart,
//   algorithm/available_slot_generator.dart, algorithm/category_memory.dart,
//   algorithm/plan_explainer.dart, algorithm/schedule_recommendation_engine.dart,
//   algorithm/slot_scorer.dart, models/energy_state.dart, models/task.dart,
//   models/user_profile.dart, services/time_format.dart
// Notas: Dart puro y determinista. Nunca aplica cambios ni propone mover un
//   compromiso fijo.
import 'agenda_replanner.dart';
import 'available_slot_generator.dart';
import 'category_memory.dart';
import 'plan_explainer.dart';
import 'schedule_recommendation_engine.dart';
import 'slot_scorer.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/time_format.dart';

enum PlanStatus {
  /// No hace falta elegir hora o lo pedido está libre.
  free,

  /// Lo pedido choca con algo que se puede mover.
  conflictFlexible,

  /// Lo pedido choca con un compromiso fijo.
  conflictFixed,

  /// No se puede planificar: hora pasada o no hay espacio.
  noRoom,

  /// Falta la duración y no se inventa.
  needsDuration,
}

enum PlanOptionKind {
  /// El horario pedido por el usuario.
  requested,

  /// Elegido por el algoritmo.
  recommended,

  /// Cerca de lo pedido, el mismo día.
  nearby,

  /// A la misma hora, otro día.
  otherDay,

  /// Conserva lo pedido y mueve la actividad flexible que estorba.
  moveFlexible,

  /// Guardar en su fecha, sin hora.
  dateOnly,
}

class PlanOption {
  const PlanOption({
    required this.kind,
    required this.label,
    required this.reason,
    this.slot,
    this.date,
    this.moves = const [],
    this.score,
    this.outsideHours,
    this.explanation,
  });

  final PlanOptionKind kind;
  final String label;

  /// Resumen breve de por qué conviene (o no) este horario.
  final String reason;

  /// Hechos y puntaje detrás del horario, para mostrar «por qué».
  final SlotExplanation? explanation;

  PlanOption withExplanation(SlotExplanation value, {String? reason}) => PlanOption(
    kind: kind,
    label: label,
    reason: reason ?? this.reason,
    slot: slot,
    date: date,
    moves: moves,
    score: value.score,
    outsideHours: outsideHours,
    explanation: value,
  );

  /// Horario resultante; `null` en [PlanOptionKind.dateOnly].
  final AvailableSlot? slot;
  final DateTime? date;

  /// Movimientos que el usuario autoriza al elegir esta opción.
  final List<ReplanningChange> moves;
  final double? score;

  /// `sleep` o `routine` si el usuario la quiere en su horario de sueño o dentro
  /// de una rutina. Se permite, pero el algoritmo nunca lo propone.
  final String? outsideHours;
}

class PlanDecision {
  const PlanDecision({
    required this.status,
    required this.message,
    this.notices = const [],
    this.options = const [],
    this.conflicts = const [],
    this.previous,
    this.next,
    this.marginMinutes = 0,
    this.suggestedDuration,
    this.overloaded = false,
    this.estimatedDuration,
  });

  final PlanStatus status;

  /// Mensaje breve de la esfera.
  final String message;

  /// Observaciones que el usuario debería considerar. Ninguna lo bloquea.
  final List<String> notices;
  final List<PlanOption> options;
  final List<Task> conflicts;
  final Task? previous;
  final Task? next;
  final int marginMinutes;

  /// Duración sugerida por el historial; el usuario debe confirmarla.
  final int? suggestedDuration;
  final bool overloaded;

  /// Tamaño nominal con que se buscó horario porque la tarea no tiene
  /// duración. No se guarda en la tarea.
  final int? estimatedDuration;

  /// La misma decisión con otras opciones (por ejemplo, ya explicadas).
  PlanDecision withOptions(List<PlanOption> value) => PlanDecision(
    status: status,
    message: message,
    notices: notices,
    options: value,
    conflicts: conflicts,
    previous: previous,
    next: next,
    marginMinutes: marginMinutes,
    suggestedDuration: suggestedDuration,
    overloaded: overloaded,
    estimatedDuration: estimatedDuration,
  );

  /// La opción con mejor puntaje, la que se resalta como recomendada.
  PlanOption? get best {
    final scored = options.where((option) => option.explanation != null).toList();
    if (scored.isEmpty) return null;
    return scored.reduce((a, b) => a.explanation!.score >= b.explanation!.score ? a : b);
  }

  /// La misma decisión, recordando el tamaño nominal usado para buscar.
  PlanDecision withEstimate(int estimate) => PlanDecision(
    status: status,
    message: message,
    notices: notices,
    options: options,
    conflicts: conflicts,
    previous: previous,
    next: next,
    marginMinutes: marginMinutes,
    suggestedDuration: suggestedDuration,
    overloaded: overloaded,
    estimatedDuration: estimate,
  );
}

/// Propuesta para aprovechar un espacio que quedó libre.
class FreedSlotSuggestion {
  const FreedSlotSuggestion({required this.task, required this.slot, required this.message});

  final Task task;
  final AvailableSlot slot;
  final String message;
}

class PlanAdvisor {
  PlanAdvisor({
    AvailableSlotGenerator? slotGenerator,
    ScheduleRecommendationEngine? engine,
    SlotScorer? scorer,
  }) : slotGenerator = slotGenerator ?? const AvailableSlotGenerator(),
       engine = engine ?? ScheduleRecommendationEngine(),
       scorer = scorer ?? SlotScorer();

  /// Proporción del día disponible a partir de la cual se considera cargado.
  static const overloadRatio = 0.85;

  /// Costo de energía acumulado que se considera un día exigente.
  static const heavyDemandCost = 60.0;

  /// Energía proyectada bajo la que se advierte en tareas exigentes.
  static const lowEnergyWarning = 30.0;

  /// Tamaño con el que se busca horario para una tarea sin duración cuando su
  /// categoría aún no tiene historial. Solo sirve para buscar: no se guarda.
  static const nominalMinutes = 30;

  static const _nearbyStep = Duration(minutes: 15);
  static const _maxOptions = 3;

  final AvailableSlotGenerator slotGenerator;
  final ScheduleRecommendationEngine engine;
  final SlotScorer scorer;

  final PlanExplainer explainer = const PlanExplainer();

  /// Analiza [draft]. Su horario, o `preferredStartAt`, es lo que pide el
  /// usuario. Cada opción con horario lleva su explicación con datos reales.
  PlanDecision evaluate({
    required Task draft,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final decision = _decide(draft: draft, agenda: agenda, profile: profile, now: now, energyState: energyState);
    return _explained(decision, draft, agenda, profile, now, energyState);
  }

  /// Busca alrededor de [day] (el día anterior si no pasó, ese día y el
  /// siguiente) y explica cómo está ese día. Sirve cuando la persona elige un
  /// día en el calendario en lugar de una hora.
  PlanDecision evaluateAround({
    required Task draft,
    required DateTime day,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final memory = CategoryMemory(profile);
    final sized = draft.hasKnownDuration ? draft : draft.copyWith(durationMinutes: memory.suggestedDuration(draft.category) ?? nominalMinutes);
    final others = agenda.where((task) => task.id != draft.id && task.isActive).toList();
    final margin = memory.marginFor(draft.category);
    final base = sized.withoutSchedule();
    final target = DateTime(day.year, day.month, day.day);
    final today = DateTime(now.year, now.month, now.day);
    final days = [
      if (target.subtract(const Duration(days: 1)).compareTo(today) >= 0) target.subtract(const Duration(days: 1)),
      target,
      target.add(const Duration(days: 1)),
    ];
    final found = [
      for (final candidate in days)
        ..._recommend(base, others, profile, now, energyState, margin, onlyOnDate: candidate).take(2),
    ]..sort((a, b) => b.breakdown.score.compareTo(a.breakdown.score));
    final picked = <ScheduleRecommendation>[];
    final onTarget = found.where((option) => _sameDate(option.slot.start, target)).firstOrNull;
    for (final option in found) {
      if (picked.length == _maxOptions) break;
      if (picked.any((p) => p.slot.start == option.slot.start)) continue;
      picked.add(option);
    }
    if (onTarget != null && !picked.contains(onTarget)) {
      if (picked.length == _maxOptions) picked.removeLast();
      picked.add(onTarget);
    }
    final sameDay = others.where((task) => _sameDate(task.scheduledDate, target)).toList();
    final dayName = _dayName(target);
    final load = sameDay.isEmpty
        ? '$dayName lo tienes libre.'
        : sameDay.length == 1
        ? '$dayName solo tienes «${sameDay.single.title}».'
        : '$dayName tienes ${sameDay.length} actividades: ${sameDay.take(3).map((task) => '«${task.title}»').join(', ')}${sameDay.length > 3 ? '…' : ''}.';
    if (picked.isEmpty) {
      return PlanDecision(status: PlanStatus.noRoom, message: '$load No encuentro un espacio ni ese día ni los de al lado.');
    }
    final best = picked.reduce((a, b) => a.breakdown.score >= b.breakdown.score ? a : b);
    final advice = _sameDate(best.slot.start, target)
        ? 'Te propongo a las ${TimeFormat.clock(best.slot.start)}.'
        : 'Te recomiendo mejor ${_dayName(best.slot.start).toLowerCase()} a las ${TimeFormat.clock(best.slot.start)}.';
    final decision = PlanDecision(
      status: PlanStatus.free,
      message: '$load $advice',
      options: [
        for (final option in picked)
          PlanOption(
            kind: PlanOptionKind.recommended,
            label: _formatSlot(option.slot),
            reason: option.explanation,
            slot: option.slot,
            score: option.breakdown.score,
          ),
      ],
      marginMinutes: margin,
    );
    return _explained(decision, sized, agenda, profile, now, energyState);
  }

  /// Para una actividad que la persona ubicó por su cuenta: la opción del
  /// algoritmo si es claramente mejor (al menos [PlanExplainer.noticeableGap]
  /// puntos), con la explicación del horario actual comparado. `null` si lo
  /// elegido ya está bien.
  PlanOption? betterThan({
    required Task task,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final start = task.scheduledStart;
    if (start == null || !task.isActive || task.isEvent || start.isBefore(now)) return null;
    final memory = CategoryMemory(profile);
    final sized = task.hasKnownDuration ? task : task.copyWith(durationMinutes: memory.suggestedDuration(task.category) ?? nominalMinutes);
    final others = agenda.where((other) => other.id != task.id && other.isActive).toList();
    final slot = AvailableSlot(start: start, end: start.add(Duration(minutes: sized.durationMinutes!)));
    final scoring = sized.withoutSchedule().copyWith(preferredStartAt: start);
    final current = scorer.score(task: scoring, slot: slot, profile: profile, agenda: others, now: now, energyState: energyState);
    final decision = evaluate(draft: task.withoutSchedule().copyWith(preferredStartAt: start), agenda: agenda, profile: profile, now: now, energyState: energyState);
    final best = decision.best;
    if (best == null || best.slot == null || best.slot!.start == start) return null;
    if (best.explanation!.score - current.score < PlanExplainer.noticeableGap) return null;
    return best;
  }

  /// Añade a cada opción su explicación y, a las que quedan claramente por
  /// debajo de la mejor, en qué pierden.
  PlanDecision _explained(PlanDecision decision, Task draft, Iterable<Task> agenda, UserProfile profile, DateTime now, EnergyState? energyState) {
    if (decision.options.every((option) => option.slot == null)) return decision;
    final memory = CategoryMemory(profile);
    final sized = draft.hasKnownDuration ? draft : draft.copyWith(durationMinutes: memory.suggestedDuration(draft.category) ?? nominalMinutes);
    final requested = draft.preferredStartAt ?? draft.scheduledStart;
    final others = agenda.where((task) => task.id != draft.id && task.isActive).toList();
    final scoring = requested == null ? sized.withoutSchedule() : sized.withoutSchedule().copyWith(preferredStartAt: requested);
    final explained = <PlanOption>[];
    for (final option in decision.options) {
      final slot = option.slot;
      if (slot == null) {
        explained.add(option);
        continue;
      }
      final breakdown = scorer.score(task: scoring, slot: slot, profile: profile, agenda: others, now: now, energyState: energyState);
      final explanation = explainer.explain(task: scoring, slot: slot, breakdown: breakdown, agenda: others, profile: profile, now: now, requested: requested);
      // Lo que el usuario debe saber antes (rutina, sueño, mover otra) se
      // conserva; si no, el resumen de los hechos es la razón.
      final keep = option.outsideHours != null || option.kind == PlanOptionKind.moveFlexible;
      explained.add(option.withExplanation(explanation, reason: keep ? option.reason : explanation.summary));
    }
    final scored = explained.where((option) => option.explanation != null).toList();
    final best = scored.reduce((a, b) => a.explanation!.score >= b.explanation!.score ? a : b);
    final withComparison = <PlanOption>[];
    for (final option in explained) {
      if (option.explanation == null || identical(option, best)) {
        withComparison.add(option);
        continue;
      }
      final explanation = option.explanation!.withComparison(explainer.compare(option.explanation!, best.explanation!));
      final keep = option.outsideHours != null || option.kind == PlanOptionKind.moveFlexible;
      withComparison.add(option.withExplanation(explanation, reason: keep ? option.reason : explainer.contrast(explanation, best.explanation!, option.slot!, best.slot!)));
    }
    return decision.withOptions(withComparison);
  }

  PlanDecision _decide({
    required Task draft,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final others = agenda.where((task) => task.id != draft.id && task.isActive).toList();
    final memory = CategoryMemory(profile);
    final margin = memory.marginFor(draft.category);

    if (draft.isEvent && draft.allDay) {
      return _evaluateAllDay(draft, others, profile);
    }
    // La duración de una tarea es opcional y no se inventa: para buscar horario
    // se usa un tamaño nominal (lo que suele tomar la categoría o 30 min), pero
    // la tarea se guarda sin duración, a la hora elegida.
    if (!draft.hasKnownDuration && !draft.isEvent) {
      final nominal = memory.suggestedDuration(draft.category) ?? nominalMinutes;
      final decision = _decide(
        draft: draft.copyWith(durationMinutes: nominal),
        agenda: agenda,
        profile: profile,
        now: now,
        energyState: energyState,
      );
      return decision.withEstimate(nominal);
    }
    if (!draft.hasKnownDuration) {
      final suggested = memory.suggestedDuration(draft.category);
      return PlanDecision(
        status: PlanStatus.needsDuration,
        message: suggested == null
            ? '¿Cuánto crees que te tomará?'
            : 'Tareas así suelen tomarte unos $suggested min. ¿Te sirve?',
        suggestedDuration: suggested,
        marginMinutes: margin,
        options: [
          PlanOption(
            kind: PlanOptionKind.dateOnly,
            label: draft.scheduledDate == null ? 'Dejarla en pendientes' : 'Dejarla ese día, sin hora',
            reason: 'Sin duración no puedo reservarle un horario.',
            date: draft.scheduledDate,
          ),
        ],
      );
    }

    final requested = draft.preferredStartAt ?? draft.scheduledStart;
    return requested == null
        ? _withoutTime(draft, others, profile, now, energyState, margin, memory)
        : _withTime(draft, requested, others, profile, now, energyState, margin, memory);
  }

  // ---------------------------------------------------------------------------
  // Sin hora pedida: el algoritmo propone
  // ---------------------------------------------------------------------------

  PlanDecision _withoutTime(
    Task draft,
    List<Task> others,
    UserProfile profile,
    DateTime now,
    EnergyState? energy,
    int margin,
    CategoryMemory memory,
  ) {
    final onDate = draft.scheduledDate;
    final base = draft.withoutSchedule();
    var found = _recommend(base, others, profile, now, energy, margin, onlyOnDate: onDate);
    final notices = <String>[?_patternNotice(draft, memory), ?_reagendaNotice(draft), ?_marginNotice(draft, memory)];
    if (onDate != null && found.isEmpty) {
      found = _recommend(base, others, profile, now, energy, margin);
      notices.insert(0, 'Ese día no le cabe; mira estas otras opciones.');
    }
    final options = <PlanOption>[
      for (final option in found.take(_maxOptions))
        PlanOption(
          kind: PlanOptionKind.recommended,
          label: _formatSlot(option.slot),
          reason: option.explanation,
          slot: option.slot,
          score: option.breakdown.score,
        ),
      if (onDate != null)
        PlanOption(
          kind: PlanOptionKind.dateOnly,
          label: 'Dejarla ese día, sin hora',
          reason: 'La haces cuando puedas ese día.',
          date: onDate,
        ),
    ];
    if (options.isEmpty) {
      return PlanDecision(
        status: PlanStatus.noRoom,
        message: draft.deadline != null && !draft.deadline!.isAfter(now)
            ? 'Su fecha límite ya pasó. Cámbiala para buscarle un horario.'
            : 'No encuentro un espacio donde quepa.',
        notices: notices,
        marginMinutes: margin,
      );
    }
    return PlanDecision(
      status: PlanStatus.free,
      message: 'Estos horarios te funcionan.',
      notices: notices,
      options: options,
      marginMinutes: margin,
    );
  }

  // ---------------------------------------------------------------------------
  // Con hora pedida
  // ---------------------------------------------------------------------------

  PlanDecision _withTime(
    Task draft,
    DateTime requested,
    List<Task> others,
    UserProfile profile,
    DateTime now,
    EnergyState? energy,
    int margin,
    CategoryMemory memory,
  ) {
    final duration = Duration(minutes: draft.durationMinutes!);
    final slot = AvailableSlot(start: requested, end: requested.add(duration));
    final base = draft.withoutSchedule();
    final windows = slotGenerator.generate(task: base, profile: profile, agenda: others, now: now);

    if (requested.isBefore(now)) {
      return PlanDecision(
        status: PlanStatus.noRoom,
        message: 'Esa hora ya pasó. Te propongo otras.',
        options: _alternatives(base, requested, windows, others, profile, now, energy, margin, const {}),
        marginMinutes: margin,
      );
    }

    final conflicts = others.where((task) => _overlaps(task, slot)).toList();
    final routine = _routineAt(profile, slot);
    final fixed = conflicts.where((task) => task.isFixed || task.allDay).toList();
    final flexible = conflicts.where((task) => !task.isFixed && !task.allDay).toList();
    final neighbours = _neighbours(others, slot, profile.defaultMarginMinutes);
    final load = _dayLoad(draft, others, profile, requested);
    final notices = <String>[
      ?_previousNotice(neighbours.previous, slot, memory),
      ?_nextNotice(draft, neighbours.next, slot, margin),
      if (load.overloaded) 'Ese día ya está bastante cargado.',
      ?_deadlineNotice(draft, slot),
      ?_outOfHoursNotice(draft, profile, slot),
      ?_energyNotice(draft, slot, energy),
      ?_displacedNotice(draft, slot, others, profile, now),
      ?_patternNotice(draft, memory),
      ?_reagendaNotice(draft),
    ];

    if (routine != null && fixed.isEmpty && flexible.isEmpty) {
      final alternatives = _alternatives(base, requested, windows, others, profile, now, energy, margin, const {});
      return PlanDecision(
        status: PlanStatus.conflictFixed,
        message: 'A esa hora tienes tu rutina «$routine». Te propongo otros momentos, aunque puedes agendarla igual.',
        notices: notices,
        options: [
          ...alternatives.take(_maxOptions - 1),
          PlanOption(
            kind: PlanOptionKind.requested,
            label: 'Agendar de todas formas · ${_formatSlot(slot)}',
            reason: 'Coincide con tu rutina «$routine».',
            slot: slot,
            outsideHours: 'routine',
          ),
        ],
        previous: neighbours.previous,
        next: neighbours.next,
        marginMinutes: margin,
        overloaded: load.overloaded,
      );
    }

    if (routine != null || fixed.isNotEmpty) {
      final blocker = fixed.isNotEmpty ? fixed.first.title : routine!;
      final options = _alternatives(base, requested, windows, others, profile, now, energy, margin, const {});
      return PlanDecision(
        status: options.isEmpty ? PlanStatus.noRoom : PlanStatus.conflictFixed,
        message: options.isEmpty
            ? 'A esa hora tienes $blocker y no veo otro espacio.'
            : 'A esa hora tienes $blocker, que no se puede mover.',
        options: options,
        conflicts: conflicts,
        previous: neighbours.previous,
        next: neighbours.next,
        marginMinutes: margin,
        overloaded: load.overloaded,
      );
    }

    if (flexible.isNotEmpty) {
      final move = _moveOption(base, slot, flexible, others, profile, now);
      final alternatives = _alternatives(base, requested, windows, others, profile, now, energy, margin, const {});
      final options = [?move, ...alternatives].take(_maxOptions).toList();
      return PlanDecision(
        status: options.isEmpty ? PlanStatus.noRoom : PlanStatus.conflictFlexible,
        message: 'A esa hora tienes ${flexible.first.title}, que sí se puede mover.',
        options: options,
        conflicts: conflicts,
        previous: neighbours.previous,
        next: neighbours.next,
        marginMinutes: margin,
        overloaded: load.overloaded,
      );
    }

    final asleep = _sleepsDuring(profile, slot);
    final requestedOption = PlanOption(
      kind: PlanOptionKind.requested,
      label: asleep ? 'Agendar de todas formas · ${_formatSlot(slot)}' : _formatSlot(slot),
      reason: asleep ? 'Es tu horario de sueño.' : 'La hora que pediste está libre.',
      slot: slot,
      outsideHours: asleep ? 'sleep' : null,
    );
    if (notices.isEmpty) {
      return PlanDecision(
        status: PlanStatus.free,
        message: 'Está libre. ¿Lo confirmo?',
        options: [requestedOption],
        previous: neighbours.previous,
        next: neighbours.next,
        marginMinutes: margin,
      );
    }
    final alternatives = _alternatives(
      base,
      requested,
      windows,
      others,
      profile,
      now,
      energy,
      margin,
      {slot.start},
    );
    return PlanDecision(
      status: PlanStatus.free,
      message: 'Está libre, pero revisa esto.',
      notices: notices,
      options: [requestedOption, ...alternatives].take(_maxOptions).toList(),
      previous: neighbours.previous,
      next: neighbours.next,
      marginMinutes: margin,
      overloaded: load.overloaded,
    );
  }

  PlanDecision _evaluateAllDay(Task draft, List<Task> others, UserProfile profile) {
    final date = draft.scheduledDate!;
    final sameDay = others.where((task) => _sameDate(task.scheduledDate, date)).toList();
    final timed = sameDay.where((task) => task.scheduledStart != null).toList();
    return PlanDecision(
      status: PlanStatus.free,
      message: timed.isEmpty ? 'Ese día está libre. ¿Lo confirmo?' : 'Revisa lo que ya tienes ese día.',
      notices: [
        if (timed.isNotEmpty)
          'Ese día ya tienes ${timed.length} ${timed.length == 1 ? 'actividad' : 'actividades'}: '
              '${timed.take(2).map((task) => task.title).join(', ')}.',
      ],
      options: [
        PlanOption(
          kind: PlanOptionKind.dateOnly,
          label: 'Todo el día',
          reason: 'Ocupa el día completo.',
          date: date,
        ),
      ],
      conflicts: timed,
    );
  }

  // ---------------------------------------------------------------------------
  // Opciones
  // ---------------------------------------------------------------------------

  List<ScheduleRecommendation> _recommend(
    Task base,
    List<Task> others,
    UserProfile profile,
    DateTime now,
    EnergyState? energy,
    int margin, {
    DateTime? onlyOnDate,
  }) {
    final found = engine.recommend(
      task: base,
      profile: profile,
      agenda: others,
      now: now,
      energyState: energy,
      bufferMinutes: margin,
      onlyOnDate: onlyOnDate,
    );
    if (found.isNotEmpty || margin == 0) return found;
    // Sin espacio con margen, se ofrecen los que caben justos.
    return engine.recommend(
      task: base,
      profile: profile,
      agenda: others,
      now: now,
      energyState: energy,
      onlyOnDate: onlyOnDate,
    );
  }

  /// Hasta tres alternativas reales: cerca el mismo día, la misma hora otro día
  /// y la mejor según el puntaje. Solo incluye espacios que caben.
  List<PlanOption> _alternatives(
    Task base,
    DateTime requested,
    List<AvailableSlot> windows,
    List<Task> others,
    UserProfile profile,
    DateTime now,
    EnergyState? energy,
    int margin,
    Set<DateTime> exclude,
  ) {
    final minutes = base.durationMinutes!;
    final used = {...exclude};
    final options = <PlanOption>[];

    final nearby = _nearestSameDay(requested, minutes, margin, windows);
    if (nearby != null && used.add(nearby)) {
      options.add(PlanOption(
        kind: PlanOptionKind.nearby,
        label: _formatSlot(_slotAt(nearby, minutes)),
        reason: 'Lo más cerca posible, ese mismo día.',
        slot: _slotAt(nearby, minutes),
      ));
    }

    final otherDay = _sameTimeOtherDay(requested, minutes, margin, windows);
    if (otherDay != null && used.add(otherDay)) {
      options.add(PlanOption(
        kind: PlanOptionKind.otherDay,
        label: _formatSlot(_slotAt(otherDay, minutes)),
        reason: 'A la misma hora, otro día.',
        slot: _slotAt(otherDay, minutes),
      ));
    }

    // Con la hora pedida como referencia, la mejor opción queda cerca de ella.
    final nearRequested = base.copyWith(preferredStartAt: requested);
    for (final option in _recommend(nearRequested, others, profile, now, energy, margin)) {
      if (options.length + exclude.length >= _maxOptions) break;
      if (option.isUserProposal || !used.add(option.slot.start)) continue;
      options.add(PlanOption(
        kind: PlanOptionKind.recommended,
        label: _formatSlot(option.slot),
        reason: option.explanation,
        slot: option.slot,
        score: option.breakdown.score,
      ));
    }
    return options.take(_maxOptions).toList();
  }

  DateTime? _nearestSameDay(DateTime requested, int minutes, int margin, List<AvailableSlot> windows) {
    DateTime? best;
    for (final window in windows) {
      if (!_sameDate(window.start, requested)) continue;
      for (var start = window.start; _fits(start, minutes, margin, window); start = start.add(_nearbyStep)) {
        if (best == null || start.difference(requested).abs() < best.difference(requested).abs()) {
          best = start;
        }
      }
    }
    return best;
  }

  DateTime? _sameTimeOtherDay(DateTime requested, int minutes, int margin, List<AvailableSlot> windows) {
    final candidates = <DateTime>[];
    for (var offset = 1; offset <= slotGenerator.horizonDays; offset++) {
      candidates.add(DateTime(
        requested.year,
        requested.month,
        requested.day + offset,
        requested.hour,
        requested.minute,
      ));
    }
    for (final start in candidates) {
      if (windows.any((window) => !start.isBefore(window.start) && _fits(start, minutes, margin, window))) {
        return start;
      }
    }
    return null;
  }

  static bool _fits(DateTime start, int minutes, int margin, AvailableSlot window) =>
      !start.add(Duration(minutes: minutes + margin)).isAfter(window.end);

  static AvailableSlot _slotAt(DateTime start, int minutes) =>
      AvailableSlot(start: start, end: start.add(Duration(minutes: minutes)));

  /// Ubica cada actividad flexible que estorba. Si alguna no tiene adónde ir no
  /// se ofrece la opción: mover nunca debe dejar otra actividad sin lugar.
  PlanOption? _moveOption(
    Task base,
    AvailableSlot slot,
    List<Task> flexible,
    List<Task> others,
    UserProfile profile,
    DateTime now,
  ) {
    final placed = base.scheduledAt(slot.start);
    final occupied = [
      placed.id == null ? placed.copyWith(id: '__nueva__') : placed,
      ...others.where((task) => !flexible.contains(task)),
    ];
    final moves = <ReplanningChange>[];
    for (final task in flexible) {
      if (!task.hasKnownDuration || task.scheduledStart == null) return null;
      final found = engine.recommend(
        task: task.withoutSchedule(),
        profile: profile,
        agenda: occupied,
        now: now,
      );
      if (found.isEmpty) return null;
      final target = found.first.slot;
      moves.add(ReplanningChange(
        taskId: task.id!,
        taskTitle: task.title,
        oldSlot: AvailableSlot(start: task.scheduledStart!, end: task.scheduledEnd!),
        newSlot: target,
        reason: 'Movida para dejar libre el horario que pediste.',
      ));
      occupied.add(task.withoutSchedule().scheduledAt(target.start));
    }
    final names = flexible.map((task) => task.title).join(', ');
    return PlanOption(
      kind: PlanOptionKind.moveFlexible,
      label: _formatSlot(slot),
      reason: 'Mover $names a ${moves.map((move) => move.formattedNew).join(', ')}.',
      slot: slot,
      moves: moves,
    );
  }

  // ---------------------------------------------------------------------------
  // Espacio liberado
  // ---------------------------------------------------------------------------

  /// Busca una tarea que aproveche el espacio de [freed]. Propone como máximo
  /// una y no encadena cambios: aceptarla no vuelve a llamar a este método.
  FreedSlotSuggestion? freedSlotSuggestion({
    required AvailableSlot freed,
    required Iterable<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    if (!freed.end.isAfter(now)) return null;
    final start = freed.start.isBefore(now) ? now : freed.start;
    final available = freed.end.difference(start).inMinutes;
    final all = agenda.where((task) => task.isActive).toList();
    FreedSlotSuggestion? best;
    double bestScore = -1;
    for (final task in all) {
      if (task.isEvent || task.isFixed || !task.hasKnownDuration) continue;
      final current = task.scheduledStart;
      if (current != null && !current.isAfter(freed.start)) continue;
      if ((task.importance ?? 1) < 2 && task.deadline == null) continue;
      final minutes = task.durationMinutes!;
      if (minutes > available) continue;
      final slot = _slotAt(start, minutes);
      if (task.deadline != null && slot.end.isAfter(task.deadline!)) continue;
      final others = all.where((other) => other.id != task.id).toList();
      if (others.any((other) => _overlaps(other, slot))) continue;
      final breakdown = scorer.score(
        task: task.withoutSchedule(),
        slot: slot,
        profile: profile,
        agenda: others,
        now: now,
        energyState: energyState,
      );
      if (!breakdown.isTemporallyValid || breakdown.score <= bestScore) continue;
      bestScore = breakdown.score;
      best = FreedSlotSuggestion(
        task: task,
        slot: slot,
        message: 'Ahora tienes libre ${_formatSlot(freed)}. ¿Quieres adelantar «${task.title}»?',
      );
    }
    return best;
  }

  // ---------------------------------------------------------------------------
  // Revisión del contexto
  // ---------------------------------------------------------------------------

  static bool _overlaps(Task task, AvailableSlot slot) {
    if (task.isEvent && task.allDay) return _sameDate(task.scheduledDate, slot.start);
    final start = task.scheduledStart;
    if (start == null || !task.hasKnownDuration) return false;
    return start.isBefore(slot.end) && task.scheduledEnd!.isAfter(slot.start);
  }

  static String? _routineAt(UserProfile profile, AvailableSlot slot) {
    final weekday = Weekday.values[slot.start.weekday - 1];
    final from = slot.start.hour * 60 + slot.start.minute;
    final to = from + slot.end.difference(slot.start).inMinutes;
    for (final routine in profile.fixedRoutines) {
      final range = routine.timeRange;
      if (range.weekdays.contains(weekday) &&
          from < range.endMinuteOfDay &&
          range.startMinuteOfDay < to) {
        return routine.name;
      }
    }
    return null;
  }

  ({Task? previous, Task? next}) _neighbours(List<Task> others, AvailableSlot slot, int _) {
    Task? previous;
    Task? next;
    for (final task in others) {
      final start = task.scheduledStart;
      if (start == null || !_sameDate(start, slot.start) || !task.hasKnownDuration) continue;
      if (!task.scheduledEnd!.isAfter(slot.start)) {
        if (previous == null || task.scheduledEnd!.isAfter(previous.scheduledEnd!)) previous = task;
      } else if (!start.isBefore(slot.end)) {
        if (next == null || start.isBefore(next.scheduledStart!)) next = task;
      }
    }
    return (previous: previous, next: next);
  }

  String? _previousNotice(Task? previous, AvailableSlot slot, CategoryMemory memory) {
    if (previous == null) return null;
    final gap = slot.start.difference(previous.scheduledEnd!).inMinutes;
    if (gap >= memory.marginFor(previous.category)) return null;
    return (previous.importance ?? 0) >= 3
        ? 'Antes tienes «${previous.title}». ¿Crees que terminas a tiempo?'
        : 'Justo antes tienes «${previous.title}»; quedarían $gap min.';
  }

  String? _nextNotice(Task draft, Task? next, AvailableSlot slot, int margin) {
    if (next == null) return null;
    final gap = next.scheduledStart!.difference(slot.end).inMinutes;
    if (gap >= margin) return null;
    return 'Después tienes «${next.title}»; te conviene dejar unos $margin min y quedarían $gap.';
  }

  ({bool overloaded}) _dayLoad(Task draft, List<Task> others, UserProfile profile, DateTime day) {
    final weekday = Weekday.values[day.weekday - 1];
    var available = 0;
    for (final range in profile.planningAvailability) {
      if (range.weekdays.contains(weekday)) {
        available += range.endMinuteOfDay - range.startMinuteOfDay;
      }
    }
    final sameDay = others.where((task) => _sameDate(task.scheduledDate, day)).toList();
    final minutes = draft.durationMinutes! +
        sameDay.fold<int>(0, (sum, task) => sum + (task.durationMinutes ?? 0));
    final demand = [draft, ...sameDay].fold<double>(
      0,
      (sum, task) => sum + scorer.energyCalculator.estimateTaskCost(task),
    );
    final tooLong = available > 0 && minutes >= available * overloadRatio;
    return (overloaded: tooLong || demand >= heavyDemandCost);
  }

  String? _deadlineNotice(Task draft, AvailableSlot slot) {
    final deadline = draft.deadline;
    if (deadline == null || !slot.end.isAfter(deadline)) return null;
    return 'Terminaría después de su fecha límite.';
  }

  /// La actividad empieza o termina dentro del horario de sueño.
  static bool _sleepsDuring(UserProfile profile, AvailableSlot slot) =>
      profile.sleepsAt(slot.start) || profile.sleepsAt(slot.end.subtract(const Duration(minutes: 1)));

  String? _outOfHoursNotice(Task draft, UserProfile profile, AvailableSlot slot) {
    if (_sleepsDuring(profile, slot)) {
      return 'Es tu horario de sueño. Si es algo importante, puedes agendarla igual.';
    }
    if (profile.planningAvailability.isEmpty) return null;
    final weekday = Weekday.values[slot.start.weekday - 1];
    final from = slot.start.hour * 60 + slot.start.minute;
    final to = from + slot.end.difference(slot.start).inMinutes;
    final inside = profile.planningAvailability.any(
      (range) =>
          range.weekdays.contains(weekday) &&
          range.startMinuteOfDay <= from &&
          to <= range.endMinuteOfDay,
    );
    return inside ? null : 'Está fuera de tu horario habitual.';
  }

  String? _energyNotice(Task draft, AvailableSlot slot, EnergyState? energy) {
    if (energy == null || (draft.complexity ?? 0) < 4 || slot.start.isBefore(energy.updatedAt)) return null;
    final projected = scorer.energyCalculator.update(state: energy, at: slot.start).energyAfter;
    return projected < lowEnergyWarning ? 'Es exigente y tu energía estimada estaría baja.' : null;
  }

  /// Una tarea importante con plazo se quedaría sin espacio si se usa este
  /// horario. Se comprueba: solo avisa si hoy cabe y dejaría de caber.
  String? _displacedNotice(Task draft, AvailableSlot slot, List<Task> others, UserProfile profile, DateTime now) {
    final placed = draft.withoutSchedule().scheduledAt(slot.start);
    final withDraft = [placed.id == null ? placed.copyWith(id: '__nueva__') : placed, ...others];
    for (final task in others) {
      if (task.isEvent ||
          task.scheduledDate != null ||
          (task.importance ?? 0) < 3 ||
          task.deadline == null ||
          !task.hasKnownDuration) {
        continue;
      }
      final before = slotGenerator.generate(task: task, profile: profile, agenda: others, now: now);
      final after = slotGenerator.generate(task: task, profile: profile, agenda: withDraft, now: now);
      if (before.isNotEmpty && after.isEmpty) {
        return '«${task.title}» se quedaría sin espacio antes de su fecha límite.';
      }
    }
    return null;
  }

  String? _patternNotice(Task draft, CategoryMemory memory) {
    if (!memory.hasReschedulePattern(draft.category)) return null;
    return 'He notado que sueles mover tus tareas de ${draft.category!.toLowerCase()}. ¿Este horario te conviene?';
  }

  String? _reagendaNotice(Task draft) => draft.reagendaCount > 0
      ? 'La vez anterior no se pudo. Elige un momento realista.'
      : null;

  String? _marginNotice(Task draft, CategoryMemory memory) {
    final stats = memory.statsFor(draft.category);
    if (stats == null || stats.durationSamples < CategoryMemory.minDurationSamples) return null;
    final mean = stats.meanErrorMinutes!;
    return mean >= 10
        ? 'En ${draft.category!.toLowerCase()} sueles tardar unos ${mean.round()} min más; dejé margen.'
        : null;
  }

  static bool _sameDate(DateTime? date, DateTime other) =>
      date != null && date.year == other.year && date.month == other.month && date.day == other.day;

  static String _dayName(DateTime day) {
    const names = ['El lunes', 'El martes', 'El miércoles', 'El jueves', 'El viernes', 'El sábado', 'El domingo'];
    return '${names[day.weekday - 1]} ${day.day}';
  }

  static String _formatSlot(AvailableSlot slot) {
    const days = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    return '${days[slot.start.weekday - 1]} ${slot.start.day} · ${TimeFormat.clock(slot.start)}–${TimeFormat.clock(slot.end)}';
  }
}
