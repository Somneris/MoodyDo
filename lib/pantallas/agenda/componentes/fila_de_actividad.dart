// Qué hace: 7 · Una actividad en una lista, con su hora y el círculo para
//   completar.
// Usado por: pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/estallido_al_completar.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, modelos/actividad.dart,
//   pantallas/agenda/componentes/datos_de_actividad.dart
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';

import '../../../modelos/actividad.dart';
import '../../../comun/diseno/estallido_al_completar.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import 'datos_de_actividad.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';

class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.onOpen,
    required this.onToggleComplete,
    this.showDay = false,
    this.hideTime = false,
    this.footer,
    this.boxed = false,
    this.whenText,
  });

  /// En lugar de la hora: cada cuánto se repite (la lista de rutinas).
  final String? whenText;

  /// Dentro de un recuadro: sin sombra, sobre el fondo.
  final bool boxed;

  /// Una línea más debajo (por ejemplo, de dónde se movió).
  final Widget? footer;

  final Task task;
  final VoidCallback onOpen;
  final VoidCallback onToggleComplete;

  /// Muestra el día, para las listas que mezclan fechas.
  final bool showDay;

  /// Oculta la hora cuando ya se ve al lado, como en la línea de tiempo.
  final bool hideTime;

  String _when() {
    final start = task.scheduledStart;
    if (task.isNote) return 'Nota';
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
    final when = whenText ?? _when();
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
                // El título es lo más destacado; debajo, una sola fila.
                Text.rich(
                  TextSpan(
                    text: task.title,
                    children: [
                      if (task.routineId != null || whenText != null)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.repeat_rounded, size: 14, color: Color(0xFF17A2B8), semanticLabel: 'Rutina')),
                        ),
                      if (task.generatedByAlgorithm)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: 5),
                            child: Tooltip(
                              message: 'Horario recomendado por MoodyDo',
                              child: Icon(Icons.eco_rounded, size: 14, color: AppColors.leaf),
                            ),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(
                    fontSize: context.px(11),
                    fontWeight: FontWeight.w900,
                    color: done ? moody.textMuted : moody.textPrimary,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: moody.textMuted,
                  ),
                ),
                const SizedBox(height: 5),
                // Si no cabe en una línea, baja a la siguiente: la hora nunca se corta.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (when.isNotEmpty) _TimeChip(key: ValueKey('task-when-${task.id}'), text: when, done: done, event: task.isEvent, note: task.isNote),
                    // Solo iconos: bandera, categoría y carita.
                    TaskMetaRow(task: task, size: 15, showCategoryName: false),
                    if (extra.isNotEmpty)
                      Text(extra, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.6))),
                  ],
                ),
                if (footer != null) ...[const SizedBox(height: 4), footer!],
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (!task.isNote && whenText == null) CompleteControl(done: done, event: task.isEvent, onTap: onToggleComplete),
        ],
      );
    return MoodyCard(
      key: ValueKey('task-${task.id}'),
      radius: 16,
      depth: boxed ? 0 : 2,
      color: boxed ? (moody.isDark ? Colors.white.withValues(alpha: .045) : MoodySurface.background(context)) : null,
      padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
      onTap: onOpen,
      child: row,
    );
  }
}

/// La hora, tranquila: lo que resalta es el título.
class _TimeChip extends StatelessWidget {
  const _TimeChip({super.key, required this.text, required this.done, required this.event, this.note = false});

  final bool note;

  final String text;
  final bool done;
  final bool event;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = done ? moody.textMuted : (note ? const Color(0xFF8660EE) : event ? AppColors.electricBlue : AppColors.leafDeep);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(note ? Icons.sticky_note_2_rounded : Icons.schedule_rounded, size: 12, color: color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: done ? moody.textMuted : moody.textSecondary, fontSize: context.px(8), fontWeight: FontWeight.w500),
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
