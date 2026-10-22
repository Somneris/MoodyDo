import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

/// Tarjeta base de MoodyDo: superficie sólida con sombra plana y, si es
/// interactiva, un leve hundimiento al presionarla.
class MoodyCard extends StatelessWidget {
  const MoodyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.depth = 4,
    this.color,
    this.onTap,
    this.outlined = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double depth;
  final Color? color;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: AppSurfaces.raised(
        context,
        radius: radius,
        depth: depth,
        color: color,
        outlined: outlined,
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Pressable(
      onTap: onTap!,
      borderRadius: BorderRadius.circular(radius),
      child: card,
    );
  }
}

/// Envuelve un hijo con respuesta de presión: escala sutil y "ripple" sin
/// color de fondo, para mantener el lenguaje plano.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _down ? 0.975 : 1,
        duration: AppMotion.duration(context, const Duration(milliseconds: 120)),
        curve: Curves.easeOut,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (value) => setState(() => _down = value),
            borderRadius: widget.borderRadius,
            splashColor: AppColors.cyan.withValues(alpha: 0.08),
            highlightColor: Colors.transparent,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Chip tonal con texto, por ejemplo la categoría de una tarea.
class TonalChip extends StatelessWidget {
  const TonalChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 9 : 12,
        vertical: dense ? 3 : 5,
      ),
      decoration: AppSurfaces.tonal(color, alpha: context.moody.isDark ? 0.18 : 0.14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(
                color: context.moody.isDark
                    ? Color.lerp(color, Colors.white, 0.35)
                    : Color.lerp(color, Colors.black, 0.25),
                fontSize: dense ? 11.5 : 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Título de sección con acción opcional ("Ver todas").
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppText.sectionTitle.copyWith(color: context.moody.textPrimary),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.blue,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              visualDensity: VisualDensity.compact,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(actionLabel!),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
      ],
    );
  }
}

/// Estado vacío, de error o informativo con icono y acción opcional.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.color = AppColors.cyan,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBubble(icon: icon, color: color, size: 48),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.cardTitle.copyWith(color: moody.textPrimary),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: moody.textSecondary),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Icono dentro de un círculo tonal.
class IconBubble extends StatelessWidget {
  const IconBubble({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
    this.solid = false,
  });

  final IconData icon;
  final Color color;
  final double size;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: solid ? color : color.withValues(alpha: 0.18),
        boxShadow: solid
            ? [
                BoxShadow(
                  color: Color.lerp(color, Colors.black, 0.45)!,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Icon(icon, size: size * 0.5, color: solid ? Colors.white : color),
    );
  }
}

/// Etiquetas e iconos compartidos para los enums del modelo.
class TaskLabels {
  TaskLabels._();

  static String priority(int? importance) => switch (importance) {
    3 => 'Alta',
    2 => 'Media',
    1 => 'Baja',
    _ => 'Sin prioridad',
  };

  static String mood(Mood mood) => switch (mood) {
    Mood.happy => 'Feliz',
    Mood.neutral => 'Meh',
    Mood.stressed => 'Molesto',
    Mood.fun => 'Divertido',
    Mood.tired => 'Cansado',
  };

  static IconData moodIcon(Mood? mood) => switch (mood) {
    Mood.happy => Icons.sentiment_satisfied_alt_rounded,
    Mood.fun => Icons.sentiment_very_satisfied_rounded,
    Mood.neutral || null => Icons.sentiment_neutral_rounded,
    Mood.tired => Icons.sentiment_dissatisfied_rounded,
    Mood.stressed => Icons.sentiment_very_dissatisfied_rounded,
  };

  static Color moodColor(Mood? mood) => switch (mood) {
    Mood.happy || Mood.fun => AppColors.leaf,
    Mood.neutral || null => AppColors.moodNeutral,
    Mood.tired => AppColors.amber,
    Mood.stressed => AppColors.red,
  };

  static String feedback(TaskEnergyFeedback feedback) => switch (feedback) {
    TaskEnergyFeedback.good => 'Bien',
    TaskEnergyFeedback.normal => 'Normal',
    TaskEnergyFeedback.tired => 'Cansado',
    TaskEnergyFeedback.bad => 'Mal',
  };

  static IconData feedbackIcon(TaskEnergyFeedback feedback) => switch (feedback) {
    TaskEnergyFeedback.good => Icons.sentiment_very_satisfied_rounded,
    TaskEnergyFeedback.normal => Icons.sentiment_satisfied_rounded,
    TaskEnergyFeedback.tired => Icons.sentiment_dissatisfied_rounded,
    TaskEnergyFeedback.bad => Icons.sentiment_very_dissatisfied_rounded,
  };

  static Color categoryColor(String? category) {
    final key = category?.trim().toLowerCase() ?? '';
    if (key.contains('trab')) return AppColors.amber;
    if (key.contains('estud') || key.contains('univ')) return AppColors.blue;
    if (key.contains('casa') || key.contains('hogar')) return const Color(0xFF9AA9C2);
    if (key.contains('person') || key.contains('salud')) return AppColors.leaf;
    return AppColors.cyan;
  }

  static String time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  static const weekdaysShort = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  static const months = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio',
    'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];

  static String day(DateTime value, {DateTime? today}) {
    final now = today ?? DateTime.now();
    final d = DateTime(value.year, value.month, value.day);
    final t = DateTime(now.year, now.month, now.day);
    final diff = d.difference(t).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Mañana';
    if (diff == -1) return 'Ayer';
    return '${weekdaysShort[value.weekday - 1]} ${value.day} ${months[value.month - 1].substring(0, 3)}';
  }

  static String range(Task task) {
    final start = task.scheduledStart;
    if (start == null) return 'Sin hora';
    return '${time(start)} – ${time(task.scheduledEnd!)}';
  }
}
