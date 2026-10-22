import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import 'input_details.dart';
import 'sheets.dart';
import 'ui_kit.dart';

enum TaskDetailAction { complete, reopen, edit, reschedule, delete }

/// Detalle de una tarea con sus acciones principales.
class TaskDetailSheet extends StatefulWidget {
  const TaskDetailSheet({super.key, required this.task});

  final Task task;

  @override
  State<TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<TaskDetailSheet> {
  bool _confirmDelete = false;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = widget.task;
    final start = task.scheduledStart;
    Widget row(IconData icon, String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color ?? moody.textSecondary),
          const SizedBox(width: 12),
          Text(label, style: AppText.body.copyWith(color: moody.textSecondary)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppText.body.copyWith(color: moody.textPrimary),
            ),
          ),
        ],
      ),
    );

    return SheetScaffold(
      title: task.title,
      subtitle: task.type == TaskType.event ? 'Evento' : 'Tarea',
      actions: _confirmDelete
          ? [
              TextButton(
                onPressed: () => setState(() => _confirmDelete = false),
                child: const Text('Conservar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                onPressed: () => Navigator.pop(context, TaskDetailAction.delete),
                child: const Text('Eliminar definitivamente'),
              ),
            ]
          : [
              IconButton(
                tooltip: 'Eliminar',
                onPressed: () => setState(() => _confirmDelete = true),
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, TaskDetailAction.edit),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Editar'),
              ),
              if (!task.isCompleted)
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context, TaskDetailAction.reschedule),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Buscar horario'),
                ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  task.isCompleted ? TaskDetailAction.reopen : TaskDetailAction.complete,
                ),
                icon: Icon(task.isCompleted ? Icons.undo_rounded : Icons.check_rounded, size: 18),
                label: Text(task.isCompleted ? 'Reabrir' : 'Completar'),
              ),
            ],
      children: [
        if (_confirmDelete)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '¿Eliminar esta tarea? Esta acción no se puede deshacer.',
              style: AppText.body.copyWith(color: AppColors.red),
            ),
          ),
        if (task.description != null && task.description!.trim().isNotEmpty) ...[
          Text(task.description!, style: AppText.body.copyWith(color: moody.textPrimary)),
          const SizedBox(height: 8),
        ],
        row(Icons.event_rounded, 'Fecha', start == null
            ? (task.scheduledDate == null ? 'Sin fecha' : TaskLabels.day(task.scheduledDate!))
            : TaskLabels.day(start)),
        row(Icons.schedule_rounded, 'Horario', TaskLabels.range(task)),
        row(Icons.timelapse_rounded, 'Duración estimada',
            task.durationMinutes == null ? '—' : '${task.durationMinutes} min'),
        if (task.deadline != null)
          row(Icons.hourglass_bottom_rounded, 'Fecha límite',
              '${TaskLabels.day(task.deadline!)} · ${TaskLabels.time(task.deadline!)}',
              color: AppColors.amber),
        row(Icons.flag_rounded, 'Prioridad', TaskLabels.priority(task.importance),
            color: AppColors.priority(task.importance)),
        if (task.category != null) row(Icons.label_rounded, 'Categoría', task.category!),
        if (task.mood != null)
          row(TaskLabels.moodIcon(task.mood), 'Ánimo', TaskLabels.mood(task.mood!)),
        if (task.satisfaction != null)
          row(Icons.star_rounded, 'Satisfacción esperada', '${task.satisfaction}/5',
              color: AppColors.amber),
        row(task.isFixed ? Icons.lock_rounded : Icons.lock_open_rounded, 'Tipo de horario',
            task.isFixed ? 'Fijo' : 'Reprogramable',
            color: task.isFixed ? AppColors.red : AppColors.leaf),
        if (task.aiReason != null && task.aiReason!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: AppSurfaces.tonal(AppColors.cyan, radius: 14, alpha: 0.1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.cyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    task.aiReason!,
                    style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 13.5),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (task.energyFeedback != null || task.lastAttemptOutcome != null) ...[
          const SizedBox(height: 12),
          Text('Último registro', style: AppText.caption.copyWith(color: moody.textSecondary)),
          if (task.lastAttemptOutcome != null)
            row(Icons.history_rounded, 'Resultado', switch (task.lastAttemptOutcome!) {
              TaskAttemptOutcome.completed => 'Completada',
              TaskAttemptOutcome.postponed => 'Pospuesta',
              TaskAttemptOutcome.interrupted => 'Interrumpida',
            }),
          if (task.energyFeedback != null)
            row(TaskLabels.feedbackIcon(task.energyFeedback!), 'Energía',
                TaskLabels.feedback(task.energyFeedback!)),
          if (task.actualDurationMinutes != null)
            row(Icons.timer_rounded, 'Duración real', '${task.actualDurationMinutes} min'),
          if (task.actualSatisfaction != null)
            row(Icons.star_rounded, 'Satisfacción real', '${task.actualSatisfaction}/5'),
        ],
      ],
    );
  }
}

