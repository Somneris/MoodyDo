import 'dart:async';

import 'package:flutter/material.dart';

import '../algorithm/schedule_recommendation_engine.dart';
import '../models/task.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_orb.dart';
import 'sheets.dart';
import 'ui_kit.dart';

/// Resultado de elegir una alternativa ya guardada con éxito.
class RecommendationChoice {
  const RecommendationChoice({required this.task, required this.from});

  /// Tarea tal como quedó programada.
  final Task task;

  /// Posición de la tarjeta elegida (origen de la animación de destino).
  final Rect from;
}

enum _Stage { duration, planning, results, empty }

/// Panel flotante de planificación.
///
/// 1. Si la tarea no tiene duración, la pide (con la duración de
///    concentración del perfil como sugerencia explícita).
/// 2. La esfera "planifica" mientras se calculan las alternativas.
/// 3. Aparecen hasta tres alternativas escalonadas.
/// 4. Al elegir, la tarjeta se resalta y se guarda; el panel solo se cierra
///    si el guardado tuvo éxito. Si falla, se muestra el error y se puede
///    reintentar sin perder la selección.
class RecommendationPanel extends StatefulWidget {
  const RecommendationPanel({
    super.key,
    required this.task,
    required this.compute,
    required this.onConfirm,
    this.suggestedDuration,
  });

  final Task task;
  final List<ScheduleRecommendation> Function(Task task) compute;
  final Future<ActionResult> Function(Task task, ScheduleRecommendation option) onConfirm;
  final int? suggestedDuration;

  @override
  State<RecommendationPanel> createState() => _RecommendationPanelState();
}

