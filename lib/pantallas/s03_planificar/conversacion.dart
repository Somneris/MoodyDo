// Qué hace: 3 · Planificar (S0, D1–D3, F1, J1, U1–U5, H1–H2, V1–V5, M1–M3, L1–L3) y
//   4 · Eventos (EV1–EV4): la conversación paso a paso.
// Usado por: pantallas/flujos.dart
// Depende de: algorithm/available_slot_generator.dart,
//   algorithm/pillar_scorer.dart, algorithm/placement_advisor.dart,
//   algorithm/plan_advisor.dart, models/task.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/escenario.dart,
//   pantallas/s00_lenguaje_visual/esfera.dart,
//   pantallas/s00_lenguaje_visual/hoja_moody.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/campos.dart,
//   pantallas/s03_planificar/por_que.dart, pantallas/s12_identidad/sonidos.dart,
//   services/haptics.dart, services/time_format.dart, state/app_controller.dart,
//   paquete provider
// Notas: Se puede volver atrás en cada paso; nada se guarda hasta el final.
//   Reprogramar usa la misma conversación.
import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../algorithm/available_slot_generator.dart';
import '../../algorithm/pillar_scorer.dart' show PillarScorer;
import '../../algorithm/placement_advisor.dart';
import '../../algorithm/plan_advisor.dart';
import '../../models/task.dart';
import '../../services/haptics.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/hoja_moody.dart';
import '../s00_lenguaje_visual/luz.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/esfera.dart';
import '../s00_lenguaje_visual/sesion.dart';
import '../s00_lenguaje_visual/escenario.dart';
import '../s12_identidad/sonidos.dart';
import 'por_que.dart';
import '../s02_escribir/campos.dart';
import '../s00_lenguaje_visual/componentes.dart';

/// Pasos de la conversación.
enum _Stage { thinking, askDay, askEventTimes, askFlex, askPart, placements, pickTime, check, pickMove, notAdvised, confirmMove }

/// Una foto de la conversación: permite volver atrás paso a paso.
class _ConvState {
  const _ConvState({
    required this.stage,
    required this.task,
    this.message = '',
    this.detail,
    this.expression,
    this.days = const [],
    this.part,
    this.placements = const [],
    this.selected,
    this.check,
    this.gap,
    this.moving,
    this.movingFor,
    this.fromPlacement = false,
    this.fixedDay = false,
    this.lateToday = false,
    this.noRoom,
  });

  final _Stage stage;

  /// La actividad que se está ubicando (la que se mueve, si se mueve otra).
  final Task task;
  final String message;

  /// Una línea pequeña bajo la pregunta (solo en el paso que la trae).
  final String? detail;
  final LeafExpression? expression;
  final List<DateTime> days;
  final DayPart? part;
  final List<Placement> placements;
  final int? selected;
  final TimeCheck? check;
  final AvailableSlot? gap;

  /// Si se está moviendo otra actividad para hacer espacio: cuál y para qué.
  final Task? moving;
  final Task? movingFor;

  /// La hora sale de una ubicación propuesta por MoodyDo.
  final bool fromPlacement;

  /// «Solo ese día»: la tarea no se mueve de ese día.
  final bool fixedDay;

  /// D2: hoy ya casi termina y se ofrece otro día.
  final bool lateToday;

  /// U5: el día pedido no tiene espacio; se puede dejar sin hora.
  final DateTime? noRoom;

  _ConvState copyWith({
    _Stage? stage,
    Task? task,
    String? message,
    String? detail,
    LeafExpression? expression,
    bool clearExpression = false,
    List<DateTime>? days,
    DayPart? part,
    bool clearPart = false,
    List<Placement>? placements,
    int? selected,
    bool clearSelected = false,
    TimeCheck? check,
    AvailableSlot? gap,
    Task? moving,
    Task? movingFor,
    bool? fromPlacement,
    bool? fixedDay,
    bool lateToday = false,
    DateTime? noRoom,
  }) => _ConvState(
    stage: stage ?? this.stage,
    task: task ?? this.task,
    message: message ?? this.message,
    detail: detail,
    expression: clearExpression ? null : (expression ?? this.expression),
    days: days ?? this.days,
    part: clearPart ? null : (part ?? this.part),
    placements: placements ?? this.placements,
    selected: clearSelected ? null : (selected ?? this.selected),
    check: check ?? this.check,
    gap: gap ?? this.gap,
    moving: moving ?? this.moving,
    movingFor: movingFor ?? this.movingFor,
    fromPlacement: fromPlacement ?? this.fromPlacement,
    fixedDay: fixedDay ?? this.fixedDay,
    lateToday: lateToday,
    noRoom: noRoom,
  );
}

/// Planificar como una conversación con una secretaria: revisa la agenda,
/// pregunta lo justo (día, jornada, si se puede mover) y recomienda **dónde**;
/// la hora la elige la persona. Se puede volver atrás en cada paso y nada se
/// guarda hasta el final.
class PlanConversation extends StatefulWidget {
  const PlanConversation({super.key, required this.task, this.reschedule = false, this.beforeSave});

  final Task task;

  /// Se ejecuta justo antes de guardar; si devuelve `false`, no se guarda.
  final Future<bool> Function()? beforeSave;

  /// Reprogramar: empieza preguntando el día otra vez.
  final bool reschedule;

  @override
  State<PlanConversation> createState() => _PlanConversationState();
}

class _PlanConversationState extends State<PlanConversation> {
  final _history = <_ConvState>[];