/// Edición completa de una tarea existente.
class TaskEditSheet extends StatefulWidget {
  const TaskEditSheet({super.key, required this.task});

  final Task task;

  @override
  State<TaskEditSheet> createState() => _TaskEditSheetState();
}

class _TaskEditSheetState extends State<TaskEditSheet> {
  late final _title = TextEditingController(text: widget.task.title);
  late final _description = TextEditingController(text: widget.task.description ?? '');
  late Task _draft = widget.task;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _update(Task Function(Task) change) => setState(() => _draft = change(_draft));

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget scale({
      required String label,
      required int? value,
      required ValueChanged<int?> onChanged,
      required IconData icon,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.caption.copyWith(color: moody.textSecondary)),
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                tooltip: '$label $i de 5',
                visualDensity: VisualDensity.compact,
                onPressed: () => onChanged(value == i ? null : i),
                icon: Icon(
                  icon,
                  size: 24,
                  color: (value ?? 0) >= i ? AppColors.amber : moody.textMuted.withValues(alpha: 0.5),
                ),
              ),
          ],
        ),
      ],
    );

    return SheetScaffold(
      title: 'Editar',
      icon: Icons.edit_rounded,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _title.text.trim().isEmpty
              ? null
              : () {
                  final description = _description.text.trim();
                  Navigator.pop(
                    context,
                    _draft.copyWith(
                      title: _title.text.trim(),
                      description: description.isEmpty ? null : description,
                      clearDescription: description.isEmpty,
                    ),
                  );
                },
          child: const Text('Guardar cambios'),
        ),
      ],
      children: [
        SegmentedButton<TaskType>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: TaskType.task, label: Text('Tarea'), icon: Icon(Icons.check_box_rounded)),
            ButtonSegment(value: TaskType.event, label: Text('Evento'), icon: Icon(Icons.calendar_month_rounded)),
          ],
          selected: {_draft.type},
          onSelectionChanged: (value) => _update((t) => t.copyWith(type: value.first)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _title,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Título'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _description,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
        ),
        const SizedBox(height: 12),
        InputDetails(
          date: _draft.scheduledDate,
          hour: _draft.scheduledHour,
          minute: _draft.scheduledMinute,
          category: _draft.category,
          priority: _draft.importance,
          mood: _draft.mood,
          durationMinutes: _draft.durationMinutes,
          flexibility: _draft.schedulingFlexibility,
          onDateSelected: (date) => _update((t) => t.copyWith(scheduledDate: date)),
          onTimeSelected: (time) => _update(
            (t) => t.copyWith(
              scheduledDate: t.scheduledDate ?? DateTime.now(),
              scheduledHour: time.hour,
              scheduledMinute: time.minute,
            ),
          ),
          onDateRemoved: () => _update((t) => t.copyWith(clearScheduledDate: true)),
          onTimeRemoved: () => _update(
            (t) => t.copyWith(clearScheduledHour: true, clearScheduledMinute: true),
          ),
          onCategorySelected: (value) => _update((t) => t.copyWith(category: value)),
          onPrioritySelected: (value) => _update((t) => t.copyWith(importance: value)),
          onMoodSelected: (value) => _update((t) => t.copyWith(mood: value)),
          onDurationSelected: (value) => _update((t) => t.copyWith(durationMinutes: value)),
          onDurationRemoved: () => _update((t) => t.copyWith(clearDurationMinutes: true)),
          onFlexibilitySelected: (value) =>
              _update((t) => t.copyWith(schedulingFlexibility: value)),
        ),
        const SizedBox(height: 12),
        scale(
          label: 'Satisfacción esperada',
          value: _draft.satisfaction,
          icon: Icons.star_rounded,
          onChanged: (value) => _update(
            (t) => value == null ? _withoutSatisfaction(t) : t.copyWith(satisfaction: value),
          ),
        ),
        scale(
          label: 'Complejidad',
          value: _draft.complexity,
          icon: Icons.bolt_rounded,
          onChanged: (value) => _update(
            (t) => value == null ? _withoutComplexity(t) : t.copyWith(complexity: value),
          ),
        ),
      ],
    );
  }

  static Task _withoutSatisfaction(Task t) =>
      Task.fromJson({...t.toJson(), 'satisfaction': null});

  static Task _withoutComplexity(Task t) =>
      Task.fromJson({...t.toJson(), 'complexity': null});
}
