import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

class InputPreview extends StatelessWidget {
  const InputPreview({
    super.key,
    required this.task,
    required this.onRemoveDate,
    required this.onRemoveTime,
    required this.onRemoveCategory,
    required this.onRemovePriority,
    required this.onRemoveMood,
    required this.onRemoveDuration,
    required this.onRemoveFlexibility,
  });

  final Task task;
  final VoidCallback onRemoveDate;
  final VoidCallback onRemoveTime;
  final VoidCallback onRemoveCategory;
  final VoidCallback onRemovePriority;
  final VoidCallback onRemoveMood;
  final VoidCallback onRemoveDuration;
  final VoidCallback onRemoveFlexibility;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    final date = task.scheduledDate;
    final hasTime = task.scheduledHour != null;
    if (date != null && hasTime) {
      chips.add(
        _ScheduleChip(
          label:
              '${_formatDate(date)} · '
              '${_formatTime(task.scheduledHour!, task.scheduledMinute ?? 0)}',
          onRemoveDate: onRemoveDate,
          onRemoveTime: onRemoveTime,
        ),
      );
    } else if (date != null) {
      chips.add(
        _PreviewChip(
          label: _formatDate(date),
          color: AppColors.cyan,
          removeTooltip: 'Quitar fecha',
          onRemove: onRemoveDate,
        ),
      );
    }
    if (hasTime && date == null) {
      chips.add(
        _PreviewChip(
          label: _formatTime(task.scheduledHour!, task.scheduledMinute ?? 0),
          color: AppColors.cyan,
          removeTooltip: 'Quitar hora',
          onRemove: onRemoveTime,
        ),
      );
    }
    if (task.category != null) {
      chips.add(
        _PreviewChip(
          label: task.category!,
          color: AppColors.cyan,
          removeTooltip: 'Quitar categoría',
          onRemove: onRemoveCategory,
        ),
      );
    }
    if (task.durationMinutes != null) {
      chips.add(
        _PreviewChip(
          label: '${task.durationMinutes} min',
          color: AppColors.greenDeep,
          icon: Icons.hourglass_bottom_rounded,
          removeTooltip: 'Quitar duración',
          onRemove: onRemoveDuration,
        ),
      );
    }
    final priority = switch (task.importance) {
      3 => 'Alta',
      2 => 'Media',
      1 => 'Baja',
      _ => null,
    };
    if (priority != null) {
      chips.add(
        _PreviewChip(
          label: priority,
          color: switch (task.importance) {
            3 => AppColors.priorityRed,
            2 => AppColors.priorityOrange,
            _ => AppColors.priorityLow,
          },
          icon: Icons.flag_rounded,
          removeTooltip: 'Quitar prioridad',
          onRemove: onRemovePriority,
        ),
      );
    }
    if (task.mood != null) {
      chips.add(
        _PreviewChip(
          label: _moodLabel(task.mood!),
          color: AppColors.moodFun,
          removeTooltip: 'Quitar ánimo',
          onRemove: onRemoveMood,
        ),
      );
    }
    final flexibility = task.schedulingFlexibility;
    chips.add(
      _PreviewChip(
        label: flexibility == TaskSchedulingFlexibility.fixed ? 'Fija' : 'Reprogramable',
        color: flexibility == TaskSchedulingFlexibility.fixed ? AppColors.priorityRed : AppColors.greenDeep,
        icon: flexibility == TaskSchedulingFlexibility.fixed ? Icons.lock_rounded : Icons.lock_open_rounded,
        removeTooltip: 'Quitar flexibilidad',
        onRemove: onRemoveFlexibility,
      ),
    );

    return Container(
      decoration: AppSurfaces.raised(context, radius: 18, depth: 3, outlined: true),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                task.type == TaskType.task
                    ? Icons.check_box_rounded
                    : Icons.calendar_month_rounded,
                color: AppColors.cyan,
                size: 20,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  task.title,
                  style: AppText.cardTitle.copyWith(color: context.moody.textPrimary),
                  textAlign: TextAlign.left,
                ),
              ),
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 7, runSpacing: 6, children: chips),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final today = DateTime.now();
    final day = DateTime(date.year, date.month, date.day);
    final difference = day
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
    final weekday = weekdays[date.weekday - 1];
    if (difference.abs() <= 7) return weekday;

    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final month = months[date.month - 1];
    final year = date.year == today.year ? '' : ' ${date.year}';
    return '$weekday · ${date.day} $month$year';
  }

  String _formatTime(int hour, int minute) {
    final period = hour < 12 ? 'a.m.' : 'p.m.';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    final minutes = minute == 0 ? '' : ':${minute.toString().padLeft(2, '0')}';
    return '$hour12$minutes $period';
  }

  String _moodLabel(Mood mood) => switch (mood) {
    Mood.happy => 'Feliz',
    Mood.neutral => 'Meh',
    Mood.stressed => 'Molesto',
    Mood.fun => 'Divertido',
    Mood.tired => 'Cansado',
  };
}

class _PreviewChip extends StatelessWidget {
  const _PreviewChip({
    required this.label,
    required this.color,
    required this.removeTooltip,
    required this.onRemove,
    this.icon,
  });

  final String label;
  final Color color;
  final String removeTooltip;
  final VoidCallback onRemove;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 3, top: 3, bottom: 3),
      decoration: BoxDecoration(
        color: Color.lerp(Theme.of(context).colorScheme.surface, color, 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Tooltip(
            message: removeTooltip,
            child: InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(Icons.close_rounded, size: 13, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleChip extends StatelessWidget {
  const _ScheduleChip({
    required this.label,
    required this.onRemoveDate,
    required this.onRemoveTime,
  });

  final String label;
  final VoidCallback onRemoveDate;
  final VoidCallback onRemoveTime;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 3, top: 3, bottom: 3),
      decoration: BoxDecoration(
        color: ColorScheme.of(context).primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.cyan,
            ),
          ),
          _removeButton('Quitar fecha', onRemoveDate),
          _removeButton('Quitar hora', onRemoveTime),
        ],
      ),
    );
  }

  Widget _removeButton(String tooltip, VoidCallback onTap) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: const Padding(
        padding: EdgeInsets.all(3),
        child: Icon(Icons.close_rounded, size: 13, color: AppColors.cyan),
      ),
    ),
  );
}