  /// La hora que marcan las ruedas de H1 y el inicio, fin y duración de EV3;
  /// los botones de abajo los leen.
  final _picked = ValueNotifier<TimeOfDay?>(null);
  final _eventTimes = ValueNotifier<(int, int, int)?>(null);
  late _ConvState _state = _ConvState(stage: _Stage.thinking, task: widget.task, expression: LeafExpression.thinking, message: 'Déjame revisar tu agenda…');
  bool _saving = false;
  bool _saved = false;
  bool _sawPlacements = false;
  String? _error;
  AppController? _owner;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _owner ??= context.read<AppController>();
  }

  @override
  void dispose() {
    // Vio lo que proponía MoodyDo y no eligió: la memoria lo registra.
    if (_sawPlacements && !_saved) _owner?.recordPlanRejected(_state.task);
    _picked.dispose();
    _eventTimes.dispose();
    super.dispose();
  }

  AppController get _controller => context.read<AppController>();
  PlacementAdvisor get _advisor => _controller.placementAdvisor;
  DateTime get _now => _controller.now;
  DateTime get _today => DateTime(_now.year, _now.month, _now.day);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final task = widget.reschedule ? widget.task.withoutSchedule() : widget.task;
      _route(task, record: false);
    });
  }

  void _go(_ConvState next, {bool record = true}) {
    Haptics.selection();
    setState(() {
      if (record && _state.stage != _Stage.thinking) _history.add(_state);
      _state = next;
      _error = null;
    });
  }

  void _back() {
    if (_history.isEmpty) return;
    setState(() {
      _state = _history.removeLast();
      _error = null;
    });
  }

  // ---------------------------------------------------------------------------
  // Rutas
  // ---------------------------------------------------------------------------

  /// Decide la primera pregunta según lo que ya se sabe de la actividad.
  void _route(Task task, {bool record = true}) {
    if (task.isEvent) {
      if (task.scheduledDate == null) return _askDay(task, record: record);
      if (!task.allDay && (task.scheduledHour == null || !task.hasKnownDuration)) return _askEventTimes(task, record: record);
      if (task.allDay) {
        _save(task, dateOnly: true);
        return;
      }
      return _check(task, record: record);
    }
    if (task.scheduledDate == null) {
      final deadline = task.deadline;
      if (deadline != null) {
        final last = DateTime(deadline.year, deadline.month, deadline.day);
        return _placements(
          task,
          _daysBetween(_today, last),
          record: record,
          // Si el límite es hoy (o ya pasó), no tiene sentido decir «antes de».
          intro: last.isAfter(_today) ? 'Antes de ${TaskLabels.day(last, today: _now).toLowerCase()},' : null,
        );
      }
      return _askDay(task, record: record);
    }
    if (task.scheduledHour != null) return _check(task, record: record);
    final date = DateTime(task.scheduledDate!.year, task.scheduledDate!.month, task.scheduledDate!.day);
    if (date.difference(_today).inDays <= 1) return _askPart(task, date, record: record);
    return _askFlex(task, date, record: record);
  }

  List<DateTime> _daysBetween(DateTime from, DateTime to) {
    final days = <DateTime>[];
    var day = from;
    while (!day.isAfter(to) && days.length < 14) {
      days.add(day);
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return days.isEmpty ? [from] : days;
  }

  void _askDay(Task task, {bool record = true}) {
    final moving = _state.moving;
    final waiting = _state.movingFor;
    // P2 y AT3: reprogramar empieza con una recomendación, nunca el lugar actual.
    final again = moving == null && widget.reschedule && !task.isEvent;
    var suggestion = const <Placement>[];
    if (moving != null && waiting != null) {
      // M2: el mejor lugar en los próximos 7 días, sin contar donde ya está
      // ni el espacio que se le está haciendo a la otra.
      suggestion = _advisor.placementsFor(
        task: task,
        days: [for (var i = 0; i < 7; i++) _today.add(Duration(days: i))],
        agenda: [..._controller.tasks, waiting],
        profile: _controller.profile,
        now: _now,
        energyState: _controller.energyState,
        limit: 1,
        todayStart: _controller.morningEnergy,
        todaySpent: _controller.spentToday,
      );
    }
    if (again) {
      suggestion = _withoutCurrent(
        _advisor.placementsFor(
          task: task,
          days: [for (var i = 0; i < 7; i++) _today.add(Duration(days: i))],
          agenda: _controller.tasks,
          profile: _controller.profile,
          now: _now,
          energyState: _controller.energyState,
          todayStart: _controller.morningEnergy,
          todaySpent: _controller.spentToday,
        ),
      ).take(1).toList();
    }
    final best = suggestion.isEmpty ? null : suggestion.first;
    _go(
      _state.copyWith(
        stage: _Stage.askDay,
        task: task,
        placements: suggestion,
        message: best != null && again
            ? 'Te recomiendo ${PlacementCard.dayLabel(best.day, _today).toLowerCase()} ${_partWords(best.part)}'
            : best != null
            ? 'Te recomiendo ${PlacementCard.dayLabel(best.day, _today).toLowerCase()} a las ${TimeFormat.clock(best.gap.start)}'
            : moving != null
            ? '¿Qué día te gustaría mover «${task.title}»?'
            : (task.isEvent ? (widget.reschedule ? '¿Para qué día?' : '¿Qué día es?') : '¿Para cuándo?'),
        expression: LeafExpression.question,
      ),
      record: record,
    );
  }

  void _askEventTimes(Task task, {bool record = true}) => _go(
    _state.copyWith(stage: _Stage.askEventTimes, task: task, message: '¿A qué hora empieza y termina?', expression: LeafExpression.question),
    record: record,
  );

  void _askFlex(Task task, DateTime date, {bool record = true}) => _go(
    _state.copyWith(
      stage: _Stage.askFlex,
      task: task,
      days: [date],
      message: '¿Se puede hacer antes o después del ${TaskLabels.day(date, today: _now).toLowerCase()}?',
      expression: LeafExpression.question,
    ),
    record: record,
  );

  void _askPart(Task task, DateTime day, {bool record = true}) {
    final parts = _advisor.dayParts(day, _controller.profile, _now);
    // D2: hoy queda menos tiempo despierto del que pide la tarea.
    var shortToday = false;
    if (day == _today && parts.isNotEmpty) {
      final (_, bed) = PlacementAdvisor.awake(_controller.profile);
      var left = bed - (_now.hour * 60 + _now.minute);
      if (left < -6 * 60) left += 24 * 60;
      final needed = task.hasKnownDuration ? task.durationMinutes! : PlacementAdvisor.nominalMinutes;
      shortToday = left < needed;
    }
    if (parts.isEmpty || shortToday) {
      final today = day == _today;
      String? detail;
      if (today) {
        final (_, bed) = PlacementAdvisor.awake(_controller.profile);
        var left = bed - (_now.hour * 60 + _now.minute);
        if (left < -6 * 60) left += 24 * 60;
        detail = left > 0
            ? 'Te quedan ${left >= 60 ? '${left ~/ 60} h ${left % 60 == 0 ? '' : '${left % 60} min '}' : '$left min '}antes de tu hora de dormir. ¿Lo ponemos otro día?'
            : 'Ya es tu hora de dormir. ¿Lo ponemos otro día?';
      }
      _go(
        _state.copyWith(
          stage: _Stage.askDay,
          task: task.withoutSchedule(),
          message: today ? 'Hoy ya casi termina' : '${TaskLabels.day(day, today: _now)} ya no te quedan horas despierto. ¿Otro día?',
          detail: detail,
          lateToday: today,
          expression: LeafExpression.worried,
        ),
        record: record,
      );
      return;
    }
    _go(
      _state.copyWith(
        stage: _Stage.askPart,
        task: task,
        days: [day],
        message:
            '¿En qué jornada ${day == _today
                ? 'de hoy'
                : day == _today.add(const Duration(days: 1))
                ? 'de mañana'
                : 'del ${TaskLabels.day(day, today: _now).toLowerCase()}'}?',
        expression: LeafExpression.question,
      ),
      record: record,
    );
  }

  void _placements(Task task, List<DateTime> days, {DayPart? part, bool record = true, String? intro}) {
    final controller = _controller;
    final options = _withoutCurrent(
      _advisor.placementsFor(
        task: task,
        days: days,
        part: part,
        agenda: controller.tasks,
        profile: controller.profile,
        now: _now,
        energyState: controller.energyState,
        todayStart: controller.morningEnergy,
        todaySpent: controller.spentToday,
      ),
    );
    if (options.isNotEmpty) _sawPlacements = true;
    String message;
    String? detail;
    DateTime? noRoom;
    LeafExpression expression = LeafExpression.happy;
    var shown = options;
    if (part != null && days.length == 1) {
      // Dijo una jornada: se respeta, pero si otra es claramente mejor, se dice.
      final all = _advisor.placementsFor(
        task: task,
        days: days,
        agenda: controller.tasks,
        profile: controller.profile,
        now: _now,
        energyState: controller.energyState,
        limit: 3,
        todayStart: controller.morningEnergy,
        todaySpent: controller.spentToday,
        requested: part,
      );
      final best = all.isEmpty ? null : all.first;
      if (options.isEmpty) {
        expression = LeafExpression.worried;
        message = '${_capitalize(part.phrase)} no te queda espacio';
        final window = _advisor.dayParts(days.first, controller.profile, _now).where((w) => w.part == part).firstOrNull;
        final busy =
            window == null
                  ? const <Task>[]
                  : [
                      for (final t in controller.tasks)
                        if (t.id != task.id && t.isActive && !t.isNote && !t.allDay && t.scheduledStart != null && t.scheduledStart!.isBefore(window.end) && t.scheduledEnd!.isAfter(window.start)) t,
                    ]
              ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
        if (busy.isNotEmpty) {
          final items = [for (final t in busy) '«${t.title}» de ${TimeFormat.clock(t.scheduledStart!)} a ${TimeFormat.clock(t.scheduledEnd!)}'];
          detail = 'La ${items.length == 1 ? 'ocupa' : 'ocupan'} ${items.length == 1 ? items.first : '${items.sublist(0, items.length - 1).join(', ')} y ${items.last}'}.';
        }
        // La misma jornada otro día cercano, y la mejor de ese día.
        final later = _withoutCurrent(
          _advisor.placementsFor(
            task: task,
            days: [for (var i = 1; i <= 6; i++) days.first.add(Duration(days: i))],
            part: part,
            agenda: controller.tasks,
            profile: controller.profile,
            now: _now,
            energyState: controller.energyState,
            limit: 1,
            todayStart: controller.morningEnergy,
            todaySpent: controller.spentToday,
          ),
        );
        shown = [...later, ?best]..sort((a, b) => b.score.compareTo(a.score));
      } else {
        final mine = options.first;
        message = '${part.label[0]}${part.label.substring(1)}: tienes libre de ${TimeFormat.clock(mine.gap.start)} a ${TimeFormat.clock(mine.gap.end)}, ${mine.position}.';
        if (best != null && best.part != part && best.score - mine.score >= PlacementAdvisor.recommendGap) {
          message += ' Aunque te recomendaría ${best.part.phrase}: ${_lower(best.explanation.summary)}';
          shown = [...options.take(2), best];
          expression = LeafExpression.worried;
        }
      }
    } else if (options.isEmpty && days.length == 1) {
      final day = days.first;
      final hours = task.hasKnownDuration ? task.durationMinutes! : PlacementAdvisor.nominalMinutes;
      final size = hours >= 60 ? '${hours ~/ 60} h${hours % 60 == 0 ? '' : ' ${hours % 60} min'}' : '$hours min';
      final label = PlacementCard.dayLabel(day, _today);
      message = '${label == 'Hoy' || label == 'Mañana' ? label : 'El ${label.toLowerCase()}'} no tiene espacio para $size';
      expression = LeafExpression.worried;
      noRoom = task.isEvent ? null : day;
      final later = _withoutCurrent(
        _advisor.placementsFor(
          task: task,
          days: [for (var i = 1; i <= 7; i++) day.add(Duration(days: i))],
          agenda: controller.tasks,
          profile: controller.profile,
          now: _now,
          energyState: controller.energyState,
          limit: 1,
          todayStart: controller.morningEnergy,
          todaySpent: controller.spentToday,
        ),
      );
      if (later.isNotEmpty) detail = 'El día más cercano con espacio es ${PlacementCard.dayLabel(later.first.day, _today).toLowerCase()}.';
      shown = later;
    } else if (options.isEmpty) {
      message = 'No encuentro espacio en esos días. ¿Probamos otro?';
      expression = LeafExpression.sad;
    } else {
      final best = options.first;
      final day = PlacementCard.dayLabel(best.day, _today);
      message =
          '${intro == null ? 'Te' : '$intro te'} recomiendo ${day == 'Hoy' || day == 'Mañana' ? day.toLowerCase() : 'el ${day.toLowerCase()}'} ${best.part.phrase.replaceFirst('en la ', 'por la ')}';
    }
    _go(
      _state.copyWith(
        stage: _Stage.placements,
        task: task,
        days: days,
        part: part,
        clearPart: part == null,
        placements: shown,
        clearSelected: true,
        message: message,
        detail: detail,
        noRoom: noRoom,
        expression: expression,
      ),
      record: record,
    );
  }

  /// Reprogramar es mover: el hueco que empieza donde ya estaba se corre para
  /// después de su horario actual (o se descarta si ya no cabe).
  List<Placement> _withoutCurrent(List<Placement> options) {
    final current = widget.reschedule ? widget.task.scheduledStart : null;
    if (current == null) return options;
    final end = widget.task.scheduledEnd ?? current.add(const Duration(minutes: PlacementAdvisor.nominalMinutes));
    final minutes = widget.task.hasKnownDuration ? widget.task.durationMinutes! : PlacementAdvisor.nominalMinutes;
    return [
      for (final option in options)
        if (current.isBefore(option.gap.start) || !current.isBefore(option.gap.end))
          option
        else if (option.gap.end.difference(end).inMinutes >= minutes)
          Placement(
            day: option.day,
            part: option.part,
            gap: AvailableSlot(start: end, end: option.gap.end),
            before: widget.task,
            after: option.after,
            explanation: option.explanation,
            pillars: option.pillars,
          ),
    ];
  }

  void _check(Task task, {bool record = true, bool fromPlacement = false}) {
    final controller = _controller;
    final check = _advisor.checkTime(
      task: task,
      start: task.scheduledStart!,
      agenda: controller.tasks,
      profile: controller.profile,
      now: _now,
      energyState: controller.energyState,
      todayStart: controller.morningEnergy,
      todaySpent: controller.spentToday,
    );
    // Desde una ubicación propuesta y libre, se guarda sin volver a preguntar.
    if (fromPlacement && check.free) {
      _save(task, check: check, fromPlacement: true);
      return;
    }
    final day = DateTime(task.scheduledDate!.year, task.scheduledDate!.month, task.scheduledDate!.day);
    String message;
    String? detail;
    LeafExpression expression;
    String range(Task t) => 'de ${TimeFormat.clock(t.scheduledStart!)} a ${TimeFormat.clock(t.scheduledEnd!)}';
    if (check.free) {
      final before = check.before;
      final after = check.after;
      detail = switch ((before, after)) {
        (null, null) => 'Ese día no tienes nada cerca.',
        (final b?, null) => 'Antes tienes «${b.title}» a las ${TimeFormat.clock(b.scheduledStart!)}; después estás libre.',
        (null, final a?) => 'Antes no tienes nada; después, «${a.title}» a las ${TimeFormat.clock(a.scheduledStart!)}.',
        (final b?, final a?) => 'Antes tienes «${b.title}» a las ${TimeFormat.clock(b.scheduledStart!)}; después, «${a.title}» a las ${TimeFormat.clock(a.scheduledStart!)}.',
      };
      final better = check.better;
      if (better != null) {
        message = 'Está libre, pero te recomiendo ${better.part.phrase.replaceFirst('en la ', 'por la ')}, ${better.position.replaceFirst('con la jornada libre', 'con la jornada libre')}';
        expression = LeafExpression.worried;
      } else {
        message = task.isEvent || check.pillars == null ? 'Está libre' : 'Está libre y me gusta';
        expression = LeafExpression.happy;
      }
    } else if (check.conflicts.isNotEmpty) {
      final names = check.conflicts.map((t) => '«${t.title}»').toList();
      message = 'A esa hora ya tienes: ${names.length == 1 ? names.first : '${names.sublist(0, names.length - 1).join(', ')} y ${names.last}'}';
      detail = '${_capitalize(check.conflicts.map(range).join('; '))}.';
      expression = LeafExpression.worried;
    } else if (check.routine != null) {
      message = 'A esa hora tienes tu rutina «${check.routine}».';
      final routine = _controller.profile.fixedRoutines.where((r) => r.name == check.routine).firstOrNull;
      if (routine != null) {
        final range = routine.timeRange;
        String at(int m) => TimeFormat.clock(day.add(Duration(minutes: m)));
        detail = 'De ${at(range.startMinuteOfDay)} a ${at(range.endMinuteOfDay)}${range.weekdays.length == 7 ? ', todos los días' : ''}.';
      }
      expression = LeafExpression.worried;
    } else {
      message = 'Es tu horario de sueño.';
      final sleep = _controller.profile.sleepWindow;
      String at(int m) => TimeFormat.clock(day.add(Duration(minutes: m)));
      detail = '${sleep == null ? '' : 'Duermes de ${at(sleep.bedMinute)} a ${at(sleep.wakeMinute)}. '}Descansar es lo que te da energía para tus tareas.';
      expression = LeafExpression.worried;
    }
    _go(
      _state.copyWith(stage: _Stage.check, task: task, days: [day], check: check, message: message, detail: detail, expression: expression, fromPlacement: fromPlacement),
      record: record,
    );
  }

  // ---------------------------------------------------------------------------
  // Guardar
  // ---------------------------------------------------------------------------

  /// M3: al mover otra actividad, los dos cambios se confirman juntos.
  VoidCallback? _pendingBoth;

  Future<void> _save(Task task, {TimeCheck? check, bool dateOnly = false, bool fromPlacement = false, bool confirmed = false}) async {
    if (_saving) return;
    if (!confirmed && _state.moving != null && _state.movingFor != null) {
      _pendingBoth = () => _save(task, check: check, dateOnly: dateOnly, fromPlacement: fromPlacement, confirmed: true);
      _go(_state.copyWith(stage: _Stage.confirmMove, task: task, message: '¿Confirmas?', expression: LeafExpression.happy));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final controller = _controller;
    final hook = widget.beforeSave;
    if (hook != null && !await hook()) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'No se pudo guardar. Inténtalo de nuevo.';
      });
      return;
    }
    if (!mounted) return;
    final placed = _state.fixedDay ? task.copyWith(schedulingFlexibility: TaskSchedulingFlexibility.fixed) : task;
    PlanOption option;
    final start = placed.scheduledStart;
    if (dateOnly || start == null) {
      option = PlanOption(kind: PlanOptionKind.dateOnly, label: '', reason: '', date: placed.scheduledDate);
    } else {
      final minutes = placed.hasKnownDuration ? placed.durationMinutes! : PlacementAdvisor.nominalMinutes;
      option = PlanOption(
        kind: fromPlacement ? PlanOptionKind.recommended : PlanOptionKind.requested,
        label: '',
        reason: check?.explanation?.summary ?? '',
        slot: AvailableSlot(
          start: start,
          end: start.add(Duration(minutes: minutes)),
        ),
        outsideHours: check == null ? null : (check.asleep ? 'sleep' : (check.routine != null ? 'routine' : null)),
      );
    }
    final result = await controller.applyPlanOption(placed, option);
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _saving = false;
        _error = result.message;
      });
      return;
    }
    // Se movió otra actividad para hacer espacio: ahora se guarda la original.
    final waiting = _state.movingFor;
    if (waiting != null && _state.moving != null) {
      final original = controller.applyPlanOption(
        waiting,
        PlanOption(
          kind: PlanOptionKind.requested,
          label: '',
          reason: '',
          slot: AvailableSlot(
            start: waiting.scheduledStart!,
            end: waiting.scheduledEnd ?? waiting.scheduledStart!.add(const Duration(minutes: PlacementAdvisor.nominalMinutes)),
          ),
        ),
      );
      final outcome = await original;
      if (!mounted) return;
      Haptics.success();
      _saved = true;
      _showDone(outcome);
      return;
    }
    Haptics.success();
    _saved = true;
    _showDone(result);
  }

  /// L1–L3: «Listo» en el centro con la esfera grande; a los 2 segundos la
  /// sesión se cierra y vuelve el reposo.
  PlanOutcome? _done;

  void _showDone(PlanOutcome outcome) {
    // El sonido va con la pantalla «Listo», apenas aparece.
    unawaited(Sounds.play(outcome.task?.generatedByAlgorithm == true ? AppSound.accept : AppSound.confirm));
    setState(() => _done = outcome);
  }

  String _doneText(PlanOutcome outcome) {
    final task = outcome.task;
    if (task == null) return 'Listo';
    if (task.isNote || task.scheduledDate == null) return '«${task.title}» quedó en Notas';
    final day = TaskLabels.day(task.scheduledDate!, today: _now).toLowerCase();
    final start = task.scheduledStart;
    if (start == null || task.allDay) return 'Listo: «${task.title}» quedó para $day, sin hora';
    return 'Listo: «${task.title}» quedó para $day a las ${TimeFormat.clock(start)}';
  }

  // ---------------------------------------------------------------------------
  // Interfaz
  // ---------------------------------------------------------------------------

  OrbMood get _orb => switch (_state.stage) {
    _Stage.thinking => OrbMood.think,
    _ => switch (_state.expression) {
      LeafExpression.worried || LeafExpression.sad => OrbMood.alert,
      LeafExpression.happy => _state.stage == _Stage.check ? OrbMood.done : OrbMood.ask,
      _ => OrbMood.ask,
    },
  };

  StageTone get _tone => switch (_orb) {
    OrbMood.alert => StageTone.orange,
    OrbMood.done => StageTone.green,
    _ => StageTone.blue,
  };

  Widget _doneScreen(BuildContext context, PlanOutcome outcome) => Scaffold(
    key: const ValueKey('plan-done'),
    backgroundColor: context.moody.background,
    body: LightStage(
      tone: StageTone.green,
      band: 1,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.px(22)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // La esfera baja desde donde estaba y crece.
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: AppMotion.duration(context, const Duration(milliseconds: 520)),
                  curve: Curves.easeOutCubic,
                  builder: (context, t, child) => Transform.translate(
                    offset: Offset(0, -context.px(150) * (1 - t)),
                    child: Transform.scale(scale: .53 + .47 * t, child: child),
                  ),
                  child: MoodyOrb(mood: OrbMood.done, size: context.px(110), onBand: !context.moody.isDark),
                ),
                SizedBox(height: context.px(14)),
                Text(
                  _doneText(outcome),
                  textAlign: TextAlign.center,
                  style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), height: 1.22, fontWeight: FontWeight.w800),
                ),
                if (outcome.task?.isNote == true || outcome.task?.scheduledDate == null)
                  Padding(
                    padding: EdgeInsets.only(top: context.px(4)),
                    child: Text(
                      'Te la recordaré cuando tengas tiempo libre.',
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .85)),
                    ),
                  ),
                SizedBox(height: context.px(14)),
                SizedBox(
                  width: 120,
                  height: 3,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 1, end: 0),
                    duration: const Duration(seconds: 2),
                    onEnd: () {
                      if (mounted) Navigator.pop(context, outcome);
                    },
                    builder: (context, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: Stack(
                        children: [
                          Container(color: Colors.white.withValues(alpha: .3)),
                          FractionallySizedBox(
                            widthFactor: v,
                            child: Container(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final done = _done;
    if (done != null) return _DoneFade(child: _doneScreen(context, done));
    final moody = context.moody;
    final thinking = _state.stage == _Stage.thinking;
    return SessionScaffold(
      eyebrow: _state.stage == _Stage.pickMove
          ? 'Para hacer espacio'
          : _state.stage == _Stage.confirmMove
          ? 'Dos cambios'
          : _state.moving != null
          ? 'Mover «${_state.task.title}»'
          : (_state.stage == _Stage.pickTime && _state.task.scheduledDate != null
                ? '${TaskLabels.day(_state.task.scheduledDate!, today: _now)}${_state.part == null ? '' : ' ${_state.part!.phrase}'}'
                : (_state.stage == _Stage.check && _state.check != null
                      ? '${TaskLabels.day(_state.check!.start, today: _now)} ${TimeFormat.clock(_state.check!.start)}${_state.task.isEvent ? '–${TimeFormat.clock(_state.check!.end)}' : ''}'
                      : _state.task.title)),
      message: thinking ? 'Revisando tu agenda…' : _state.message,
      detail: thinking ? null : _state.detail,
      messageKey: ValueKey('conv-message-${_state.message}'),
      orb: _orb,
      tone: _tone,
      onBack: _history.isEmpty || _saving ? null : _back,
      howTo: _state.stage == _Stage.placements || _state.stage == _Stage.askPart ? () => showHowDecide(context, reschedule: widget.reschedule) : null,
      work: _state.task,
      actions: thinking || _done != null ? const [] : _actions(context, moody),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (thinking)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Center(
                child: MoodyOrb(mood: OrbMood.think, size: context.px(80), onBand: false),
              ),
            )
          else
            AnimatedSwitcher(
              duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
              child: KeyedSubtree(key: ValueKey('${_state.stage}-${_history.length}'), child: _body(context, moody)),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: AppColors.red),
              ),
            ),
        ],
      ),
    );
  }

  /// Ir de un lugar elegido (U1, U2, U3) a H1, con la rueda en la hora sugerida.
  void _choosePlacement(Task task, Placement chosen) => _go(
    _state.copyWith(
      stage: _Stage.pickTime,
      task: task.copyWith(scheduledDate: chosen.day),
      gap: chosen.gap,
      message: '¿A qué hora?',
      detail: 'Tienes libre de ${TimeFormat.clock(chosen.gap.start)} a ${TimeFormat.clock(chosen.gap.end)}. Te sugiero las ${TimeFormat.clock(chosen.gap.start)}.',
      part: chosen.part,
      expression: LeafExpression.question,
    ),
  );

  /// «Ver por qué» de una hora revisada (V1, V2): tu hora frente a la mejor.
  void _whyCheck(TimeCheck check, DateTime day) {
    final pillars = check.pillars;
    if (pillars == null || check.explanation == null) return;
    final best = check.best;
    final mine = Placement(
      day: day,
      part: PillarScorer.partOf(check.start),
      gap: AvailableSlot(start: check.start, end: check.end),
      explanation: check.explanation!,
      pillars: pillars,
      before: check.before,
      after: check.after,
    );
    final options = [mine, if (best != null && best.score > pillars.total) best];
    showWhy(context, options: options, selected: 0, best: options.length - 1, today: _today);
  }

  /// Los botones de abajo, cerca del pulgar (`.cta` del artifact).
  List<Widget> _actions(BuildContext context, MoodyColors moody) {
    final task = _state.task;
    final glow = _tone.colorFor(moody.isDark);
    switch (_state.stage) {
      case _Stage.placements:
        final options = _state.placements;
        return [
          if (_state.noRoom case final day?)
            MoodyButton.secondary(
              key: const ValueKey('placements-date-only'),
              label: 'Dejarla ese día sin hora',
              onPressed: _saving ? null : () => _save(task.withoutSchedule().copyWith(scheduledDate: day), dateOnly: true),
            ),
          MoodyButton.link(key: const ValueKey('placements-other-day'), label: options.isEmpty ? 'Elegir otro día' : 'Otro día', onPressed: () => _askDay(task.withoutSchedule())),
        ];
      case _Stage.pickTime:
        return [
          ValueListenableBuilder<TimeOfDay?>(
            valueListenable: _picked,
            builder: (context, time, _) => MoodyButton(
              key: const ValueKey('time-apply'),
              label: time == null ? 'Guardar' : 'Guardar a las ${TimeFormat.parts(time.hour, time.minute)}',
              glow: glow,
              onPressed: time == null || _saving ? null : () => _check(task.copyWith(scheduledHour: time.hour, scheduledMinute: time.minute), fromPlacement: true),
            ),
          ),
          if (!task.isEvent)
            MoodyButton.link(
              key: const ValueKey('time-none'),
              label: 'Sin hora, solo ese día',
              onPressed: _saving ? null : () => _save(task.withoutSchedule().copyWith(scheduledDate: task.scheduledDate), dateOnly: true),
            ),
        ];
      case _Stage.askEventTimes:
        return [
          ValueListenableBuilder<(int, int, int)?>(
            valueListenable: _eventTimes,
            builder: (context, times, _) => MoodyButton(
              key: const ValueKey('event-times-ok'),
              label: 'Revisar',
              onPressed: times == null ? null : () => _check(task.copyWith(scheduledHour: times.$1, scheduledMinute: times.$2, durationMinutes: times.$3)),
            ),
          ),
        ];
      case _Stage.check:
        final check = _state.check!;
        if (check.free) {
          final better = check.better;
          if (better == null) {
            return [
              MoodyButton(
                key: const ValueKey('plan-save'),
                label: 'Guardar',
                glow: glow,
                loading: _saving,
                onPressed: () => _save(task, check: check, fromPlacement: _state.fromPlacement),
              ),
            ];
          }
          return [
            MoodyButton(
              key: const ValueKey('better-other'),
              label: 'Ver esa opción',
              glow: glow,
              onPressed: () => _go(
                _state.copyWith(
                  stage: _Stage.pickTime,
                  task: task.withoutSchedule().copyWith(scheduledDate: better.day, durationMinutes: task.durationMinutes),
                  gap: better.gap,
                  part: better.part,
                  message: '¿A qué hora?',
                  detail: 'Tienes libre de ${TimeFormat.clock(better.gap.start)} a ${TimeFormat.clock(better.gap.end)}. Te sugiero las ${TimeFormat.clock(better.gap.start)}.',
                  expression: LeafExpression.question,
                ),
              ),
            ),
            MoodyButton.secondary(
              key: const ValueKey('plan-save'),
              label: 'Mantener mi horario',
              onPressed: _saving ? null : () => _save(task, check: check, fromPlacement: _state.fromPlacement),
            ),
          ];
        }
        // V3–V5: la salida recomendada primero, con su regla; luego las demás.
        final advice = check.asleep
            ? null
            : _advisor.adviseConflict(
                task: task,
                check: check,
                agenda: _controller.tasks,
                profile: _controller.profile,
                now: _now,
                todayStart: _controller.morningEnergy,
                todaySpent: _controller.spentToday,
              );
        final canMove = check.conflicts.any((t) => !t.isFixed || !t.isEvent);
        final recommended = switch (advice?.choice) {
          ConflictChoice.otherMoment => 'conflict-other',
          ConflictChoice.moveOther => canMove ? 'conflict-move' : 'conflict-other',
          ConflictChoice.both || ConflictChoice.keepAnyway => 'conflict-keep',
          null => 'conflict-other',
        };
        final moveLabel = check.conflicts.length == 1 ? 'Mover «${check.conflicts.first.title}»' : 'Mover lo otro';
        final options = <(String, String, VoidCallback)>[
          ('conflict-other', 'Buscar otro momento', () => _askDay(task.withoutSchedule().copyWith(durationMinutes: task.durationMinutes))),
          if (canMove) ('conflict-move', moveLabel, () => _go(_state.copyWith(stage: _Stage.pickMove, message: '¿Cuál quieres mover?', expression: LeafExpression.question))),
          ('conflict-keep', advice?.choice == ConflictChoice.both ? 'Hacer las dos a la vez' : 'Guardar de todas formas', () => _save(task, check: check)),
        ]..sort((a, b) => (a.$1 == recommended ? 0 : 1).compareTo(b.$1 == recommended ? 0 : 1));
        final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF0B9A64);
        return [
          for (final (key, label, onTap) in options) ...[
            if (key == recommended)
              MoodyButton.recommended(key: ValueKey(key), label: label, onPressed: _saving ? null : onTap)
            else
              MoodyButton.secondary(key: ValueKey(key), label: label, onPressed: _saving ? null : onTap),
            if (key == recommended)
              Text(
                advice == null ? 'Te recomiendo esta: descansar es lo que te da energía.' : 'Te recomiendo esta · Regla ${advice.rule} de 5: ${advice.reason}',
                key: const ValueKey('conflict-rule'),
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: green, fontWeight: FontWeight.w800, fontSize: context.px(10)),
              ),
          ],
        ];
      case _Stage.notAdvised:
        final tomorrow = _today.add(const Duration(days: 1));
        return [
          MoodyButton(
            key: const ValueKey('late-tomorrow'),
            label: 'Mejor mañana',
            onPressed: () => _route(task.copyWith(scheduledDate: tomorrow)),
          ),
          MoodyButton.secondary(
            key: const ValueKey('late-anyway'),
            label: 'Hacerlo igual',
            onPressed: _saving ? null : () => _save(task.withoutSchedule().copyWith(scheduledDate: _today), dateOnly: true),
          ),
        ];
      case _Stage.confirmMove:
        return [
          MoodyButton(key: const ValueKey('confirm-both'), label: 'Confirmar los dos', glow: glow, loading: _saving, onPressed: _pendingBoth),
          MoodyButton.link(key: const ValueKey('confirm-back'), label: 'Volver', onPressed: _saving ? null : _back),
        ];
      default:
        return const [];
    }
  }

  String _partWords(DayPart part) => switch (part) {
    DayPart.morning => 'por la mañana',
    DayPart.afternoon => 'por la tarde',
    _ => 'por la noche',
  };

  Widget _choices(List<(String, String, IconData?, VoidCallback)> options, {String? recommended}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (key, label, icon, onTap) in options)
        Padding(
          padding: EdgeInsets.only(bottom: context.px(Medidas.separacionOpciones)),
          child: _Choice(key: ValueKey(key), label: label, icon: icon, onTap: _saving ? null : onTap, recommended: key == recommended),
        ),
    ],
  );

  Widget _body(BuildContext context, MoodyColors moody) {
    final task = _state.task;
    switch (_state.stage) {
      case _Stage.thinking:
        return const SizedBox(height: 40, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
      case _Stage.askDay:
        final tomorrow = _today.add(const Duration(days: 1));
        final sunday = _today.add(Duration(days: 7 - _today.weekday));
        if (_state.lateToday) {
          return _choices(recommended: 'day-tomorrow', [
            ('day-tomorrow', 'Mañana · ${_weekday(tomorrow)}', Icons.wb_twilight_rounded, () => _route(task.copyWith(scheduledDate: tomorrow))),
            if (!task.isEvent)
              (
                'day-week',
                'Esta semana · hasta el domingo',
                Icons.date_range_rounded,
                () => _placements(task, _daysBetween(tomorrow, sunday.isAfter(tomorrow) ? sunday : tomorrow.add(const Duration(days: 6)))),
              ),
            (
              'day-pick',
              'Elegir día',
              Icons.calendar_month_rounded,
              () async {
                final picked = await showDateDialog(context, initial: tomorrow, first: _today);
                if (picked?.date != null && mounted) _route(task.copyWith(scheduledDate: picked!.date));
              },
            ),
            (
              'day-today-anyway',
              'Hacerlo hoy de todos modos',
              Icons.nightlight_round,
              () => _go(
                _state.copyWith(
                  stage: _Stage.notAdvised,
                  message: 'No te lo recomiendo',
                  detail: 'Dormir bien es lo que te da energía mañana. Si lo haces hoy, mañana empezarás con menos.',
                  expression: LeafExpression.worried,
                ),
              ),
            ),
          ]);
        }
        final moveBest = (_state.moving != null || (widget.reschedule && !task.isEvent)) && _state.placements.isNotEmpty ? _state.placements.first : null;
        return _choices(recommended: moveBest == null ? null : 'move-best', [
          if (moveBest != null)
            (
              'move-best',
              _state.moving == null
                  ? '${PlacementCard.dayLabel(moveBest.day, _today)} ${_partWords(moveBest.part)} · te sugiero las ${TimeFormat.clock(moveBest.gap.start)}'
                  : '${PlacementCard.dayLabel(moveBest.day, _today)} ${TimeFormat.clock(moveBest.gap.start)} · ${moveBest.position}',
              Icons.auto_awesome_rounded,
              () => _go(
                _state.copyWith(
                  stage: _Stage.pickTime,
                  task: task.copyWith(scheduledDate: moveBest.day),
                  gap: moveBest.gap,
                  part: moveBest.part,
                  message: '¿A qué hora?',
                  detail: 'Tienes libre de ${TimeFormat.clock(moveBest.gap.start)} a ${TimeFormat.clock(moveBest.gap.end)}. Te sugiero las ${TimeFormat.clock(moveBest.gap.start)}.',
                  expression: LeafExpression.question,
                ),
              ),
            ),
          ('day-today', widget.reschedule && DateUtils.isSameDay(widget.task.scheduledDate, _today) ? 'Hoy más tarde' : 'Hoy · ${_weekday(_today)}', Icons.today_rounded, () => _route(task.copyWith(scheduledDate: _today))),
          ('day-tomorrow', 'Mañana · ${_weekday(tomorrow)}', Icons.wb_twilight_rounded, () => _route(task.copyWith(scheduledDate: tomorrow))),
          if (!task.isEvent) ('day-week', 'Esta semana · hasta el domingo', Icons.date_range_rounded, () => _placements(task, _daysBetween(_today, sunday.isAfter(_today) ? sunday : tomorrow))),
          (
            'day-pick',
            task.isEvent ? 'Elegir día' : 'Elegir día · o antes o después de',
            Icons.calendar_month_rounded,
            () async {
              final picked = await showDateDialog(context, initial: _today, first: _today);
              if (picked?.date != null && mounted) _route(task.copyWith(scheduledDate: picked!.date));
            },
          ),
          if (!task.isEvent && _state.moving == null) ('day-none', widget.reschedule ? 'Sin fecha · pasa a Notas' : 'Sin fecha · se guarda como nota', Icons.inbox_rounded, () => _save(task.withoutSchedule(), dateOnly: true)),
        ]);
      case _Stage.askEventTimes:
        return _EventTimes(key: const ValueKey('event-times'), task: task, onChanged: (hour, minute, duration) => _eventTimes.value = (hour, minute, duration));
      case _Stage.askFlex:
        final date = _state.days.first;
        return _choices([
          (
            'flex-only',
            'Solo ese día',
            Icons.lock_rounded,
            () {
              _state = _state.copyWith(fixedDay: true);
              _askPart(task, date);
            },
          ),
          ('flex-before', 'Antes o ese día', Icons.west_rounded, () => _placements(task, _daysBetween(_today, date))),
          ('flex-after', 'Ese día o después', Icons.east_rounded, () => _placements(task, _daysBetween(date, date.add(const Duration(days: 2))))),
        ]);
      case _Stage.askPart:
        final day = _state.days.first;
        final parts = _advisor.dayParts(day, _controller.profile, _now);
        // J1: Moody ya comparó las jornadas y recomienda una, sin elegirla.
        final best = _advisor.placementsFor(
          task: task,
          days: [day],
          agenda: _controller.tasks,
          profile: _controller.profile,
          now: _now,
          limit: 1,
          todayStart: _controller.morningEnergy,
          todaySpent: _controller.spentToday,
        );
        return _choices(recommended: best.isEmpty || parts.length < 2 ? null : 'part-${best.first.part.name}', [
          for (final window in parts)
            (
              'part-${window.part.name}',
              '${window.part.label} · ${window.rangeLabel(_now)}',
              switch (window.part) {
                DayPart.morning => Icons.wb_sunny_rounded,
                DayPart.afternoon => Icons.light_mode_outlined,
                DayPart.night => Icons.nightlight_round,
              },
              () => _placements(task, [day], part: window.part),
            ),
          ('part-any', 'Que Moody elija', Icons.auto_awesome_rounded, () => _placements(task, [day])),
        ]);
      case _Stage.placements:
        final options = _state.placements;
        final selected = _state.selected;
        if (options.isEmpty) return const SizedBox.shrink();
        final best = options.reduce((a, b) => a.score >= b.score ? a : b);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, option) in options.indexed)
              Padding(
                padding: EdgeInsets.only(bottom: context.px(Medidas.separacionOpciones)),
                child: PlacementCard(
                  key: ValueKey('placement-card-$i'),
                  placement: option,
                  today: _today,
                  best: identical(option, best),
                  bestScore: best.score,
                  selected: selected == i,
                  onTap: () => setState(() => _state = _state.copyWith(selected: i)),
                  onWhy: () => showWhy(context, options: options, selected: i, best: options.indexOf(best), today: _today),
                  onChoose: () => _choosePlacement(task, options[i]),
                ),
              ),
          ],
        );
      case _Stage.pickTime:
        final gap = _state.gap!;
        final sleep = _controller.profile.sleepWindow;
        return _TimeStep(
          key: const ValueKey('conv-time'),
          task: task,
          gap: gap,
          agenda: _controller.tasks.where((t) => t.id != task.id).toList(),
          wake: sleep?.wakeMinute ?? 7 * 60,
          bed: sleep?.bedMinute ?? 23 * 60,
          onChanged: (time) => _picked.value = time,
        );
      case _Stage.check:
        final check = _state.check!;
        final day = _state.days.first;
        final sleep = _controller.profile.sleepWindow;
        final pillars = check.pillars;
        final best = check.best;
        void why() => _whyCheck(check, day);
        final lane = _DayLane(
          key: const ValueKey('day-preview'),
          day: day,
          wake: sleep?.wakeMinute ?? 7 * 60,
          bed: sleep?.bedMinute ?? 23 * 60,
          busy: [
            for (final t in _controller.tasks)
              if (t.id != task.id && t.isActive && !t.isNote && !t.allDay && t.scheduledStart != null && DateUtils.isSameDay(t.scheduledStart, day)) t,
          ],
          mine: (check.start, check.end, TimeFormat.clock(check.start)),
          warn: !check.free,
          twoRows: true,
        );
        final scoreLine = pillars == null || task.isEvent || !check.free
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      check.better == null
                          ? '${pillars.label} de 10 · ${best == null || best.score <= pillars.total ? 'el mejor lugar de ese día' : 'cerca del mejor (${best.pillars.label})'}'
                          : 'Tu hora: ${pillars.label} · la mía: ${check.better!.pillars.label}',
                      key: const ValueKey('check-score'),
                      style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: 12.5),
                    ),
                    if (check.explanation != null)
                      InkWell(
                        key: const ValueKey('check-why'),
                        onTap: why,
                        child: Text(
                          '  ·  Ver por qué',
                          style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 12.5, decoration: TextDecoration.underline),
                        ),
                      ),
                  ],
                ),
              );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (check.free) ?scoreLine, lane]);
      case _Stage.notAdvised:
        return const SizedBox.shrink();
      case _Stage.confirmMove:
        final moved = _state.task;
        final original = _state.moving!;
        final waiting = _state.movingFor!;
        String when(Task t) => t.scheduledStart == null
            ? (t.scheduledDate == null ? 'Sin fecha' : '${TaskLabels.day(t.scheduledDate!, today: _now)} · sin hora')
            : '${TaskLabels.day(t.scheduledStart!, today: _now)} ${TimeFormat.clock(t.scheduledStart!)}${t.isEvent && t.scheduledEnd != null ? '–${TimeFormat.clock(t.scheduledEnd!)}' : ''}';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ChangeRow(key: const ValueKey('confirm-moved'), from: (original.title, when(original)), to: (moved.title, when(moved))),
            const SizedBox(height: 8),
            _ChangeRow(key: const ValueKey('confirm-new'), to: (waiting.title, when(waiting))),
          ],
        );
      case _Stage.pickMove:
        final check = _state.check!;
        // M1: se recomienda la flexible de menor importancia.
        final movable = check.conflicts.where((t) => !t.isFixed || !t.isEvent).toList()..sort((a, b) => (a.importance ?? 2).compareTo(b.importance ?? 2));
        return _choices(recommended: movable.isEmpty ? null : 'move-${movable.first.id}', [
          for (final other in check.conflicts)
            (
              'move-${other.id}',
              '${other.title} · ${TimeFormat.clock(other.scheduledStart!)} · ${other.isFixed && other.isEvent ? 'fija 🔒' : 'flexible'}',
              other.isEvent ? Icons.event_rounded : Icons.check_circle_outline_rounded,
              () {
                _state = _state.copyWith(moving: other, movingFor: task);
                _askDay(other.withoutSchedule().copyWith(durationMinutes: other.durationMinutes));
              },
            ),
        ]);
    }
  }
}

