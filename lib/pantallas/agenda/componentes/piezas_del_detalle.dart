// Qué hace: 7 · Piezas del detalle: el botón y quién eligió el horario.
// Usado por: pantallas/agenda/pantallas/detalle_de_actividad.dart
// Depende de: algoritmo/recomendar_al_planificar.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, modelos/actividad.dart,
//   pantallas/agenda/componentes/datos_de_actividad.dart
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import '../../../algoritmo/recomendar_al_planificar.dart';
import '../../../modelos/actividad.dart';
import '../../../comun/diseno/tema.dart';
import 'datos_de_actividad.dart';

/// Un botón de la hoja: principal (verde) o secundario.
class SheetButton extends StatelessWidget {
  const SheetButton({super.key, required this.label, required this.onTap, this.solid = false, this.color});

  final String label;
  final VoidCallback onTap;
  final bool solid;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    // Verde tranquilo: se ve cuál es el principal sin robarle la vista al título.
    final background = color ?? (solid ? (moody.isDark ? const Color(0xFF155E45) : const Color(0xFF1C8F66)) : moody.surfaceSunken);
    final foreground = color != null || solid ? Colors.white : moody.textPrimary;
    return Material(
      color: background,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Text(label, textAlign: TextAlign.center, style: AppText.pill.copyWith(color: foreground, fontSize: context.px(9.8))),
        ),
      ),
    );
  }
}

/// Quién eligió el horario: MoodyDo (con su porqué) o la persona (y, si MoodyDo
/// ve algo claramente mejor, qué propondría y por qué).
class ScheduleOrigin extends StatelessWidget {
  const ScheduleOrigin({super.key, required this.task, required this.better, required this.now});

  final Task task;
  final PlanOption? better;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final byAlgorithm = task.generatedByAlgorithm;
    final reason = task.aiReason?.trim();
    final color = byAlgorithm ? AppColors.leafDeep : AppColors.electricBlue;
    return Column(
      key: const ValueKey('detail-origin'),
      children: [
        // Un indicador pequeño: quién eligió el horario.
        Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 3, 4, 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(999)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(byAlgorithm ? Icons.eco_rounded : Icons.person_rounded, size: 14, color: color),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    byAlgorithm ? 'Lo recomendó MoodyDo' : 'Lo elegiste tú',
                    style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w700, fontSize: context.px(7.9)),
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
        if (byAlgorithm && reason != null && reason.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            reason,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(7.9)),
          ),
        ],
        if (!byAlgorithm && better != null && better!.slot != null) ...[
          const SizedBox(height: 8),
          Text(
            'Si yo lo hubiera elegido, te propondría:',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(8.2)),
          ),
          const SizedBox(height: 6),
          TaskPreviewCard(task: task, start: better!.slot!.start, end: better!.slot!.end, today: now, highlight: true, badge: 'MoodyDo'),
          const SizedBox(height: 4),
          Text(
            better!.reason,
            key: const ValueKey('detail-better-reason'),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: context.px(8.2)),
          ),
        ],
      ],
    );
  }
}
