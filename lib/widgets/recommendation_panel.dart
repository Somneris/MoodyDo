// Qué hace: Panel de planificación como conversación: piensa, propone confirmar la
//   hora pedida o hasta tres opciones con la recomendada resaltada y su porqué, y
//   deja elegir otro día en un mes compacto.
// Usado por: screens/flows.dart
// Depende de: algorithm/algorithm_topics.dart, algorithm/plan_advisor.dart,
//   models/task.dart, services/haptics.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/moody_badge.dart, widgets/moody_leaf.dart,
//   widgets/plan_cards.dart, widgets/sheets.dart, widgets/ui_kit.dart
// Notas: Nada se guarda hasta elegir. Elegir algo claramente peor muestra en qué
//   pierde y pide confirmarlo.
import 'package:flutter/material.dart';

import '../algorithm/algorithm_topics.dart';
import '../algorithm/plan_advisor.dart';
import '../models/task.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_leaf.dart';
import 'moody_badge.dart';
import 'plan_cards.dart';
import 'sheets.dart';
import 'ui_kit.dart';

/// Elección ya guardada con éxito.
class PlanChoice {
  const PlanChoice({required this.outcome, required this.from});

  final PlanOutcome outcome;

  /// Posición de la tarjeta elegida (origen de la animación de destino).
  final Rect from;
}

enum _Stage { thinking, confirm, options, pickDay }

/// Panel de planificación como una conversación corta con MoodyDo:
///
/// 1. Piensa (la hoja gira).
/// 2. Si la hora pedida está libre: «Está libre. ¿Lo confirmo?», con la
///    tarjeta tal como quedará y, si hay algo mejor, el aviso con sus datos.
/// 3. Opciones (máximo tres) con la recomendada resaltada y su porqué; «Ver
///    por qué» muestra los hechos, la línea del día y el puntaje.
/// 4. «Prefiero otro día»: un mes compacto para elegir el día, y MoodyDo
///    opina sobre ese día y los de al lado.
///
/// Nada se guarda hasta que la persona elige.
class RecommendationPanel extends StatefulWidget {
  const RecommendationPanel({
    super.key,
    required this.task,
    required this.decide,
    required this.decideAround,
    required this.dayLoad,
    required this.onApply,
    this.onRejected,
    this.startWithOptions = false,
    this.now,
  });

  final Task task;
  final PlanDecision Function(Task task) decide;
  final PlanDecision Function(Task task, DateTime day) decideAround;
  final int Function(DateTime day) dayLoad;
  final Future<PlanOutcome> Function(Task task, PlanOption option) onApply;

  /// El usuario vio opciones del algoritmo y no eligió ninguna.
  final void Function(Task task)? onRejected;

  /// Reprogramar: empieza directamente en las opciones de MoodyDo.
  final bool startWithOptions;
  final DateTime Function()? now;

  @override
  State<RecommendationPanel> createState() => _RecommendationPanelState();
}

