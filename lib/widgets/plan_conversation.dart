// Qué hace: Planificar como una conversación: revisa la agenda, pregunta lo justo
//   (día, jornada, si se puede mover, qué hacer si se cruza algo) y muestra en un
//   mini calendario dónde ubicarlo; la hora la elige la persona.
// Usado por: screens/flows.dart
// Depende de: algorithm/available_slot_generator.dart,
//   algorithm/placement_advisor.dart, algorithm/plan_advisor.dart,
//   models/task.dart, services/haptics.dart, services/time_format.dart,
//   state/app_controller.dart, theme/app_theme.dart, widgets/light_stage.dart,
//   widgets/moody_leaf.dart, widgets/moody_orb.dart, widgets/session_scaffold.dart,
//   widgets/task_fields.dart, widgets/ui_kit.dart, widgets/why_sheet.dart, paquete
//   provider
// Notas: Se puede volver atrás en cada paso; nada se guarda hasta el final.
//   Reprogramar usa la misma conversación.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/available_slot_generator.dart';
import '../algorithm/placement_advisor.dart';
import '../algorithm/plan_advisor.dart';
import '../models/task.dart';
import '../services/haptics.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_leaf.dart';
import 'light_stage.dart';
import 'moody_orb.dart';
import 'session_scaffold.dart';
import 'why_sheet.dart';
import 'task_fields.dart';
import 'ui_kit.dart';

/// Pasos de la conversación.
enum _Stage { thinking, askDay, askEventTimes, askFlex, askPart, placements, pickTime, check, pickMove }

/// Una foto de la conversación: permite volver atrás paso a paso.
class _ConvState {
  const _ConvState({
    required this.stage,
    required this.task,
    this.message = '',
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
  });

  final _Stage stage;

  /// La actividad que se está ubicando (la que se mueve, si se mueve otra).
  final Task task;
  final String message;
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

