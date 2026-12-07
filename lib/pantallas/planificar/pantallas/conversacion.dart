// Qué hace: 3 · Planificar (S0, D1–D3, F1, J1, U1–U5, H1–H2, V1–V5, M1–M3, L1–L3) y
//   4 · Eventos (EV1–EV4): la conversación paso a paso.
// Usado por: comun/navegacion/flujos.dart
// Depende de: algoritmo/espacios_libres.dart, algoritmo/nota_por_pilares.dart,
//   algoritmo/recomendar_al_planificar.dart, algoritmo/recomendar_lugar.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/expresion_de_moody.dart,
//   comun/componentes/ruedas_de_hora.dart, comun/componentes/sesion_con_moody.dart,
//   comun/diseno/escala.dart, comun/diseno/luz_de_fondo.dart,
//   comun/diseno/tema.dart, comun/navegacion/abrir_sesion_con_moody.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/moody/componentes/titular.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/componentes/piezas_de_la_conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   servicios/formato_de_hora.dart, servicios/sonidos.dart,
//   servicios/vibracion.dart, paquete provider
// Notas: Se puede volver atrás en cada paso; nada se guarda hasta el final.
//   Reprogramar usa la misma conversación.
import '../../completar/pantallas/hoja_como_te_fue.dart' show FeelingResult, showFeelingDialog;
import '../../../comun/componentes/cambio_rodante.dart' show boldSpan;
import '../../../comun/componentes/ruedas_de_hora.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../algoritmo/espacios_libres.dart';
import '../../../algoritmo/nota_por_pilares.dart' show PillarScorer;
import '../../../algoritmo/recomendar_lugar.dart';
import '../../../algoritmo/recomendar_al_planificar.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/expresion_de_moody.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/componentes/sesion_con_moody.dart';
import '../../moody/componentes/titular.dart';
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../../servicios/sonidos.dart';
import 'ver_por_que.dart';
import '../../crear/componentes/campos_y_selectores.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../componentes/paso_de_la_hora.dart';
import '../componentes/piezas_de_la_conversacion.dart';

