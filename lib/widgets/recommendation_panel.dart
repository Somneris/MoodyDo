// Qué hace: panel de la esfera. Conversa con el usuario: pregunta cuándo o cuánto
//   dura si hace falta, muestra brevemente que analiza y presenta los avisos y
//   las opciones del algoritmo. Nada se guarda hasta que el usuario elige.
// Usado por: screens/flows.dart
// Depende de: algorithm/plan_advisor.dart, models/task.dart,
//   services/input_interpreter_service.dart, state/app_controller.dart,
//   widgets/moody_orb.dart, widgets/sheets.dart, widgets/task_fields.dart
// Notas: si guardar falla, el panel sigue abierto con el error y permite
//   reintentar sin perder la selección.
import 'dart:async';

import 'package:flutter/material.dart';

import '../algorithm/plan_advisor.dart';
import '../models/task.dart';
import '../services/haptics.dart';
import '../services/input_interpreter_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_orb.dart';
import 'sheets.dart';
import 'task_fields.dart';
import 'ui_kit.dart';

/// Elección ya guardada con éxito.
class PlanChoice {
  const PlanChoice({required this.outcome, required this.from});

  final PlanOutcome outcome;

  /// Posición de la tarjeta elegida (origen de la animación de destino).
  final Rect from;
}

enum _Stage { ask, duration, planning, results }

class RecommendationPanel extends StatefulWidget {
  const RecommendationPanel({
    super.key,
    required this.task,
    required this.decide,
    required this.onApply,
    this.onRejected,
    this.askWhen = false,
    this.now,
  });

  final Task task;
  final PlanDecision Function(Task task) decide;
  final Future<PlanOutcome> Function(Task task, PlanOption option) onApply;

  /// El usuario vio opciones del algoritmo y no eligió ninguna.
  final void Function(Task task)? onRejected;

  /// Empieza preguntando "¿Cuándo quieres hacer esta actividad?" (reprogramar).
  final bool askWhen;
  final DateTime Function()? now;

  @override
  State<RecommendationPanel> createState() => _RecommendationPanelState();
}

class _RecommendationPanelState extends State<RecommendationPanel> {
  late Task _task = widget.task;
  late _Stage _stage = widget.askWhen ? _Stage.ask : _Stage.planning;
  PlanDecision? _decision;
  final _keys = <GlobalKey>[];
  PlanOption? _selected;
  bool _saving = false;
  bool _chosen = false;
  bool _sawOptions = false;
  String? _error;
  final _when = TextEditingController();
  late final _interpreter = InputInterpreterService(clock: widget.now);

