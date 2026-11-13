// Qué hace: Tarjeta simple de una tarea o evento y su control para completarla.
// Usado por: screens/category_detail_screen.dart, screens/flows.dart,
//   screens/home_screen.dart, screens/quick_lists_screen.dart,
//   widgets/day_timeline.dart
// Depende de: models/task.dart, motion/completion_burst.dart, theme/app_theme.dart,
//   widgets/moody_dialogs.dart, widgets/plan_cards.dart, widgets/ui_kit.dart
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task.dart';
import '../motion/completion_burst.dart';
import '../theme/app_theme.dart';
import 'moody_dialogs.dart';
import 'plan_cards.dart';
import 'ui_kit.dart';

class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.onOpen,
    required this.onToggleComplete,
    this.showDay = false,
    this.hideTime = false,
  });

  final Task task;
  final VoidCallback onOpen;
  final VoidCallback onToggleComplete;

  /// Muestra el día, para las listas que mezclan fechas.
  final bool showDay;

  /// Oculta la hora cuando ya se ve al lado, como en la línea de tiempo.
  final bool hideTime;

  String _when() {
    final start = task.scheduledStart;
    if (task.allDay) return 'Todo el día';
    if (start == null) {
      return task.scheduledDate != null && showDay ? TaskLabels.day(task.scheduledDate!) : 'Sin hora';
    }
    final end = task.scheduledEnd;
    final range = end != null && task.hasKnownDuration ? '${TaskLabels.time(start)} – ${TaskLabels.time(end)}' : TaskLabels.time(start);
    if (showDay) return '${TaskLabels.day(start)} · $range';
    return hideTime ? '' : range;
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final done = task.isCompleted;
    final when = _when();
    final extra = [
      if (task.deadline != null && !task.isEvent) 'Límite ${TaskLabels.day(task.deadline!)}',
    ].join(' · ');
    final row = Row(
        children: [
          Container(
            width: 4,
            height: 30,
            decoration: BoxDecoration(
              color: TaskLabels.categoryColor(task.category).withValues(alpha: done ? 0.3 : 1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (when.isNotEmpty)
                  Text(
                    when,
                    key: ValueKey('task-when-${task.id}'),
                    style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                Text.rich(
                  TextSpan(
                    text: task.title,
                    children: [
                      if (task.generatedByAlgorithm)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: 5),
                            child: Tooltip(
                              message: 'Horario recomendado por MoodyDo',
                              child: Icon(Icons.auto_awesome_rounded, size: 13, color: AppColors.electricBlue),
                            ),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(
                    fontSize: 15,
                    color: done ? moody.textMuted : moody.textPrimary,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: moody.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(child: TaskMetaRow(task: task, size: 14)),
                    if (extra.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(extra, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          CompleteControl(done: done, event: task.isEvent, onTap: onToggleComplete),
        ],
      );
    return MoodyCard(
      key: ValueKey('task-${task.id}'),
      radius: 16,
      depth: 2,
      padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
      onTap: onOpen,
      // Al completarla, la tarjeta se transforma y pregunta ahí mismo.
      child: ValueListenableBuilder<InlineCompletionRequest?>(
        valueListenable: InlineCompletion.current,
        builder: (context, request, _) {
          final asking = request != null && request.taskId == task.id && done;
          if (asking) request.claimed = true;
          return AnimatedSize(
            duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row,
                if (asking) _InlineCompletionPanel(key: ValueKey('complete-inline-${task.id}'), task: task, onDone: request.answer),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Pedido para completar dentro de la tarjeta: la tarjeta de esa actividad lo
/// toma y responde ahí mismo; si ninguna está a la vista, se usa la ventana.
class InlineCompletionRequest {
  InlineCompletionRequest(this.taskId);

  final String? taskId;
  final _completer = Completer<FeelingResult?>();
  bool claimed = false;

  void answer(FeelingResult? result) {
    if (InlineCompletion.current.value == this) InlineCompletion.current.value = null;
    if (!_completer.isCompleted) _completer.complete(result);
  }
}

class InlineCompletion {
  static final current = ValueNotifier<InlineCompletionRequest?>(null);

  /// `(true, resultado)` si una tarjeta respondió; `(false, null)` si ninguna
  /// estaba a la vista.
  static Future<(bool, FeelingResult?)> ask(Task task) async {
    current.value?.answer(null);
    final request = InlineCompletionRequest(task.id);
    current.value = request;
    await WidgetsBinding.instance.endOfFrame;
    if (!request.claimed) {
      if (current.value == request) current.value = null;
      return (false, null);
    }
    return (true, await request._completer.future);
  }
}

/// Tiempo real que se puede elegir: «No sé», de 5 en 5 hasta una hora y luego
/// en horas hasta 15.
const List<int?> kActualMinutes = [null, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 120, 180, 240, 300, 360, 420, 480, 540, 600, 660, 720, 780, 840, 900];

class _InlineCompletionPanel extends StatefulWidget {
  const _InlineCompletionPanel({super.key, required this.task, required this.onDone});

  final Task task;
  final ValueChanged<FeelingResult?> onDone;

  @override
  State<_InlineCompletionPanel> createState() => _InlineCompletionPanelState();
}

class _InlineCompletionPanelState extends State<_InlineCompletionPanel> {
  int? _minutes;

  @override
  void initState() {
    super.initState();
    // Que la tarjeta quede a la vista y no detrás de la barra.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.maybeOf(context)?.position.ensureVisible(
        context.findRenderObject()!,
        alignment: 0.4,
        duration: AppMotion.duration(context, const Duration(milliseconds: 280)),
        curve: Curves.easeOutCubic,
      );
    });
  }

  String _label(int? minutes) => minutes == null ? 'No sé' : (minutes < 60 ? '$minutes min' : '${minutes ~/ 60} h');

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = widget.task;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 40),
              Expanded(
                child: Text(
                  task.isEvent ? 'Asististe. ¿Cómo te sientes?' : '¡Bien hecho! ¿Cómo te sientes?',
                  key: const ValueKey('feeling-message'),
                  textAlign: TextAlign.center,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 14.5),
                ),
              ),
              IconButton(
                key: const ValueKey('feeling-cancel'),
                tooltip: task.isEvent ? 'No asistí' : 'No la completé',
                visualDensity: VisualDensity.compact,
                onPressed: () => widget.onDone(const FeelingResult.cancel()),
                icon: Icon(Icons.close_rounded, color: moody.textMuted, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (key, feedback, icon, color, text) in const [
                ('feeling-good', TaskEnergyFeedback.good, Icons.sentiment_very_satisfied_rounded, AppColors.leafDeep, 'Con energía'),
                ('feeling-same', TaskEnergyFeedback.normal, Icons.sentiment_neutral_rounded, AppColors.electricBlue, 'Igual'),
                ('feeling-tired', TaskEnergyFeedback.tired, Icons.sentiment_dissatisfied_rounded, AppColors.flame, 'Cansado'),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Material(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        key: ValueKey(key),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => widget.onDone(FeelingResult(feedback, actualMinutes: _minutes)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            children: [
                              Icon(icon, color: color, size: 26),
                              Text(text, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '¿Cuánto te tomó? (opcional)',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 34,
            child: ListView.separated(
              key: const ValueKey('actual-scroll'),
              scrollDirection: Axis.horizontal,
              itemCount: kActualMinutes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final minutes = kActualMinutes[index];
                final selected = _minutes == minutes;
                return ChoiceChip(
                  key: ValueKey('actual-${minutes ?? 'none'}'),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  label: Text(_label(minutes)),
                  selected: selected,
                  onSelected: (_) => setState(() => _minutes = minutes),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Círculo para completar: responde al instante con un rebote y el check.
class CompleteControl extends StatelessWidget {
  const CompleteControl({super.key, required this.done, required this.onTap, this.event = false});

  final bool done;

  /// Los eventos se marcan como asistidos, en azul, para distinguirlos.
  final bool event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 240));
    return Tooltip(
      message: event
          ? (done ? 'Marcar como no asistido' : 'Marcar asistencia')
          : (done ? 'Marcar como pendiente' : 'Completar tarea'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          if (!done) showCompletionBurst(context, details.globalPosition);
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutBack,
            width: done ? 30 : 28,
            height: done ? 30 : 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? (event ? AppColors.electricBlue : AppColors.leaf) : Colors.transparent,
              border: done ? null : Border.all(color: event ? AppColors.electricBlue : moody.textMuted, width: 2),
            ),
            child: AnimatedSwitcher(
              duration: duration,
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
              child: done
                  ? Icon(event ? Icons.event_available_rounded : Icons.check_rounded, key: const ValueKey('done'), color: Colors.white, size: event ? 17 : 20)
                  : const SizedBox(key: ValueKey('empty')),
            ),
          ),
        ),
      ),
    );
  }
}