/// Pasos de la conversación.
enum _Stage { thinking, askPast, pickPastTime, askDay, askEventTimes, askFlex, placements, pickTime, check, pickMove, notAdvised, confirmMove }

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
  const PlanConversation({super.key, required this.task, this.reschedule = false, this.beforeSave, this.onSaved});

  final Task task;

  /// Avisa apenas algo quedó guardado. Si la persona se va con el menú
  /// durante el «Listo», la sesión se cierra sin resultado, pero lo guardado
  /// no se pierde: quien abrió la conversación lo recibe por aquí.
  final void Function(PlanOutcome outcome)? onSaved;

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
    _pastMinute.dispose();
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
    if (_alreadyPast(task)) return _askPast(task, record: record);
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

  /// Un día (o una hora) que ya pasó: no se agenda, se registra.
  bool _alreadyPast(Task task) {
    final date = task.scheduledDate;
    if (date == null || _state.moving != null || task.isNote) return false;
    final day = DateTime(date.year, date.month, date.day);
    if (day.isBefore(_today)) return true;
    final start = task.scheduledStart;
    if (day != _today || start == null || task.allDay) return false;
    return !start.add(Duration(minutes: task.hasKnownDuration ? task.durationMinutes! : PlacementAdvisor.nominalMinutes)).isAfter(_now);
  }

  void _askPast(Task task, {bool record = true}) {
    final day = TaskLabels.day(task.scheduledDate!, today: _now);
    final start = task.scheduledStart;
    _go(
      _state.copyWith(
        stage: _Stage.askPast,
        task: task,
        message: task.isEvent ? '¿Asististe?' : '¿La hiciste?',
        detail: '${_capitalize(day)}${start == null || task.allDay ? '' : ' a las ${TimeFormat.clock(start)}'} ya pasó: lo anoto en tu registro.',
        expression: LeafExpression.question,
      ),
      record: record,
    );
  }

  final _pastMinute = ValueNotifier<int>(12 * 60);

  /// Registra algo de un día que ya pasó.
  Future<void> _registerPast(Task task, {required bool done}) async {
    if (_saving) return;
    final placed = task;
    FeelingResult? feeling;
    if (done) {
      feeling = await showFeelingDialog(context, placed, now: _now, askHour: false);
      if (feeling == null || feeling.cancelled || !mounted) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final outcome = await _controller.registerPast(placed, done: done, feedback: feeling?.feedback, minutes: feeling?.actualMinutes, satisfaction: feeling?.actualSatisfaction);
    if (outcome.ok) widget.onSaved?.call(outcome);
    if (!mounted) return;
    if (!outcome.ok) {
      setState(() {
        _saving = false;
        _error = outcome.message;
      });
      return;
    }
    Haptics.success();
    _saved = true;
    _registered = done;
    _showDone(outcome);
  }

  /// `true` si se registró como hecha; `false`, como no hecha.
  bool? _registered;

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
      ).take(3).toList();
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
            ? '¿Qué día te gustaría mover **${task.title}**?'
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
    // Sin preguntar la jornada: se recomienda la mejor y las demás van debajo.
    _placements(task, [day], record: record);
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
          final items = [for (final t in busy) '**${t.title}** de ${TimeFormat.clock(t.scheduledStart!)} a ${TimeFormat.clock(t.scheduledEnd!)}'];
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
        // Todo el hueco sirve (antes y después de donde estaba); solo no se
        // vuelve a proponer la misma hora.
        if (!option.gap.start.isAtSameMomentAs(current))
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
    if (_alreadyPast(task)) return _askPast(task, record: record);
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
        (final b?, null) => 'Antes tienes **${b.title}** a las ${TimeFormat.clock(b.scheduledStart!)}; después estás libre.',
        (null, final a?) => 'Antes no tienes nada; después, **${a.title}** a las ${TimeFormat.clock(a.scheduledStart!)}.',
        (final b?, final a?) => 'Antes tienes **${b.title}** a las ${TimeFormat.clock(b.scheduledStart!)}; después, **${a.title}** a las ${TimeFormat.clock(a.scheduledStart!)}.',
      };
      final better = check.better;
      if (better != null) {
        message = 'Está libre, pero te recomiendo ${better.part.phrase.replaceFirst('en la ', 'por la ')}, ${better.position.replaceFirst('con la jornada libre', 'con la jornada libre')}';
        expression = LeafExpression.worried;
      } else {
        final best = check.best;
        message = task.isEvent || check.pillars == null
            ? 'Está libre'
            : best == null || best.score <= check.pillars!.total
            ? 'Es la mejor opción'
            : 'Está libre y me gusta';
        if (message == 'Es la mejor opción') detail = 'Está libre y estoy de acuerdo contigo. $detail';
        expression = LeafExpression.happy;
      }
    } else if (check.conflicts.isNotEmpty) {
      final names = check.conflicts.map((t) => '**${t.title}**').toList();
      message = 'A esa hora ya tienes: ${names.length == 1 ? names.first : '${names.sublist(0, names.length - 1).join(', ')} y ${names.last}'}';
      detail = '${_capitalize(check.conflicts.map(range).join('; '))}.';
      expression = LeafExpression.worried;
    } else if (check.routine != null) {
      message = 'A esa hora tienes tu rutina **${check.routine}**.';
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
    final alsoWaiting = _state.movingFor != null && _state.moving != null;
    if (result.ok && !alsoWaiting) widget.onSaved?.call(result);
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
      if (outcome.ok) widget.onSaved?.call(outcome);
      if (!mounted) return;
      Haptics.success();
      _saved = true;
      _showDone(outcome);
      return;
    }
    // Ya supo que había una mejor y eligió la suya: Moody no insiste.
    final mine = result.task;
    if (mine != null && !fromPlacement && check != null && (check.better != null || (check.best != null && check.pillars != null && check.best!.score > check.pillars!.total))) {
      unawaited(controller.keepOwnTime(mine));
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

  /// Como en Moody: la actividad y la hora, subrayadas.
  List<InlineSpan> _doneSpans(BuildContext context, PlanOutcome outcome) {
    InlineSpan ref(String text, {bool? event}) => WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: ActivityRef(text: text, event: event, style: headlineStyleOf(context)),
    );
    final task = outcome.task;
    if (task == null) return const [TextSpan(text: 'Listo')];
    final title = ref(task.title, event: task.isNote ? null : task.isEvent);
    if (task.isNote || task.scheduledDate == null) return [title, const TextSpan(text: ' quedó en Notas')];
    final day = TaskLabels.day(task.scheduledDate!, today: _now).toLowerCase();
    final start = task.scheduledStart;
    if (_registered case final done?) return [title, TextSpan(text: done ? ' quedó registrada: ${day == 'hoy' || day == 'ayer' ? day : 'el $day'}' : ' quedó como no realizada')];
    if (start == null || task.allDay) return [title, TextSpan(text: ' quedó para $day, sin hora')];
    return [title, TextSpan(text: ' quedó para $day a las '), ref(TimeFormat.clock(start))];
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
                Text.rich(
                  TextSpan(children: _doneSpans(context, outcome)),
                  textAlign: TextAlign.center,
                  style: headlineStyleOf(context).copyWith(color: Colors.white),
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
    if (done != null) return DoneFade(child: _doneScreen(context, done));
    final moody = context.moody;
    final thinking = _state.stage == _Stage.thinking;
    return SessionScaffold(
      eyebrow: _state.stage == _Stage.pickMove
          ? 'Para hacer espacio'
          : _state.stage == _Stage.confirmMove
          ? 'Dos cambios'
          : _state.moving != null
          ? 'Mover ${_state.task.title}'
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
      howTo: _state.stage == _Stage.placements ? () => showHowDecide(context, reschedule: widget.reschedule) : null,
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
  void _choosePlacement(Task task, Placement chosen) {
    _ownTime = false;
    _go(
    _state.copyWith(
      stage: _Stage.pickTime,
      task: task.copyWith(scheduledDate: chosen.day),
      gap: chosen.gap,
      message: '¿A qué hora?',
      detail: 'Tienes libre de **${TimeFormat.clock(chosen.gap.start)}** a **${TimeFormat.clock(chosen.gap.end)}**. Te sugiero las **${TimeFormat.clock(chosen.gap.start)}**.',
      part: chosen.part,
      expression: LeafExpression.question,
    ),
  );
  }

  /// La persona puso su propia hora (no un hueco recomendado).
  bool _ownTime = false;

  /// Cualquier hora de ese día, también más temprano.
  void _chooseOwnTime(Task task, DateTime day) {
    _ownTime = true;
    final sleep = _controller.profile.sleepWindow;
    final wake = day.add(Duration(minutes: sleep?.wakeMinute ?? 7 * 60));
    final from = day == _today && _now.isAfter(wake) ? _now : wake;
    _go(
      _state.copyWith(
        stage: _Stage.pickTime,
        task: task.copyWith(scheduledDate: day),
        gap: AvailableSlot(start: from, end: from.add(const Duration(hours: 1))),
        clearPart: true,
        message: '¿A qué hora?',
        detail: day == _today ? 'Cualquier hora de hoy. Si ya pasó, la registro como hecha.' : null,
        expression: LeafExpression.question,
      ),
    );
  }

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
    final better = best != null && best.score > pillars.total;
    if (better) {
      showWhy(context, options: [mine, best], selected: 0, best: 1, today: _today);
      return;
    }
    // Ninguna es mejor: se muestran las demás del día para ver por qué.
    final others = _advisor
        .placementsFor(
          task: _state.task,
          days: [day],
          agenda: _controller.tasks,
          profile: _controller.profile,
          now: _now,
          energyState: _controller.energyState,
          limit: 3,
          todayStart: _controller.morningEnergy,
          todaySpent: _controller.spentToday,
        )
        .where((o) => o.part != mine.part && o.score <= mine.score)
        .take(2);
    showWhy(context, options: [mine, ...others], selected: 0, best: 0, today: _today, check: true);
  }

  /// Los botones de abajo, cerca del pulgar (`.cta` de la propuesta de diseño).
  List<Widget> _actions(BuildContext context, MoodyColors moody) {
    final task = _state.task;
    switch (_state.stage) {
      case _Stage.placements:
        return [
          if (_state.noRoom case final day?)
            MoodyButton.secondary(
              key: const ValueKey('placements-date-only'),
              label: 'Dejarla ese día sin hora',
              onPressed: _saving ? null : () => _save(task.withoutSchedule().copyWith(scheduledDate: day), dateOnly: true),
            ),
        ];
      case _Stage.pickPastTime:
        return [
          MoodyButton(
            key: const ValueKey('past-time-apply'),
            label: 'Continuar',
            onPressed: _saving ? null : () => _registerPast(task.copyWith(scheduledHour: _pastMinute.value ~/ 60, scheduledMinute: _pastMinute.value % 60), done: true),
          ),
          MoodyButton.link(key: const ValueKey('past-time-unknown'), label: 'No recuerdo la hora', onPressed: _saving ? null : () => _registerPast(task, done: true)),
        ];
      case _Stage.pickTime:
        return [
          ValueListenableBuilder<TimeOfDay?>(
            valueListenable: _picked,
            builder: (context, time, _) => MoodyButton(
              key: const ValueKey('time-apply'),
              label: time == null ? 'Guardar' : 'Guardar a las ${TimeFormat.parts(time.hour, time.minute)}',
              onPressed: time == null || _saving ? null : () => _check(task.copyWith(scheduledHour: time.hour, scheduledMinute: time.minute), fromPlacement: !_ownTime),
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
                loading: _saving,
                onPressed: () => _save(task, check: check, fromPlacement: _state.fromPlacement),
              ),
            ];
          }
          return [
            MoodyButton(
              key: const ValueKey('better-other'),
              label: 'Ver esa opción',
              onPressed: () => _go(
                _state.copyWith(
                  stage: _Stage.pickTime,
                  task: task.withoutSchedule().copyWith(scheduledDate: better.day, durationMinutes: task.durationMinutes),
                  gap: better.gap,
                  part: better.part,
                  message: '¿A qué hora?',
                  detail: 'Tienes libre de **${TimeFormat.clock(better.gap.start)}** a **${TimeFormat.clock(better.gap.end)}**. Te sugiero las **${TimeFormat.clock(better.gap.start)}**.',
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
        final canMove = check.conflicts.any((t) => !t.isFixed || (!t.isEvent && t.routineId == null));
        final recommended = switch (advice?.choice) {
          ConflictChoice.otherMoment => 'conflict-other',
          ConflictChoice.moveOther => canMove ? 'conflict-move' : 'conflict-other',
          ConflictChoice.both || ConflictChoice.keepAnyway => 'conflict-keep',
          null => 'conflict-other',
        };
        final moveLabel = check.conflicts.length == 1 ? 'Mover ${check.conflicts.first.title}' : 'Mover lo otro';
        final options = <(String, String, VoidCallback)>[
          ('conflict-other', 'Buscar otro momento', () => _askDay(task.withoutSchedule().copyWith(durationMinutes: task.durationMinutes))),
          if (canMove) ('conflict-move', moveLabel, () => _go(_state.copyWith(stage: _Stage.pickMove, message: '¿Cuál quieres mover?', expression: LeafExpression.question))),
          ('conflict-keep', advice?.choice == ConflictChoice.both ? 'Hacer las dos a la vez' : 'Guardar de todas formas', () => _save(task, check: check)),
        ]..sort((a, b) => (a.$1 == recommended ? 0 : 1).compareTo(b.$1 == recommended ? 0 : 1));
        final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
        return [
          for (final (key, label, onTap) in options) ...[
            if (key == recommended)
              MoodyButton.recommended(key: ValueKey(key), label: label, onPressed: _saving ? null : onTap)
            else
              MoodyButton.secondary(key: ValueKey(key), label: label, onPressed: _saving ? null : onTap),
            if (key == recommended)
              Text.rich(
                boldSpan(
                  advice == null ? 'Te recomiendo esta: descansar es lo que te da energía.' : 'Te recomiendo esta · Regla ${advice.rule} de 5: ${advice.reason}',
                  AppText.caption.copyWith(color: green, fontWeight: FontWeight.w800, fontSize: context.px(10)),
                  color: moody.textPrimary,
                ),
                key: const ValueKey('conflict-rule'),
                textAlign: TextAlign.center,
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
          MoodyButton(key: const ValueKey('confirm-both'), label: 'Confirmar los dos', loading: _saving, onPressed: _pendingBoth),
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
          padding: EdgeInsets.only(bottom: context.px(DesignSizes.optionGap)),
          child: ConversationChoice(key: ValueKey(key), label: label, icon: icon, onTap: _saving ? null : onTap, recommended: key == recommended),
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
        void chooseBest(Placement best) {
          _ownTime = false;
          _go(
            _state.copyWith(
              stage: _Stage.pickTime,
              task: task.copyWith(scheduledDate: best.day),
              gap: best.gap,
              part: best.part,
              message: '¿A qué hora?',
              detail: 'Tienes libre de **${TimeFormat.clock(best.gap.start)}** a **${TimeFormat.clock(best.gap.end)}**. Te sugiero las **${TimeFormat.clock(best.gap.start)}**, que es cuando empieza el espacio libre.',
              expression: LeafExpression.question,
            ),
          );
        }

        // La recomendada, con su porqué; debajo, las demás salidas.
        final recommendedCard = moveBest == null || _state.moving != null
            ? null
            : Padding(
                padding: EdgeInsets.only(bottom: context.px(DesignSizes.optionGap)),
                child: MoodyOption(
                  key: const ValueKey('move-best'),
                  label: '${PlacementCard.dayLabel(moveBest.day, _today)} ${_partWords(moveBest.part)}',
                  detail: 'libre de ${TimeFormat.clock(moveBest.gap.start)} a ${TimeFormat.clock(moveBest.gap.end)}',
                  icon: Icons.eco_rounded,
                  recommended: true,
                  onTap: _saving ? null : () => chooseBest(moveBest),
                  footer: GestureDetector(
                    key: const ValueKey('move-why'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => showWhy(context, options: _state.placements, selected: 0, best: 0, today: _today),
                    child: Padding(
                      padding: EdgeInsets.only(top: context.px(5), bottom: context.px(2)),
                      child: Text('Ver por qué', style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10), decoration: TextDecoration.underline)),
                    ),
                  ),
                ),
              );
        final rest = _choices(recommended: moveBest == null ? null : 'move-best', [
          if (moveBest != null && recommendedCard == null)
            (
              'move-best',
              _state.moving == null
                  ? '${PlacementCard.dayLabel(moveBest.day, _today)} ${_partWords(moveBest.part)} · te sugiero las ${TimeFormat.clock(moveBest.gap.start)}'
                  : '${PlacementCard.dayLabel(moveBest.day, _today)} ${TimeFormat.clock(moveBest.gap.start)} · ${moveBest.position}',
              Icons.eco_rounded,
              () => _go(
                _state.copyWith(
                  stage: _Stage.pickTime,
                  task: task.copyWith(scheduledDate: moveBest.day),
                  gap: moveBest.gap,
                  part: moveBest.part,
                  message: '¿A qué hora?',
                  detail: 'Tienes libre de **${TimeFormat.clock(moveBest.gap.start)}** a **${TimeFormat.clock(moveBest.gap.end)}**. Te sugiero las **${TimeFormat.clock(moveBest.gap.start)}**.',
                  expression: LeafExpression.question,
                ),
              ),
            ),
          ('day-today', widget.reschedule && DateUtils.isSameDay(widget.task.scheduledDate, _today) ? 'Hoy · a cualquier hora' : 'Hoy · ${_weekday(_today)}', Icons.today_rounded, () => _route(task.copyWith(scheduledDate: _today))),
          ('day-tomorrow', 'Mañana · ${_weekday(tomorrow)}', Icons.wb_twilight_rounded, () => _route(task.copyWith(scheduledDate: tomorrow))),
          if (!task.isEvent) ('day-week', 'Esta semana · hasta el domingo', Icons.date_range_rounded, () => _placements(task, _daysBetween(_today, sunday.isAfter(_today) ? sunday : tomorrow))),
          (
            'day-pick',
            task.isEvent ? 'Elegir día' : 'Elegir día · o antes o después de',
            Icons.calendar_month_rounded,
            () async {
              final picked = await showDateDialog(context, initial: _today, first: DateTime(_today.year - 1, _today.month));
              if (picked?.date != null && mounted) _route(task.copyWith(scheduledDate: picked!.date));
            },
          ),
          if (_state.moving == null)
            (
              'day-past',
              widget.reschedule ? (task.isEvent ? 'Ya pasó · registrarlo' : 'Ya la hice · otro día') : 'Ya pasó · registrarlo',
              Icons.history_rounded,
              () async {
                final picked = await showDateDialog(context, initial: _today.subtract(const Duration(days: 1)), first: DateTime(_today.year - 1, _today.month));
                if (picked?.date != null && mounted) _route(task.copyWith(scheduledDate: picked!.date));
              },
            ),
          if (!task.isEvent && _state.moving == null) ('day-none', widget.reschedule ? 'Sin fecha · pasa a Notas' : 'Sin fecha · se guarda como nota', Icons.inbox_rounded, () => _save(task.withoutSchedule(), dateOnly: true)),
        ]);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [?recommendedCard, rest]);
      case _Stage.askPast:
        final untimed = task.scheduledStart == null && !task.allDay;
        return _choices([
          (
            'past-done',
            task.isEvent ? 'Sí, asistí' : 'Sí, la hice',
            Icons.check_circle_rounded,
            () => untimed ? _go(_state.copyWith(stage: _Stage.pickPastTime, message: '¿A qué hora, más o menos?', expression: LeafExpression.question)) : _registerPast(task, done: true),
          ),
          ('past-missed', task.isEvent ? 'No asistí · no realizado' : 'No la hice · no realizada', Icons.cancel_outlined, () => _registerPast(task, done: false)),
          ('past-other', 'Elegir otro día', Icons.calendar_month_rounded, () => _askDay(task.withoutSchedule().copyWith(durationMinutes: task.durationMinutes))),
        ]);
      case _Stage.pickPastTime:
        return Center(child: TimeWheels(keyPrefix: 'past', minute: _pastMinute.value, onChanged: (minute) => _pastMinute.value = minute));
      case _Stage.askEventTimes:
        return EventTimesStep(key: const ValueKey('event-times'), task: task, onChanged: (hour, minute, duration) => _eventTimes.value = (hour, minute, duration));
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
      case _Stage.placements:
        final options = _state.placements;
        final selected = _state.selected;
        final other = ConversationChoice(
          key: const ValueKey('placements-other-day'),
          label: options.isEmpty ? 'Elegir otro día' : 'Otro día',
          icon: Icons.calendar_month_rounded,
          onTap: () => _askDay(task.withoutSchedule()),
        );
        final own = _state.days.length == 1 && !task.isEvent && _state.moving == null
            ? Padding(
                padding: EdgeInsets.only(bottom: context.px(DesignSizes.optionGap)),
                child: ConversationChoice(key: const ValueKey('placements-own-time'), label: 'Poner otra hora', icon: Icons.schedule_rounded, onTap: () => _chooseOwnTime(task, _state.days.first)),
              )
            : null;
        if (options.isEmpty) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [?own, other]);
        final best = options.reduce((a, b) => a.score >= b.score ? a : b);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, option) in options.indexed)
              Padding(
                padding: EdgeInsets.only(bottom: context.px(DesignSizes.optionGap)),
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
            ?own,
            other,
          ],
        );
      case _Stage.pickTime:
        final gap = _state.gap!;
        final sleep = _controller.profile.sleepWindow;
        return TimeStep(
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
        final lane = DayLane(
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
          event: task.isEvent,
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
                          ? (best == null || best.score <= pillars.total ? 'Ninguna hora de ese día es mejor (${pillars.label} de 10)' : 'Hay una mejor (${best.pillars.label}), pero esta no está nada mal (${pillars.label})')
                          : 'Tu hora: ${pillars.label} · la mía: ${check.better!.pillars.label}',
                      key: const ValueKey('check-score'),
                      style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 12.5),
                    ),
                    if (check.explanation != null)
                      InkWell(
                        key: const ValueKey('check-why'),
                        onTap: why,
                        child: Text(
                          'Ver por qué',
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
            ChangeRow(key: const ValueKey('confirm-moved'), from: (original.title, when(original)), to: (moved.title, when(moved))),
            const SizedBox(height: 8),
            ChangeRow(key: const ValueKey('confirm-new'), to: (waiting.title, when(waiting))),
          ],
        );
      case _Stage.pickMove:
        final check = _state.check!;
        // M1: se recomienda la flexible de menor importancia.
        final movable = check.conflicts.where((t) => !t.isFixed || (!t.isEvent && t.routineId == null)).toList()..sort((a, b) => (a.importance ?? 2).compareTo(b.importance ?? 2));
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

/// Abre la conversación; devuelve el resultado ya guardado (o `null`).
Future<PlanOutcome?> showPlanConversation(BuildContext context, Task task, {bool reschedule = false, Future<bool> Function()? beforeSave}) async {
  PlanOutcome? saved;
  final closed = await openMoodySession<PlanOutcome>(context, (_) => PlanConversation(task: task, reschedule: reschedule, beforeSave: beforeSave, onSaved: (outcome) => saved = outcome));
  return closed ?? saved;
}