  @override
  void initState() {
    super.initState();
    // _plan lee MediaQuery y llama a setState: no puede ejecutarse dentro de
    // initState (ahí estuvo el congelamiento corregido en el paso 10).
    if (_stage == _Stage.planning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _plan();
      });
    }
  }

  @override
  void dispose() {
    if (_sawOptions && !_chosen) widget.onRejected?.call(_task);
    _when.dispose();
    super.dispose();
  }

  Future<void> _plan() async {
    setState(() {
      _stage = _Stage.planning;
      _error = null;
      _selected = null;
    });
    final animate = !MediaQuery.disableAnimationsOf(context);
    // Una pausa breve deja ver a la esfera analizando, sin demorar la acción.
    final minimum = animate ? Future<void>.delayed(const Duration(milliseconds: 450)) : Future<void>.value();
    PlanDecision decision;
    try {
      await Future<void>.delayed(Duration.zero);
      decision = widget.decide(_task);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.results;
        _decision = const PlanDecision(status: PlanStatus.noRoom, message: 'No pude analizarlo. Inténtalo de nuevo.');
      });
      return;
    }
    await minimum;
    if (!mounted) return;
    Haptics.light();
    setState(() {
      _decision = decision;
      _keys
        ..clear()
        ..addAll(List.generate(decision.options.length, (i) => GlobalKey(debugLabel: 'option-$i')));
      _stage = decision.status == PlanStatus.needsDuration ? _Stage.duration : _Stage.results;
      _sawOptions = _sawOptions ||
          decision.options.any((option) => option.kind != PlanOptionKind.requested && option.slot != null);
    });
  }

  Future<void> _choose(PlanOption option, int index) async {
    if (_saving) return;
    Haptics.light();
    setState(() {
      _selected = option;
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final box = index < _keys.length ? _keys[index].currentContext?.findRenderObject() as RenderBox? : null;
    final from = box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size;
    final result = await widget.onApply(_task, option);
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _saving = false;
        _error = result.message;
      });
      return;
    }
    _chosen = true;
    Haptics.success();
    navigator.pop(PlanChoice(outcome: result, from: from));
  }

  /// Interpreta "mañana a las 5" y vuelve a analizar.
  void _submitWhen() {
    final parsed = _interpreter.interpret(_when.text);
    if (parsed.scheduledDate == null && parsed.scheduledHour == null) {
      setState(() => _error = 'No lo entendí. Prueba «mañana a las 5».');
      return;
    }
    final today = (widget.now ?? DateTime.now)();
    setState(() {
      _task = _task.withoutSchedule().copyWith(
        scheduledDate: parsed.scheduledDate ?? DateTime(today.year, today.month, today.day),
        scheduledHour: parsed.scheduledHour,
        scheduledMinute: parsed.scheduledMinute,
      );
    });
    _plan();
  }

  Future<void> _pickDateTime() async {
    final today = (widget.now ?? DateTime.now)();
    final date = await showDatePicker(
      context: context,
      initialDate: _task.scheduledDate != null && !_task.scheduledDate!.isBefore(today) ? _task.scheduledDate! : today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 3, 12, 31),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(today));
    if (!mounted) return;
    setState(() {
      _task = _task.withoutSchedule().copyWith(
        scheduledDate: date,
        scheduledHour: time?.hour,
        scheduledMinute: time?.minute,
      );
    });
    _plan();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final decision = _decision;
    final message = switch (_stage) {
      _Stage.ask => '¿Cuándo quieres hacer esta actividad?',
      _Stage.duration => decision?.message ?? '¿Cuánto te tomará?',
      _Stage.planning => 'Revisando tu agenda…',
      _Stage.results => decision?.message ?? '',
    };
    return SheetScaffold(
      title: _task.title,
      children: [
        Center(
          child: MoodyOrb(
            size: _stage == _Stage.results ? 64 : 96,
            thinking: _stage == _Stage.planning,
            pulseToken: _stage.index + (_saving ? 10 : 0),
          ),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
          child: Text(
            message,
            key: ValueKey(message),
            textAlign: TextAlign.center,
            style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 18),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
          child: KeyedSubtree(key: ValueKey(_stage), child: _body(context, moody)),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 18),
                const SizedBox(width: 6),
                Flexible(child: Text(_error!, style: AppText.caption.copyWith(color: AppColors.red))),
                if (_selected != null && _stage == _Stage.results)
                  TextButton(
                    onPressed: () => _choose(_selected!, decision!.options.indexOf(_selected!)),
                    child: const Text('Reintentar'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, MoodyColors moody) {
    switch (_stage) {
      case _Stage.planning:
        return const SizedBox(height: 8);
      case _Stage.ask:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('plan-when'),
              controller: _when,
              autofocus: true,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _submitWhen(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: const InputDecoration(hintText: 'Ej.: mañana a las 5'),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('plan-pick'),
                  onPressed: _pickDateTime,
                  icon: const Icon(Icons.calendar_month_rounded, size: 18),
                  label: const Text('Elegir fecha'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('plan-auto'),
                  onPressed: () {
                    _task = _task.withoutSchedule();
                    _plan();
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Que Moody elija'),
                ),
              ],
            ),
          ],
        );
      case _Stage.duration:
        final options = _decision?.options ?? const <PlanOption>[];
        final suggested = _decision?.suggestedDuration;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (suggested != null)
              Center(
                child: ActionChip(
                  key: const ValueKey('panel-duration-suggested'),
                  avatar: const Icon(Icons.auto_awesome_rounded, size: 15),
                  label: Text('Usar ${formatDuration(suggested)}'),
                  onPressed: () {
                    setState(() => _task = _task.copyWith(durationMinutes: suggested));
                    _plan();
                  },
                ),
              ),
            DurationWheel(
              minutes: _task.durationMinutes,
              onChanged: (minutes) {
                if (minutes == null) {
                  // "No lo sé": se guarda sin un horario que no se puede reservar.
                  if (options.isNotEmpty) _choose(options.first, 0);
                  return;
                }
                setState(() => _task = _task.copyWith(durationMinutes: minutes));
                _plan();
              },
            ),
          ],
        );
      case _Stage.results:
        final decision = _decision!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final notice in decision.notices)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  notice,
                  key: const ValueKey('plan-notice'),
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ),
            if (decision.notices.isNotEmpty) const SizedBox(height: 6),
            for (var i = 0; i < decision.options.length; i++)
              _Stagger(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _OptionCard(
                    key: _keys[i],
                    index: i,
                    option: decision.options[i],
                    primary: i == 0,
                    selected: _selected == decision.options[i],
                    saving: _saving && _selected == decision.options[i],
                    dimmed: _saving && _selected != decision.options[i],
                    onChoose: () => _choose(decision.options[i], i),
                  ),
                ),
              ),
            Center(
              child: TextButton(
                key: const ValueKey('plan-other-time'),
                onPressed: _saving ? null : () => setState(() => _stage = _Stage.ask),
                child: const Text('Prefiero otra hora'),
              ),
            ),
          ],
        );
    }
  }
}