String _weekday(DateTime day) {
  const names = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
  return '${names[day.weekday - 1]} ${day.day}';
}

String _lower(String text) => text.isEmpty ? text : '${text[0].toLowerCase()}${text.substring(1)}';
String _capitalize(String text) => text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.label, this.icon, this.onTap, this.recommended = false});

  /// «Nombre · detalle»: lo que va después de « · » se ve pequeño a la derecha.
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool recommended;

  @override
  Widget build(BuildContext context) {
    final split = label.indexOf(' · ');
    return OpcionMoody(label: split < 0 ? label : label.substring(0, split), detail: split < 0 ? null : label.substring(split + 3), icon: icon, recommended: recommended, onTap: onTap);
  }
}

/// H1 · «¿A qué hora?»: el día en una franja, con lo ocupado y la actividad en
/// verde (naranja si cae sobre algo), y dos ruedas que ya vienen en la hora
/// sugerida. Se guarda con un toque.
class _TimeStep extends StatefulWidget {
  const _TimeStep({super.key, required this.task, required this.gap, required this.agenda, required this.wake, required this.bed, required this.onChanged});

  final Task task;
  final AvailableSlot gap;
  final List<Task> agenda;

  /// Despertar y acostarse, en minutos del día.
  final int wake;
  final int bed;