class _RecommendationPanelState extends State<RecommendationPanel> {
  late final Task _task = widget.startWithOptions ? widget.task.withoutSchedule() : widget.task;
  _Stage _stage = _Stage.thinking;
  PlanDecision? _decision;
  final _cardKeys = <GlobalKey>[];
  PlanOption? _selected;
  int? _expanded;
  int? _warned;
  bool _saving = false;
  bool _chosen = false;
  bool _sawOptions = false;
  String? _error;
  String? _message;

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _think(() => widget.decide(_task));
    });
  }

  @override
  void dispose() {
    if (_sawOptions && !_chosen) widget.onRejected?.call(_task);
    super.dispose();
  }

  /// Muestra a la hoja pensando un momento y luego el resultado.
  Future<void> _think(PlanDecision Function() decide, {bool forceOptions = false}) async {
    setState(() {
      _stage = _Stage.thinking;
      _message = null;
      _error = null;
      _selected = null;
      _expanded = null;
      _warned = null;
    });
    final animate = !MediaQuery.disableAnimationsOf(context);
    final minimum = animate ? Future<void>.delayed(const Duration(milliseconds: 450)) : Future<void>.value();
    PlanDecision decision;
    try {
      await Future<void>.delayed(Duration.zero);
      decision = decide();
      // Reprogramar es mover: el horario actual no se vuelve a proponer.
      final current = widget.startWithOptions ? widget.task.scheduledStart : null;
      if (current != null && decision.options.any((o) => o.slot?.start != current)) {
        decision = decision.withOptions(decision.options.where((o) => o.slot?.start != current).toList());
      }
    } catch (_) {
      decision = const PlanDecision(status: PlanStatus.noRoom, message: 'No pude analizarlo. Inténtalo de nuevo.');
    }
    await minimum;
    if (!mounted) return;
    Haptics.light();
    final requested = decision.options.where((o) => o.kind == PlanOptionKind.requested && o.outsideHours == null).firstOrNull;
    final confirm = !forceOptions && decision.status == PlanStatus.free && requested != null;
    // En las opciones, la recomendada va primero.
    final ordered = [...decision.options]
      ..sort((a, b) {
        final sa = a.explanation?.score ?? -1;
        final sb = b.explanation?.score ?? -1;
        return sb.compareTo(sa);
      });
    setState(() {
      _decision = confirm ? decision : decision.withOptions(ordered);
      _cardKeys
        ..clear()
        ..addAll(List.generate(decision.options.length, (i) => GlobalKey(debugLabel: 'option-$i')));
      _stage = confirm ? _Stage.confirm : _Stage.options;
      _sawOptions = _sawOptions || decision.options.any((o) => o.kind != PlanOptionKind.requested && o.slot != null);
    });
  }

  /// «Cambiar hora»: lo que propone MoodyDo sin la hora pedida, con la pedida
  /// como referencia.
  void _changeTime() {
    final requested = _task.scheduledStart;
    _think(
      () => widget.decide(_task.withoutSchedule().copyWith(preferredStartAt: requested)),
      forceOptions: true,
    );
  }

  void _askDay() => setState(() {
    _stage = _Stage.pickDay;
    _expanded = null;
    _warned = null;
    _error = null;
  });

  void _pickDay(DateTime day) {
    Haptics.selection();
    _think(() => widget.decideAround(_task, day), forceOptions: true);
  }

  Future<void> _choose(PlanOption option, int index) async {
    if (_saving) return;
    // Elegir algo claramente peor que la recomendada pide confirmarlo.
    final comparison = option.explanation?.comparison ?? const <String>[];
    if (comparison.isNotEmpty && _warned != index && _stage == _Stage.options) {
      Haptics.light();
      setState(() => _warned = index);
      return;
    }
    Haptics.light();
    setState(() {
      _selected = option;
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final box = index < _cardKeys.length ? _cardKeys[index].currentContext?.findRenderObject() as RenderBox? : null;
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

  LeafExpression? get _expression => switch (_stage) {
    _Stage.thinking => LeafExpression.thinking,
    _Stage.pickDay => LeafExpression.question,
    _Stage.confirm => (_decision?.options.first.explanation?.comparison.isNotEmpty ?? false) ? LeafExpression.worried : LeafExpression.happy,
    _Stage.options =>
      _decision == null || _decision!.options.isEmpty
          ? LeafExpression.sad
          : (_decision!.status == PlanStatus.free ? LeafExpression.happy : LeafExpression.worried),
  };

  String get _headline => switch (_stage) {
    _Stage.thinking => 'Déjame revisar tu agenda…',
    _Stage.pickDay => 'Mira tu calendario y dime qué día te gustaría.',
    _Stage.confirm => _decision?.message ?? '',
    _Stage.options => _message ?? _optionsMessage,
  };

  String get _optionsMessage {
    final decision = _decision;
    if (decision == null) return '';
    if (decision.options.isEmpty) return decision.message;
    if (decision.status == PlanStatus.free && decision.options.every((o) => o.kind == PlanOptionKind.recommended)) {
      return decision.message.startsWith('Estos horarios') ? 'Te propongo estos horarios. El primero es el que mejor te queda.' : decision.message;
    }
    return decision.message;
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SheetScaffold(
      title: _task.isEvent ? 'Evento' : 'Tarea',
      children: [
        Center(
          child: MoodyLeaf(
            size: 64,
            thinking: _stage == _Stage.thinking,
            expression: _expression,
            pulseToken: _stage.index + (_saving ? 10 : 0),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
          child: Text(
            _headline,
            key: ValueKey('plan-message-$_headline'),
            textAlign: TextAlign.center,
            style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 17),
          ),
        ),
        if (_stage != _Stage.thinking) ...[
          const SizedBox(height: 4),
          const Center(child: MoodyBadge(topic: AlgorithmTopic.planning)),
        ],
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
                if (_selected != null)
                  TextButton(
                    onPressed: () => _choose(_selected!, _decision!.options.indexOf(_selected!)),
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
      case _Stage.thinking:
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Opacity(opacity: 0.6, child: TaskPreviewCard(task: _task, today: _now)),
        );
      case _Stage.pickDay:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlanDayPicker(today: _now, loadOf: widget.dayLoad, onPick: _pickDay),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                key: const ValueKey('plan-back-options'),
                onPressed: () => setState(() => _stage = _Stage.options),
                child: const Text('Volver a las opciones'),
              ),
            ),
          ],
        );
      case _Stage.confirm:
        final option = _decision!.options.first;
        final explanation = option.explanation;
        final slot = option.slot!;
        final comparison = explanation?.comparison ?? const <String>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KeyedSubtree(
              key: _cardKeys.isEmpty ? null : _cardKeys.first,
              child: TaskPreviewCard(task: _task, start: slot.start, end: slot.end, today: _now),
            ),
            if (explanation != null) ...[
              const SizedBox(height: 10),
              ExplanationFacts(facts: explanation.facts, limit: 3),
            ],
            if (comparison.isNotEmpty) ...[
              const SizedBox(height: 8),
              _WarningBox(lines: comparison, title: 'Ojo: hay un horario mejor'),
            ],
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('plan-change'),
                  onPressed: _saving ? null : _changeTime,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('Cambiar hora'),
                ),
                PrimaryButton.green(
                  key: const ValueKey('option-choose-0'),
                  icon: Icons.check_rounded,
                  label: 'Confirmar',
                  loading: _saving,
                  onPressed: () => _choose(option, 0),
                ),
              ],
            ),
          ],
        );
      case _Stage.options:
        final decision = _decision!;
        final options = decision.options;
        final best = decision.best;
        final expanded = _expanded;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final notice in decision.notices.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  notice,
                  key: const ValueKey('plan-notice'),
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ),
            for (var i = 0; i < options.length; i++)
              if (expanded == null || expanded == i)
                _Stagger(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OptionCard(
                      key: _cardKeys.length > i ? _cardKeys[i] : null,
                      index: i,
                      task: _task,
                      option: options[i],
                      today: _now,
                      recommended: identical(options[i], best),
                      expanded: expanded == i,
                      warned: _warned == i,
                      saving: _saving && _selected == options[i],
                      dimmed: _saving && _selected != options[i],
                      onChoose: () => _choose(options[i], i),
                      onWhy: () => setState(() => _expanded = expanded == i ? null : i),
                    ),
                  ),
                ),
            if (expanded == null)
              Center(
                child: TextButton.icon(
                  key: const ValueKey('plan-other-day'),
                  onPressed: _saving ? null : _askDay,
                  icon: const Icon(Icons.calendar_month_rounded, size: 18),
                  label: const Text('Prefiero otro día'),
                ),
              ),
          ],
        );
    }
  }
}