class _Stagger extends StatelessWidget {
  const _Stagger({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.duration(context, Duration(milliseconds: 260 + 70 * index)),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, 14 * (1 - value)), child: child),
      ),
      child: child,
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    super.key,
    required this.index,
    required this.option,
    required this.primary,
    required this.selected,
    required this.saving,
    required this.dimmed,
    required this.onChoose,
  });

  final int index;
  final PlanOption option;
  final bool primary;
  final bool selected;
  final bool saving;
  final bool dimmed;
  final VoidCallback onChoose;

  String get _action => switch (option.kind) {
    PlanOptionKind.requested => 'Confirmar',
    PlanOptionKind.moveFlexible => 'Mover y confirmar',
    PlanOptionKind.dateOnly => 'Guardar así',
    _ => 'Elegir este horario',
  };

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return AnimatedOpacity(
      duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
      opacity: dimmed ? 0.45 : 1,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: AppSurfaces.raised(
          context,
          radius: 18,
          depth: selected ? 6 : 3,
          outlined: selected,
          color: selected ? AppColors.leaf.withValues(alpha: 0.08) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              option.label,
              textAlign: TextAlign.center,
              style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 17),
            ),
            const SizedBox(height: 3),
            Text(
              option.reason,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: moody.textSecondary),
            ),
            const SizedBox(height: 10),
            Center(
              child: primary
                  ? PrimaryButton.green(
                      key: ValueKey('option-choose-$index'),
                      label: _action,
                      loading: saving,
                      onPressed: dimmed ? null : onChoose,
                    )
                  : OutlinedButton(
                      key: ValueKey('option-choose-$index'),
                      onPressed: saving || dimmed ? null : onChoose,
                      child: saving
                          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_action),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Abre el panel y devuelve la elección ya guardada (o `null`).
Future<PlanChoice?> showRecommendationPanel(
  BuildContext context, {
  required Task task,
  required PlanDecision Function(Task) decide,
  required Future<PlanOutcome> Function(Task, PlanOption) onApply,
  void Function(Task)? onRejected,
  bool askWhen = false,
  DateTime Function()? now,
}) => showMoodyDialog<PlanChoice>(
  context,
  maxWidth: 480,
  builder: (_) => RecommendationPanel(
    task: task,
    decide: decide,
    onApply: onApply,
    onRejected: onRejected,
    askWhen: askWhen,
    now: now,
  ),
);