  /// La hora que marcan las ruedas; los botones de abajo la usan.
  final ValueChanged<TimeOfDay> onChanged;

  @override
  State<_TimeStep> createState() => _TimeStepState();
}

class _TimeStepState extends State<_TimeStep> {
  late int _hour;
  late int _minute;

  @override
  void initState() {
    super.initState();
    final start = widget.gap.start;
    final rounded = start.hour * 60 + (start.minute + 4) ~/ 5 * 5;
    _hour = (rounded ~/ 60) % 24;
    _minute = rounded % 60;
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  void _report() {
    if (mounted) widget.onChanged(TimeOfDay(hour: _hour, minute: _minute));
  }

  DateTime get _day => DateTime(widget.gap.start.year, widget.gap.start.month, widget.gap.start.day);
  DateTime get _start => _day.add(Duration(hours: _hour, minutes: _minute));
  int get _length => widget.task.durationMinutes ?? (widget.task.isEvent ? 60 : 30);
  DateTime get _end => _start.add(Duration(minutes: _length));

  /// Lo que ocupa ese día, con su inicio y fin.
  List<Task> get _busy => [
    for (final t in widget.agenda)
      if (t.isActive && !t.isNote && !t.allDay && t.scheduledStart != null && DateUtils.isSameDay(t.scheduledStart, _day)) t,
  ];

  Task? get _clash {
    for (final t in _busy) {
      if (t.scheduledStart!.isBefore(_end) && t.scheduledEnd!.isAfter(_start)) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final clash = _clash;
    final clock = TimeFormat.clock(_start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DayLane(day: _day, wake: widget.wake, bed: widget.bed, busy: _busy, gap: widget.gap, mine: (_start, _end, clock), warn: clash != null),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _BigWheel(
              key: const ValueKey('time-hour'),
              label: 'Hora',
              wide: !TimeFormat.use24Hours,
              items: [for (var h = 0; h < 24; h++) TimeFormat.use24Hours ? '$h' : '${TimeFormat.hour12(h)} ${h < 12 ? 'a. m.' : 'p. m.'}'],
              initial: _hour,
              warn: clash != null,
              onChanged: (i) {
                setState(() => _hour = i);
                _report();
              },
            ),
            const SizedBox(width: 8),
            _BigWheel(
              key: const ValueKey('time-minute'),
              label: 'Minutos',
              items: [for (var m = 0; m < 60; m += 5) m.toString().padLeft(2, '0')],
              initial: _minute ~/ 5,
              warn: clash != null,
              onChanged: (i) {
                setState(() => _minute = i * 5);
                _report();
              },
            ),
          ],
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
          child: clash == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Ese espacio lo ocupa «${clash.title}», de ${TimeFormat.clock(clash.scheduledStart!)} a ${TimeFormat.clock(clash.scheduledEnd!)}.',
                    key: const ValueKey('time-clash'),
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: AppColors.amber, fontWeight: FontWeight.w800),
                  ),
                ),
        ),
      ],
    );
  }
}