class _RecommendationPanelState extends State<RecommendationPanel> {
  late Task _task = widget.task;
  late _Stage _stage = widget.task.hasKnownDuration ? _Stage.planning : _Stage.duration;
  List<ScheduleRecommendation> _options = const [];
  final _keys = <GlobalKey>[];
  ScheduleRecommendation? _selected;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Reprogramar una tarea que ya tiene duración entra directo a planificar.
    // _plan lee MediaQuery y llama a setState, así que no puede ejecutarse
    // dentro de initState (era la causa del congelamiento: la aserción
    // impedía construir el panel y la barrera modal bloqueaba la pantalla).
    if (_stage == _Stage.planning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _plan();
      });
    }
  }

  Future<void> _plan() async {
    setState(() {
      _stage = _Stage.planning;
      _error = null;
    });
    final animate = !MediaQuery.disableAnimationsOf(context);
    // El cálculo es rápido; la pausa mínima deja ver el estado de
    // planificación sin bloquear (se cancela si el panel se cierra).
    final minimum = animate ? Future<void>.delayed(const Duration(milliseconds: 950)) : Future<void>.value();
    List<ScheduleRecommendation> options;
    try {
      await Future<void>.delayed(Duration.zero);
      options = widget.compute(_task);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.empty;
        _error = 'No se pudieron calcular las alternativas.';
      });
      return;
    }
    await minimum;
    if (!mounted) return;
    Haptics.light();
    setState(() {
      _options = options;
      _keys
        ..clear()
        ..addAll(List.generate(options.length, (i) => GlobalKey(debugLabel: 'option-$i')));
      _stage = options.isEmpty ? _Stage.empty : _Stage.results;
    });
  }

  Future<void> _choose(ScheduleRecommendation option, int index) async {
    if (_saving) return;
    Haptics.light();
    setState(() {
      _selected = option;
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final box = _keys[index].currentContext?.findRenderObject() as RenderBox?;
    final from = box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size;
    final result = await widget.onConfirm(_task, option);
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _saving = false;
        _error = result.message;
      });
      return;
    }
    Haptics.success();
    navigator.pop(RecommendationChoice(task: _task.withoutSchedule().scheduledAt(option.slot.start), from: from));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SheetScaffold(
      title: switch (_stage) {
        _Stage.duration => '¿Cuánto durará?',
        _Stage.planning => 'Planificando…',
        _ => 'Elige un horario',
      },
      subtitle: _task.title,
      children: [
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 300)),
          curve: Curves.easeOutCubic,
          child: Center(
            child: MoodyOrb(
              size: _stage == _Stage.results ? 76 : 130,
              thinking: _stage == _Stage.planning,
              pulseToken: _stage.index + (_saving ? 10 : 0),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: AppMotion.duration(context, const Duration(milliseconds: 320)),
          child: KeyedSubtree(key: ValueKey(_stage), child: _body(context, moody)),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(_error!, style: AppText.caption.copyWith(color: AppColors.red))),
                if (_selected != null && _stage == _Stage.results)
                  TextButton(
                    onPressed: () => _choose(_selected!, _options.indexOf(_selected!)),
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
      case _Stage.duration:
        final suggested = widget.suggestedDuration;
        final options = {15, 30, 45, 60, 90, 120, ?suggested}.toList()..sort();
        return Column(
          children: [
            Text(
              'Para encontrar un espacio que alcance necesito una estimación. Puedes cambiarla después.',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: moody.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in options)
                  ActionChip(
                    key: ValueKey('duration-$minutes'),
                    avatar: minutes == suggested ? const Icon(Icons.psychology_alt_rounded, size: 16) : null,
                    label: Text(minutes == suggested ? '$minutes min · tu concentración' : '$minutes min'),
                    onPressed: () {
                      setState(() => _task = _task.copyWith(durationMinutes: minutes));
                      _plan();
                    },
                  ),
              ],
            ),
          ],
        );
      case _Stage.planning:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Revisando tu disponibilidad, tu energía y tu agenda…',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: moody.textSecondary),
          ),
        );
      case _Stage.empty:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            _task.deadline != null
                ? 'No hay espacios viables antes de la fecha límite dentro de tu disponibilidad. Puedes guardar la tarea sin horario o ajustar tu disponibilidad.'
                : 'No hay espacios viables en los próximos 14 días dentro de tu disponibilidad. Puedes guardar la tarea sin horario o ajustar tu disponibilidad.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: moody.textSecondary),
          ),
        );
      case _Stage.results:
        return Column(
          children: [
            Text(
              'Nada se agenda hasta que elijas.',
              style: AppText.caption.copyWith(color: moody.textSecondary),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < _options.length; i++)
              _Stagger(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _OptionCard(
                    key: _keys[i],
                    option: _options[i],
                    task: _task,
                    selected: _selected == _options[i],
                    saving: _saving && _selected == _options[i],
                    dimmed: _saving && _selected != _options[i],
                    onChoose: () => _choose(_options[i], i),
                  ),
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
      duration: AppMotion.duration(context, Duration(milliseconds: 360 + 120 * index)),
      curve: Interval(index * 0.18, 1, curve: Curves.easeOutCubic),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(offset: Offset(0, 18 * (1 - value)), child: child),
      ),
      child: child,
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    super.key,
    required this.option,
    required this.task,
    required this.selected,
    required this.saving,
    required this.dimmed,
    required this.onChoose,
  });

  final ScheduleRecommendation option;
  final Task task;
  final bool selected;
  final bool saving;
  final bool dimmed;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final b = option.breakdown;
    final roleColor = switch (option.role) {
      RecommendationRole.best => AppColors.leaf,
      RecommendationRole.alternative => AppColors.blue,
      RecommendationRole.userProposal => AppColors.amber,
    };
    final roleLabel = switch (option.role) {
      RecommendationRole.best when option.originalUserProposal != null => 'Recomendada · tu hora',
      RecommendationRole.best => 'Recomendada',
      RecommendationRole.alternative => 'Alternativa',
      RecommendationRole.userProposal when option.userProposalAdjusted => 'Cerca de tu hora',
      RecommendationRole.userProposal => 'Tu propuesta',
    };
    final start = option.slot.start;
    final minutes = task.durationMinutes ?? option.slot.availableMinutes;
    final energyText = b.projectedEnergy == null
        ? 'Energía: sin registro de hoy'
        : b.energyCompatibility >= 75
        ? 'Energía: buena compatibilidad'
        : b.energyCompatibility >= 45
        ? 'Energía: compatibilidad media'
        : 'Energía: exigente para ese momento';
    return AnimatedOpacity(
      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
      opacity: dimmed ? 0.45 : 1,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? roleColor.withValues(alpha: 0.12) : moody.surfaceRaised,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? roleColor : moody.stroke, width: selected ? 1.6 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: TonalChip(label: roleLabel, color: roleColor, dense: true, icon: option.isBest ? Icons.star_rounded : null),
                ),
                const SizedBox(width: 8),
                const Spacer(),
                if (option.isSelectable)
                  Text('${b.score.round()}/100', style: AppText.pill.copyWith(color: roleColor)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${TaskLabels.day(start)} · ${TaskLabels.time(start)} – ${TaskLabels.time(start.add(Duration(minutes: minutes)))}',
              style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 17),
            ),
            const SizedBox(height: 2),
            Text('$minutes min', style: AppText.caption.copyWith(color: moody.textSecondary)),
            const SizedBox(height: 8),
            Text(option.explanation, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: 13.5)),
            const SizedBox(height: 8),
            if (option.isSelectable)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  TonalChip(dense: true, icon: Icons.bolt_rounded, label: energyText, color: AppColors.leaf),
                  const TonalChip(dense: true, icon: Icons.event_available_rounded, label: 'Dentro de tu disponibilidad', color: AppColors.cyan),
                ],
              ),
            if (option.userProposalAdjusted && option.originalUserProposal != null) ...[
              const SizedBox(height: 6),
              Text(
                'Pediste ${TaskLabels.time(option.originalUserProposal!.start)}: esa franja está ocupada, esta es la más cercana libre.',
                style: AppText.caption.copyWith(color: AppColors.amber),
              ),
            ],
            if (!option.isSelectable) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.block_rounded, size: 16, color: AppColors.red),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Tu hora (${TaskLabels.time(option.slot.start)}) no es viable: está fuera de tu disponibilidad, ya pasó o choca con tu agenda.',
                      style: AppText.caption.copyWith(color: AppColors.red),
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  style: option.isBest ? FilledButton.styleFrom(backgroundColor: AppColors.leafDeep) : null,
                  onPressed: saving || dimmed ? null : onChoose,
                  child: saving
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Elegir este horario'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Abre el panel y devuelve la elección ya guardada (o `null`).
Future<RecommendationChoice?> showRecommendationPanel(
  BuildContext context, {
  required Task task,
  required List<ScheduleRecommendation> Function(Task) compute,
  required Future<ActionResult> Function(Task, ScheduleRecommendation) onConfirm,
  int? suggestedDuration,
}) => showMoodyDialog<RecommendationChoice>(
  context,
  maxWidth: 560,
  builder: (_) => RecommendationPanel(
    task: task,
    compute: compute,
    onConfirm: onConfirm,
    suggestedDuration: suggestedDuration,
  ),
);