  _ConvState copyWith({
    _Stage? stage,
    Task? task,
    String? message,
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
  }) => _ConvState(
    stage: stage ?? this.stage,
    task: task ?? this.task,
    message: message ?? this.message,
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
        return _placements(task, _daysBetween(_today, last), record: record, intro: 'Antes de ${TaskLabels.day(last, today: _now).toLowerCase()},');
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

  void _askDay(Task task, {bool record = true}) => _go(
    _state.copyWith(
      stage: _Stage.askDay,
      task: task,
      message: _state.moving != null ? '¿Qué día te gustaría mover «${task.title}»?' : (task.isEvent ? '¿Qué día es?' : '¿Para cuándo?'),
      expression: LeafExpression.question,
    ),
    record: record,
  );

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
    if (parts.isEmpty) {
      _go(
        _state.copyWith(
          stage: _Stage.askDay,
          task: task.withoutSchedule(),
          message: '${day == _today ? 'Hoy' : TaskLabels.day(day, today: _now)} ya no te quedan horas despierto. ¿Otro día?',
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
        message: '¿En qué jornada ${day == _today ? 'de hoy' : day == _today.add(const Duration(days: 1)) ? 'de mañana' : 'del ${TaskLabels.day(day, today: _now).toLowerCase()}'}?',
        expression: LeafExpression.question,
      ),
      record: record,
    );
  }

  void _placements(Task task, List<DateTime> days, {DayPart? part, bool record = true, String? intro}) {
    final controller = _controller;
    final options = _withoutCurrent(_advisor.placementsFor(task: task, days: days, part: part, agenda: controller.tasks, profile: controller.profile, now: _now, energyState: controller.energyState, todayStart: controller.morningEnergy, todaySpent: controller.spentToday));
    if (options.isNotEmpty) _sawPlacements = true;
    String message;
    LeafExpression expression = LeafExpression.happy;
    var shown = options;
    if (part != null && days.length == 1) {
      // Dijo una jornada: se respeta, pero si otra es claramente mejor, se dice.
      final all = _advisor.placementsFor(task: task, days: days, agenda: controller.tasks, profile: controller.profile, now: _now, energyState: controller.energyState, limit: 3, todayStart: controller.morningEnergy, todaySpent: controller.spentToday, requested: part);
      final best = all.isEmpty ? null : all.first;
      if (options.isEmpty) {
        expression = LeafExpression.worried;
        message = best == null
            ? '${part.label} no te queda espacio, ni en otra jornada de ese día.'
            : '${part.label} no te queda espacio; ${best.part.phrase} sí (${TimeFormat.clock(best.gap.start)}–${TimeFormat.clock(best.gap.end)}).';
        shown = best == null ? const [] : [best];
      } else {
        final mine = options.first;
        message = '${part.label[0]}${part.label.substring(1)}: tienes libre de ${TimeFormat.clock(mine.gap.start)} a ${TimeFormat.clock(mine.gap.end)}, ${mine.position}.';
        if (best != null && best.part != part && best.score - mine.score >= PlacementAdvisor.recommendGap) {
          message += ' Aunque te recomendaría ${best.part.phrase}: ${_lower(best.explanation.summary)}';
          shown = [...options.take(2), best];
          expression = LeafExpression.worried;
        }
      }
    } else if (options.isEmpty) {
      message = 'No encuentro espacio en esos días. ¿Probamos otro?';
      expression = LeafExpression.sad;
    } else {
      final best = options.first;
      final day = PlacementCard.dayLabel(best.day, _today);
      message = '${intro == null ? 'Te' : '$intro te'} recomiendo ${day == 'Hoy' || day == 'Mañana' ? day.toLowerCase() : 'el ${day.toLowerCase()}'} ${best.part.phrase.replaceFirst('en la ', 'por la ')}';
    }
    _go(
      _state.copyWith(stage: _Stage.placements, task: task, days: days, part: part, clearPart: part == null, placements: shown, clearSelected: true, message: message, expression: expression),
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
    final check = _advisor.checkTime(task: task, start: task.scheduledStart!, agenda: controller.tasks, profile: controller.profile, now: _now, energyState: controller.energyState, todayStart: controller.morningEnergy, todaySpent: controller.spentToday);
    // Desde una ubicación propuesta y libre, se guarda sin volver a preguntar.
    if (fromPlacement && check.free) {
      _save(task, check: check, fromPlacement: true);
      return;
    }
    final day = DateTime(task.scheduledDate!.year, task.scheduledDate!.month, task.scheduledDate!.day);
    String message;
    LeafExpression expression;
    if (check.free) {
      final around = [
        if (check.before != null) 'antes tienes «${check.before!.title}» a las ${TimeFormat.clock(check.before!.scheduledStart!)}',
        if (check.after != null) 'después tienes «${check.after!.title}» a las ${TimeFormat.clock(check.after!.scheduledStart!)}',
      ];
      message = 'Está libre. ${around.isEmpty ? 'Ese día no tienes nada cerca.' : '${_capitalize(around.join(' y '))}.'}';
      expression = LeafExpression.happy;
      if (check.better != null) {
        message += ' Es importante: te recomendaría ${check.better!.part.phrase}, ${check.better!.position}.';
        expression = LeafExpression.worried;
      }
    } else if (check.conflicts.isNotEmpty) {
      message = 'A esa hora ya tienes: ${check.conflicts.map((t) => '«${t.title}» (${TimeFormat.clock(t.scheduledStart!)})').join(', ')}.';
      expression = LeafExpression.worried;
    } else if (check.routine != null) {
      message = 'A esa hora tienes tu rutina «${check.routine}».';
      expression = LeafExpression.worried;
    } else {
      message = 'Es tu horario de sueño.';
      expression = LeafExpression.worried;
    }
    _go(_state.copyWith(stage: _Stage.check, task: task, days: [day], check: check, message: message, expression: expression, fromPlacement: fromPlacement), record: record);
  }

  // ---------------------------------------------------------------------------
  // Guardar
  // ---------------------------------------------------------------------------

  Future<void> _save(Task task, {TimeCheck? check, bool dateOnly = false, bool fromPlacement = false}) async {
    if (_saving) return;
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
        slot: AvailableSlot(start: start, end: start.add(Duration(minutes: minutes))),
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
          slot: AvailableSlot(start: waiting.scheduledStart!, end: waiting.scheduledEnd ?? waiting.scheduledStart!.add(const Duration(minutes: PlacementAdvisor.nominalMinutes))),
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

  void _showDone(PlanOutcome outcome) => setState(() => _done = outcome);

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
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MoodyOrb(mood: OrbMood.done, size: 120, onBand: !context.moody.isDark),
                const SizedBox(height: 18),
                Text(
                  _doneText(outcome),
                  textAlign: TextAlign.center,
                  style: AppText.headline.copyWith(color: Colors.white, fontSize: 23, height: 1.25, fontWeight: FontWeight.w800),
                ),
                if (outcome.task?.isNote == true || outcome.task?.scheduledDate == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Te la recordaré cuando tengas tiempo libre.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .85))),
                  ),
                const SizedBox(height: 22),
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
                          FractionallySizedBox(widthFactor: v, child: Container(color: Colors.white)),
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
    if (done != null) return _doneScreen(context, done);
    final moody = context.moody;
    final thinking = _state.stage == _Stage.thinking;
    return SessionScaffold(
      eyebrow: _state.moving != null ? 'Mover «${_state.task.title}»' : _state.task.title,
      message: thinking ? 'Revisando tu agenda…' : _state.message,
      messageKey: ValueKey('conv-message-${_state.message}'),
      orb: _orb,
      tone: _tone,
      onBack: _history.isEmpty || _saving ? null : _back,
      howTo: _state.stage == _Stage.placements || _state.stage == _Stage.askPart ? () => showHowDecide(context, reschedule: widget.reschedule) : null,
      work: _state.task,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (thinking)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Center(child: MoodyOrb(mood: OrbMood.think, size: 116, onBand: false)),
            )
          else
            AnimatedSwitcher(
              duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
              child: KeyedSubtree(key: ValueKey('${_state.stage}-${_history.length}'), child: _body(context, moody)),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
            ),
        ],
      ),
    );
  }

  Widget _choices(List<(String, String, IconData?, VoidCallback)> options, {String? recommended}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (key, label, icon, onTap) in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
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
        return _choices([
          ('day-today', 'Hoy', Icons.today_rounded, () => _route(task.copyWith(scheduledDate: _today))),
          ('day-tomorrow', 'Mañana', Icons.wb_twilight_rounded, () => _route(task.copyWith(scheduledDate: tomorrow))),
          if (!task.isEvent)
            ('day-week', 'Esta semana', Icons.date_range_rounded, () => _placements(task, _daysBetween(_today, sunday.isAfter(_today) ? sunday : tomorrow))),
          ('day-pick', 'Elegir día', Icons.calendar_month_rounded, () async {
            final picked = await showDateDialog(context, initial: _today, first: _today);
            if (picked?.date != null && mounted) _route(task.copyWith(scheduledDate: picked!.date));
          }),
          if (!task.isEvent && _state.moving == null) ('day-none', 'Sin fecha', Icons.inbox_rounded, () => _save(task.withoutSchedule(), dateOnly: true)),
        ]);
      case _Stage.askEventTimes:
        final start = task.scheduledHour == null ? null : TimeOfDay(hour: task.scheduledHour!, minute: task.scheduledMinute ?? 0);
        final endMinutes = start == null || !task.hasKnownDuration ? null : (start.hour * 60 + start.minute + task.durationMinutes!) % (24 * 60);
        return Column(
          children: [
            _choices([
              ('event-start', start == null ? 'Inicio' : 'Inicio ${TimeFormat.parts(start.hour, start.minute)}', Icons.schedule_rounded, () async {
                final picked = await showTimeDialog(context, title: 'Inicio', hour: start?.hour, minute: start?.minute);
                final time = picked?.time;
                if (time != null && mounted) {
                  setState(() => _state = _state.copyWith(task: task.copyWith(scheduledHour: time.hour, scheduledMinute: time.minute)));
                }
              }),
              ('event-end', endMinutes == null ? 'Fin' : 'Fin ${TimeFormat.clockMinutes(endMinutes)}', Icons.schedule_send_rounded, () async {
                final from = (task.scheduledHour ?? 9) * 60 + (task.scheduledMinute ?? 0);
                final picked = await showTimeDialog(context, title: 'Fin', hour: endMinutes == null ? null : endMinutes ~/ 60, minute: endMinutes == null ? null : endMinutes % 60);
                final time = picked?.time;
                if (time != null && mounted) {
                  final to = time.hour * 60 + time.minute;
                  final minutes = to > from ? to - from : to + 24 * 60 - from;
                  setState(() => _state = _state.copyWith(task: task.copyWith(durationMinutes: minutes)));
                }
              }),
            ]),
            const SizedBox(height: 10),
            PrimaryButton(
              key: const ValueKey('event-times-ok'),
              label: 'Revisar',
              icon: Icons.search_rounded,
              onPressed: task.scheduledHour == null || !task.hasKnownDuration ? null : () => _check(task),
            ),
          ],
        );
      case _Stage.askFlex:
        final date = _state.days.first;
        return _choices([
          ('flex-only', 'Solo ese día', Icons.lock_rounded, () {
            _state = _state.copyWith(fixedDay: true);
            _askPart(task, date);
          }),
          ('flex-before', 'Antes o ese día', Icons.west_rounded, () => _placements(task, _daysBetween(_today, date))),
          ('flex-after', 'Ese día o después', Icons.east_rounded, () => _placements(task, _daysBetween(date, date.add(const Duration(days: 2))))),
        ]);
      case _Stage.askPart:
        final day = _state.days.first;
        final parts = _advisor.dayParts(day, _controller.profile, _now);
        return _choices([
          for (final window in parts)
            ('part-${window.part.name}', '${window.part.label} · ${window.rangeLabel(_now)}', switch (window.part) {
              DayPart.morning => Icons.wb_sunny_rounded,
              DayPart.afternoon => Icons.light_mode_outlined,
              DayPart.night => Icons.nightlight_round,
            }, () => _placements(task, [day], part: window.part)),
          ('part-any', 'Que Moody elija', Icons.auto_awesome_rounded, () => _placements(task, [day])),
        ]);
      case _Stage.placements:
        final options = _state.placements;
        final selected = _state.selected;
        if (options.isEmpty) {
          return _choices([('placements-other-day', 'Otro día', Icons.calendar_month_rounded, () => _askDay(task.withoutSchedule()))]);
        }
        final best = options.reduce((a, b) => a.score >= b.score ? a : b);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, option) in options.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PlacementCard(
                  key: ValueKey('placement-card-$i'),
                  placement: option,
                  today: _today,
                  best: identical(option, best),
                  bestScore: best.score,
                  selected: selected == i,
                  onTap: () => setState(() => _state = _state.copyWith(selected: i)),
                  onWhy: () => showWhy(context, options: options, selected: i, best: options.indexOf(best), today: _today),
                  onChoose: () {
                    final chosen = options[i];
                    _go(_state.copyWith(
                      stage: _Stage.pickTime,
                      task: task.copyWith(scheduledDate: chosen.day),
                      gap: chosen.gap,
                      message: '¿A qué hora? Tienes libre de ${TimeFormat.clock(chosen.gap.start)} a ${TimeFormat.clock(chosen.gap.end)}. Te sugiero las ${TimeFormat.clock(chosen.gap.start)}.',
                      expression: LeafExpression.question,
                    ));
                  },
                ),
              ),
            const SizedBox(height: 4),
            WeekPreview(
              key: const ValueKey('week-preview'),
              days: {for (final o in options) o.day, ..._state.days.take(7)}.toList()..sort(),
              agenda: _controller.tasks.where((t) => t.id != task.id).toList(),
              placements: options,
              best: options.indexOf(best),
              selected: selected,
              today: _today,
              onSelect: (index) => setState(() => _state = _state.copyWith(selected: index)),
            ),
            if (selected != null) ...[
              const SizedBox(height: 10),
              Center(
                child: PrimaryButton.green(
                  key: const ValueKey('placement-choose'),
                  icon: Icons.check_rounded,
                  label: 'Elegir y poner la hora',
                  onPressed: () {
                    final chosen = options[selected];
                    _go(_state.copyWith(
                      stage: _Stage.pickTime,
                      task: task.copyWith(scheduledDate: chosen.day),
                      gap: chosen.gap,
                      message: '¿A qué hora? Tienes libre de ${TimeFormat.clock(chosen.gap.start)} a ${TimeFormat.clock(chosen.gap.end)}. Te sugiero las ${TimeFormat.clock(chosen.gap.start)}.',
                      expression: LeafExpression.question,
                    ));
                  },
                ),
              ),
            ],
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                key: const ValueKey('placements-other-day'),
                onPressed: () => _askDay(task.withoutSchedule()),
                child: const Text('Prefiero otro día'),
              ),
            ),
          ],
        );
      case _Stage.pickTime:
        final gap = _state.gap!;
        return Column(
          children: [
            TimeWheel(
              key: const ValueKey('conv-time'),
              hour: gap.start.hour,
              minute: gap.start.minute ~/ 5 * 5,
              allowNone: !task.isEvent,
              onChanged: (time) {
                if (time == null) {
                  _save(task.withoutSchedule().copyWith(scheduledDate: task.scheduledDate), dateOnly: true);
                  return;
                }
                _check(task.copyWith(scheduledHour: time.hour, scheduledMinute: time.minute), fromPlacement: true);
              },
            ),
            if (!task.isEvent)
              Text('«Sin hora» la deja ese día, sin hora fija.', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5)),
          ],
        );
      case _Stage.check:
        final check = _state.check!;
        final day = _state.days.first;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WeekPreview(
              key: const ValueKey('day-preview'),
              days: [day],
              agenda: _controller.tasks.where((t) => t.id != task.id).toList(),
              placements: const [],
              highlight: (check.start, check.end, task.title),
              today: _today,
            ),
            if (check.pillars != null && check.free && !task.isEvent)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  check.better == null
                      ? '${check.pillars!.label} de 10 · ${check.best == null || check.best!.score <= check.pillars!.total ? 'el mejor lugar de ese día' : 'cerca del mejor (${check.best!.pillars.label})'}'
                      : 'Tu hora: ${check.pillars!.label} · la mía: ${check.better!.pillars.label}',
                  key: const ValueKey('check-score'),
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
              ),
            const SizedBox(height: 12),
            if (check.free)
              _choices([
                ('plan-save', check.better == null ? 'Guardar' : 'Así está bien', Icons.check_rounded, () => _save(task, check: check, fromPlacement: _state.fromPlacement)),
                if (check.better != null) ('better-other', 'Ver otra jornada', Icons.swap_horiz_rounded, () => _askPart(task.withoutSchedule().copyWith(scheduledDate: day), day)),
              ])
            else ...[
              () {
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
                  ConflictChoice.moveOther => canMove ? 'conflict-move' : null,
                  ConflictChoice.both || ConflictChoice.keepAnyway => 'conflict-keep',
                  null => null,
                };
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _choices([
                      if (recommended == 'conflict-other')
                        ('conflict-other', 'Buscar otro momento', Icons.update_rounded, () => _askDay(task.withoutSchedule().copyWith(durationMinutes: task.durationMinutes))),
                      if (canMove)
                        ('conflict-move', 'Mover lo otro', Icons.open_with_rounded, () => _go(_state.copyWith(stage: _Stage.pickMove, message: '¿Cuál quieres mover?', expression: LeafExpression.question))),
                      ('conflict-keep', advice?.choice == ConflictChoice.both ? 'Hacer las dos a la vez' : 'Guardar de todas formas', Icons.check_rounded, () => _save(task, check: check)),
                      if (recommended != 'conflict-other')
                        ('conflict-other', 'Buscar otro momento', Icons.update_rounded, () => _askDay(task.withoutSchedule().copyWith(durationMinutes: task.durationMinutes))),
                    ], recommended: recommended),
                    if (advice != null)
                      Text(
                        'Regla ${advice.rule} de 5: ${advice.reason}',
                        key: const ValueKey('conflict-rule'),
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5),
                      ),
                  ],
                );
              }(),
            ],
          ],
        );
      case _Stage.pickMove:
        final check = _state.check!;
        return _choices([
          for (final other in check.conflicts)
            ('move-${other.id}', '${other.title} · ${TimeFormat.clock(other.scheduledStart!)}', other.isEvent ? Icons.event_rounded : Icons.check_circle_outline_rounded, () {
              _state = _state.copyWith(moving: other, movingFor: task);
              _askDay(other.withoutSchedule().copyWith(durationMinutes: other.durationMinutes));
            }),
        ]);
    }
  }
}

