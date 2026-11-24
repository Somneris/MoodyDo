// Qué hace: 7 · Piezas del detalle: la fila de datos y la vista previa de la
//   actividad.
// Usado por: pantallas/agenda/componentes/fila_de_actividad.dart,
//   pantallas/agenda/componentes/piezas_del_detalle.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/emoji.dart, comun/diseno/escala.dart, comun/diseno/tema.dart,
//   modelos/actividad.dart, pantallas/crear/componentes/campos_y_selectores.dart,
//   servicios/formato_de_hora.dart
import '../../../comun/componentes/emoji.dart';
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';

import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';
import '../../crear/componentes/campos_y_selectores.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';

/// Bandera de prioridad, categoría y carita de satisfacción, en ese orden.
/// Es la misma fila en el Home, el panel de planificación y el detalle.
class TaskMetaRow extends StatelessWidget {
  const TaskMetaRow({super.key, required this.task, this.showCategoryName = true, this.size = 15, this.center = false});

  final Task task;
  final bool showCategoryName;
  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final satisfaction = SatisfactionLevel.of(task);
    final category = task.category;
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        if (task.importance != null) ...[
          Tooltip(
            message: 'Prioridad ${TaskLabels.priority(task.importance).toLowerCase()}',
            child: Icon(Icons.flag_rounded, size: size, color: AppColors.priority(task.importance)),
          ),
          const SizedBox(width: 6),
        ],
        if (category != null) ...[
          Icon(TaskLabels.categoryIcon(category), size: size, color: TaskLabels.categoryColor(category)),
          if (showCategoryName) ...[
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: size - 2.5),
              ),
            ),
          ],
          const SizedBox(width: 6),
        ],
        if (satisfaction != null)
          Tooltip(
            message: satisfaction.label,
            child: MoodyEmoji(satisfaction.icon, size: size + 1, color: satisfaction.color),
          ),
      ],
    );
  }
}

/// Cómo se verá la actividad guardada: tipo, hora, título y su fila de datos.
class TaskPreviewCard extends StatelessWidget {
  const TaskPreviewCard({super.key, required this.task, this.start, this.end, this.highlight = false, this.badge, this.today});

  final Task task;
  final DateTime? start;
  final DateTime? end;

  /// Resaltada (la opción recomendada).
  final bool highlight;
  final String? badge;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = task.isEvent ? AppColors.electricBlue : AppColors.leafDeep;
    final from = start ?? task.scheduledStart;
    final to = end ?? task.scheduledEnd;
    final when = from == null
        ? (task.scheduledDate == null ? 'Sin fecha' : TaskLabels.day(task.scheduledDate!, today: today))
        : '${TaskLabels.day(from, today: today)} · ${TimeFormat.clock(from)}${to != null && task.hasKnownDuration ? '–${TimeFormat.clock(to)}' : ''}';
    return AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: moody.surface,
        borderRadius: BorderRadius.circular(18),
        border: highlight ? Border.all(color: AppColors.leaf, width: 1.6) : null,
        boxShadow: [
          BoxShadow(
            color: (highlight ? AppColors.leaf : Colors.black).withValues(alpha: highlight ? 0.22 : (moody.isDark ? 0.25 : 0.06)),
            blurRadius: highlight ? 18 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(width: 4, height: 40, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(task.isEvent ? Icons.event_rounded : Icons.check_circle_outline_rounded, size: 13, color: color),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        when,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9), fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.leaf.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                        child: Text(badge!, style: AppText.caption.copyWith(color: AppColors.leafDeep, fontSize: context.px(6.9), fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  task.title.isEmpty ? 'Nueva actividad' : task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                TaskMetaRow(task: task),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