class _WarningBox extends StatelessWidget {
  const _WarningBox({required this.lines, required this.title});

  final List<String> lines;
  final String title;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      key: const ValueKey('plan-warning'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.amber.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.priority_high_rounded, size: 16, color: AppColors.flame),
              const SizedBox(width: 6),
              Expanded(child: Text(title, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800))),
            ],
          ),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 22),
              child: Text(line, style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 12.5)),
            ),
        ],
      ),
    );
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

/// Una opción: la tarjeta como quedará, su porqué breve y, al desplegarla,
/// todos los hechos, la línea del día y el puntaje.
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    super.key,
    required this.index,
    required this.task,
    required this.option,
    required this.today,
    required this.recommended,
    required this.expanded,
    required this.warned,
    required this.saving,
    required this.dimmed,
    required this.onChoose,
    required this.onWhy,
  });

  final int index;
  final Task task;
  final PlanOption option;
  final DateTime today;
  final bool recommended;
  final bool expanded;
  final bool warned;
  final bool saving;
  final bool dimmed;
  final VoidCallback onChoose;
  final VoidCallback onWhy;

  String get _action => switch (option.kind) {
    PlanOptionKind.requested => option.outsideHours != null ? 'Agendar de todas formas' : 'Confirmar',
    PlanOptionKind.moveFlexible => 'Mover y confirmar',
    PlanOptionKind.dateOnly => 'Guardar así',
    _ => 'Elegir',
  };

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final slot = option.slot;
    final explanation = option.explanation;
    final comparison = explanation?.comparison ?? const <String>[];
    return AnimatedOpacity(
      duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
      opacity: dimmed ? 0.45 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (slot != null)
            TaskPreviewCard(task: task, start: slot.start, end: slot.end, today: today, highlight: recommended, badge: recommended ? 'Recomendada' : null)
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: moody.surface, borderRadius: BorderRadius.circular(18)),
              child: Text(option.label, textAlign: TextAlign.center, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15)),
            ),
          const SizedBox(height: 6),
          Text(
            option.reason,
            key: ValueKey('option-reason-$index'),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: recommended ? moody.textPrimary : moody.textSecondary, fontSize: 12.5),
          ),
          if (recommended && !expanded && slot != null && explanation != null && explanation.tellsOrder) ...[
            const SizedBox(height: 8),
            PlanStoryCard(task: task, start: slot.start, end: slot.end, explanation: explanation),
          ],
          if (expanded && explanation != null) ...[
            const SizedBox(height: 10),
            const Center(child: MoodyBadge(topic: AlgorithmTopic.why)),
            const SizedBox(height: 6),
            ExplanationFacts(facts: explanation.facts),
            if (slot != null && explanation.tellsOrder) ...[
              const SizedBox(height: 10),
              PlanStoryCard(task: task, start: slot.start, end: slot.end, explanation: explanation),
            ],
            const SizedBox(height: 10),
            ScoreBars(breakdown: explanation.breakdown),
            if (comparison.isNotEmpty) ...[
              const SizedBox(height: 8),
              _WarningBox(lines: comparison, title: 'Frente a la recomendada'),
            ],
          ],
          if (warned && comparison.isNotEmpty) ...[
            const SizedBox(height: 8),
            _WarningBox(lines: comparison, title: 'Ojo: esta no es la mejor opción'),
          ],
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              if (explanation != null)
                TextButton(
                  key: ValueKey('option-why-$index'),
                  onPressed: onWhy,
                  child: Text(expanded ? 'Volver a las opciones' : 'Ver por qué'),
                ),
              recommended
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
                          : Text(warned ? 'Elegir de todas formas' : _action),
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Abre el panel y devuelve la elección ya guardada (o `null`).
Future<PlanChoice?> showRecommendationPanel(
  BuildContext context, {
  required Task task,
  required PlanDecision Function(Task) decide,
  required PlanDecision Function(Task, DateTime) decideAround,
  required int Function(DateTime) dayLoad,
  required Future<PlanOutcome> Function(Task, PlanOption) onApply,
  void Function(Task)? onRejected,
  bool startWithOptions = false,
  DateTime Function()? now,
}) => showMoodyDialog<PlanChoice>(
  context,
  maxWidth: 480,
  builder: (_) => RecommendationPanel(
    task: task,
    decide: decide,
    decideAround: decideAround,
    dayLoad: dayLoad,
    onApply: onApply,
    onRejected: onRejected,
    startWithOptions: startWithOptions,
    now: now,
  ),
);