String _lower(String text) => text.isEmpty ? text : '${text[0].toLowerCase()}${text.substring(1)}';
String _capitalize(String text) => text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.label, this.icon, this.onTap, this.recommended = false});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool recommended;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final base = moody.isDark ? const Color(0xFF10141C) : const Color(0xFFECEFF4);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: recommended ? [BoxShadow(color: AppColors.leaf.withValues(alpha: .35), blurRadius: 22, spreadRadius: -6, offset: const Offset(0, 8))] : null,
      ),
      child: Material(
        color: recommended ? Color.alphaBlend(AppColors.leaf.withValues(alpha: .12), base) : base,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: recommended ? AppColors.leafDeep.withValues(alpha: .7) : moody.stroke, width: recommended ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap == null
              ? null
              : () {
                  Haptics.selection();
                  onTap!();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[Icon(icon, size: 19, color: recommended ? AppColors.leafDeep : moody.textSecondary), const SizedBox(width: 10)],
                    Expanded(child: Text(label, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 15))),
                  ],
                ),
                if (recommended)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('🍃 Te recomiendo esta', style: AppText.caption.copyWith(color: AppColors.leafDeep, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mini calendario: los días con lo que ya tienen y, encima, las ubicaciones
/// propuestas (la recomendada brilla). Tocar una la selecciona.
class WeekPreview extends StatelessWidget {
  const WeekPreview({
    super.key,
    required this.days,
    required this.agenda,
    required this.placements,
    required this.today,
    this.best,
    this.selected,
    this.onSelect,
    this.highlight,
  });

  final List<DateTime> days;
  final List<Task> agenda;
  final List<Placement> placements;
  final DateTime today;
  final int? best;
  final int? selected;
  final ValueChanged<int>? onSelect;

  /// Un horario concreto a resaltar (al revisar una hora).
  final (DateTime, DateTime, String)? highlight;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final shown = days.take(7).toList();
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: moody.surface, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final day in shown)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${letters[day.weekday - 1]} ${day.day}',
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(
                        color: day == today ? AppColors.electricBlue : moody.textSecondary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ..._items(context, day),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _items(BuildContext context, DateTime day) {
    final moody = context.moody;
    bool same(DateTime a) => a.year == day.year && a.month == day.month && a.day == day.day;
    final entries = <(DateTime, Widget)>[];
    for (final task in agenda.where((t) => t.isActive && !t.isNote && t.scheduledStart != null && same(t.scheduledStart!))) {
      entries.add((
        task.scheduledStart!,
        _Block(time: TimeFormat.clock(task.scheduledStart!), title: task.title, color: task.isEvent ? AppColors.electricBlue : AppColors.leafDeep, muted: true),
      ));
    }
    for (var i = 0; i < placements.length; i++) {
      final placement = placements[i];
      if (!same(placement.day)) continue;
      entries.add((
        placement.gap.start,
        GestureDetector(
          key: ValueKey('placement-$i'),
          onTap: onSelect == null ? null : () => onSelect!(i),
          child: _Block(
            time: placement.part.label,
            title: placement.position,
            color: AppColors.leaf,
            glow: i == best,
            selected: i == selected,
          ),
        ),
      ));
    }
    final mark = highlight;
    if (mark != null && same(mark.$1)) {
      entries.add((mark.$1, _Block(time: '${TimeFormat.clock(mark.$1)}–${TimeFormat.clock(mark.$2)}', title: mark.$3, color: AppColors.leaf, glow: true, selected: true)));
    }
    entries.sort((a, b) => a.$1.compareTo(b.$1));
    if (entries.isEmpty) {
      return [Text('Libre', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 10.5))];
    }
    return [for (final (_, widget) in entries) widget];
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.time, required this.title, required this.color, this.muted = false, this.glow = false, this.selected = false});

  final String time;
  final String title;
  final Color color;
  final bool muted;
  final bool glow;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: muted ? 0.10 : 0.22),
        borderRadius: BorderRadius.circular(6),
        border: selected ? Border.all(color: color, width: 1.6) : null,
        boxShadow: glow ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: 1)] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(time, maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 8.5, fontWeight: FontWeight.w700)),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: muted ? moody.textSecondary : moody.textPrimary, fontSize: 9.5, fontWeight: FontWeight.w700, height: 1.1)),
        ],
      ),
    );
  }
}

/// Abre la conversación; devuelve el resultado ya guardado (o `null`).
Future<PlanOutcome?> showPlanConversation(BuildContext context, Task task, {bool reschedule = false, Future<bool> Function()? beforeSave}) =>
    Navigator.of(context).push<PlanOutcome>(
      PageRouteBuilder<PlanOutcome>(
        transitionDuration: AppMotion.duration(context, const Duration(milliseconds: 320)),
        reverseTransitionDuration: AppMotion.duration(context, const Duration(milliseconds: 220)),
        pageBuilder: (_, _, _) => PlanConversation(task: task, reschedule: reschedule, beforeSave: beforeSave),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: SlideTransition(position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)), child: child),
        ),
      ),
    );