/// El día como una franja: de despertar a dormir, con lo ocupado en gris, el
/// hueco libre teñido y la actividad que se ubica.
class _DayLane extends StatelessWidget {
  const _DayLane({super.key, required this.day, required this.wake, required this.bed, required this.busy, this.gap, required this.mine, required this.warn, this.twoRows = false});

  /// Lo que había arriba y lo propio abajo (al revisar una hora).
  final bool twoRows;
  final DateTime day;
  final int wake;
  final int bed;
  final List<Task> busy;
  final AvailableSlot? gap;
  final (DateTime, DateTime, String) mine;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final from = wake;
    final to = bed > wake ? bed : 24 * 60;
    double at(DateTime t) => ((t.difference(day).inMinutes - from) / (to - from)).clamp(0.0, 1.0);
    String label(int minutes) => TimeFormat.clock(day.add(Duration(minutes: minutes)));
    final mineColor = warn ? AppColors.amber : AppColors.leaf;
    return Container(
      key: const ValueKey('time-lane'),
      padding: context.pad(7, 7, 7, 7),
      decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(13)), boxShadow: Superficie.sombra(context)),
      child: Column(
        children: [
          SizedBox(
            height: context.px(warn || twoRows ? 48 : 24),
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth;
                // Si se cruza, lo propio va en una segunda fila para no taparse.
                Widget block(DateTime a, DateTime b, {required Widget child, required BoxDecoration decoration, Key? key}) {
                  final w = ((at(b) - at(a)) * width).clamp(key == null ? 6.0 : 40.0, width);
                  final second = (warn || twoRows) && key != null;
                  return AnimatedPositioned(
                    key: key,
                    duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
                    left: (at(a) * width).clamp(0.0, width - w),
                    width: w,
                    top: context.px(second ? 26 : 2),
                    height: context.px(20),
                    child: Container(decoration: decoration, padding: EdgeInsets.symmetric(horizontal: context.px(4)), alignment: Alignment.centerLeft, child: child),
                  );
                }

                Text tiny(String text, Color color) => Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: AppText.caption.copyWith(color: color, fontSize: context.px(8.5), fontWeight: FontWeight.w800),
                );
                return Container(
                  decoration: BoxDecoration(color: Superficie.fondo(context), borderRadius: BorderRadius.circular(context.px(6))),
                  child: Stack(
                    children: [
                      if (gap case final gap?)
                        block(
                          gap.start,
                          gap.end,
                          decoration: BoxDecoration(color: AppColors.leaf.withValues(alpha: .08), borderRadius: BorderRadius.circular(5)),
                          child: const SizedBox.shrink(),
                        ),
                      for (final t in busy)
                        block(
                          t.scheduledStart!,
                          t.scheduledEnd!,
                          decoration: BoxDecoration(
                            color: moody.surfaceSunken,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: moody.stroke),
                          ),
                          child: tiny(t.title, moody.textSecondary),
                        ),
                      block(
                        mine.$1,
                        mine.$2,
                        key: const ValueKey('time-lane-mine'),
                        decoration: BoxDecoration(
                          color: mineColor.withValues(alpha: .24),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: mineColor, width: 1.4),
                          boxShadow: [BoxShadow(color: mineColor.withValues(alpha: .35), blurRadius: 10)],
                        ),
                        child: tiny(mine.$3, warn ? AppColors.amber : AppColors.leafDeep),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(height: context.px(3)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (i, m) in [from, if (from < 12 * 60) 12 * 60, if (to > 18 * 60) 18 * 60, to].indexed) ...[
                if (i > 0) const Spacer(),
                Flexible(
                  flex: 4,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label(m % (24 * 60)), maxLines: 1, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(8))),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Una rueda grande con su nombre arriba, como la del reloj del teléfono.
class _BigWheel extends StatelessWidget {
  const _BigWheel({super.key, required this.label, required this.items, required this.initial, required this.onChanged, this.warn = false, this.wide = false, this.compact = false});

  final String label;
  final List<String> items;
  final int initial;
  final ValueChanged<int> onChanged;
  final bool warn;
  final bool wide;

  /// Más baja, sin nombre: para dos pares en una pantalla.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final family = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    return Container(
      width: context.px(wide ? 112 : 92),
      padding: EdgeInsets.only(top: context.px(compact ? 2 : 6), bottom: context.px(compact ? 2 : 4)),
      decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: Superficie.sombra(context)),
      child: Column(
        children: [
          if (!compact)
            Text(
              label,
              style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9), fontWeight: FontWeight.w800),
            ),
          SizedBox(
            height: context.px(compact ? 66 : 80),
            child: CupertinoPicker(
              itemExtent: context.px(23),
              scrollController: FixedExtentScrollController(initialItem: initial),
              selectionOverlay: AnimatedContainer(
                duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
                margin: EdgeInsets.symmetric(horizontal: context.px(7)),
                // Translúcido: la rueda dibuja la selección encima del número.
                decoration: BoxDecoration(
                  color: context.moody.textPrimary.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(context.px(10)),
                  border: warn ? Border.all(color: AppColors.amber, width: 1.5) : null,
                ),
              ),
              onSelectedItemChanged: (index) {
                Haptics.selection();
                onChanged(index);
              },
              children: [
                for (final item in items)
                  Center(
                    child: Text(
                      item,
                      style: TextStyle(fontFamily: family, color: warn ? AppColors.amber : moody.textPrimary, fontSize: context.px(wide ? 14 : 17), fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// M3: un cambio, «antes → después» o «+ nuevo».
class _ChangeRow extends StatelessWidget {
  const _ChangeRow({super.key, this.from, required this.to});

  final (String, String)? from;
  final (String, String) to;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget card((String, String) item, {bool old = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: old ? moody.surfaceSunken : AppColors.leaf.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: old ? moody.stroke : AppColors.leafDeep.withValues(alpha: .6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.$1,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(color: old ? moody.textMuted : moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 14, decoration: old ? TextDecoration.lineThrough : null),
            ),
            Text(item.$2, style: AppText.caption.copyWith(color: old ? moody.textMuted : moody.textSecondary, fontSize: 12)),
          ],
        ),
      ),
    );
    return Row(
      children: [
        if (from case final old?) card(old, old: true) else const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Icon(from == null ? Icons.add_rounded : Icons.arrow_forward_rounded, size: 20, color: moody.textSecondary),
        ),
        card(to),
      ],
    );
  }
}

/// EV3: inicio y fin con dos pares de ruedas. Al mover el inicio se conserva
/// la duración.
class _EventTimes extends StatefulWidget {
  const _EventTimes({super.key, required this.task, required this.onChanged});

  final Task task;

  /// Inicio (hora y minuto) y duración; «Revisar», abajo, los usa.
  final void Function(int hour, int minute, int duration) onChanged;

  @override
  State<_EventTimes> createState() => _EventTimesState();
}

class _EventTimesState extends State<_EventTimes> {
  late int _start = (widget.task.scheduledHour ?? 9) * 60 + (widget.task.scheduledMinute ?? 0) ~/ 5 * 5;
  late int _length = widget.task.hasKnownDuration ? widget.task.durationMinutes! : 60;

  int get _end => (_start + _length) % (24 * 60);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  void _report() {
    if (mounted) widget.onChanged(_start ~/ 60, _start % 60, _length);
  }

  Widget _pair(String title, int minutes, String key, int version, ValueChanged<int> onChanged) {
    final moody = context.moody;
    return Column(
      children: [
        Text(
          title,
          style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10.5)),
        ),
        SizedBox(height: context.px(2)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _BigWheel(
              key: ValueKey('$key-hour-$version'),
              label: 'Hora',
              compact: true,
              wide: !TimeFormat.use24Hours,
              items: [for (var h = 0; h < 24; h++) TimeFormat.use24Hours ? '$h' : '${TimeFormat.hour12(h)} ${h < 12 ? 'a. m.' : 'p. m.'}'],
              initial: minutes ~/ 60,
              onChanged: (h) => onChanged(h * 60 + minutes % 60),
            ),
            const SizedBox(width: 8),
            _BigWheel(
              key: ValueKey('$key-minute-$version'),
              label: 'Minutos',
              compact: true,
              items: [for (var m = 0; m < 60; m += 5) m.toString().padLeft(2, '0')],
              initial: minutes % 60 ~/ 5,
              onChanged: (i) => onChanged(minutes ~/ 60 * 60 + i * 5),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _pair('Inicio', _start, 'event-start', 0, (value) {
        setState(() => _start = value);
        _report();
      }),
      SizedBox(height: context.px(8)),
      _pair('Fin', _end, 'event-end', _start, (value) {
        final length = (value - _start) % (24 * 60);
        setState(() => _length = length == 0 ? 5 : length);
        _report();
      }),
    ],
  );
}

/// Abre la conversación; devuelve el resultado ya guardado (o `null`).
Future<PlanOutcome?> showPlanConversation(BuildContext context, Task task, {bool reschedule = false, Future<bool> Function()? beforeSave}) => openMoodySession<PlanOutcome>(context, (_) => PlanConversation(task: task, reschedule: reschedule, beforeSave: beforeSave));

/// «Listo» se enciende sobre la sesión, sin saltos.
class _DoneFade extends StatelessWidget {
  const _DoneFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.duration(context, const Duration(milliseconds: 360)),
    builder: (context, t, child) => ColoredBox(
      color: context.moody.background,
      child: Opacity(opacity: .25 + .75 * t, child: child),
    ),
    child: child,
  );
}
