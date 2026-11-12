// Qué hace: Panel de detalles de una tarea, evento o nota: se edita en el sitio y
//   ofrece completar, reprogramar, planificar o eliminar.
// Usado por: screens/flows.dart
// Depende de: models/task.dart, services/time_format.dart, theme/app_theme.dart,
//   widgets/sheets.dart, widgets/task_fields.dart, widgets/ui_kit.dart
// Notas: No guarda nada; devuelve la acción a flows.dart.
import 'package:flutter/material.dart';

import '../models/task.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'sheets.dart';
import 'task_fields.dart';
import 'ui_kit.dart';

enum TaskDetailAction { save, complete, reopen, reschedule, plan, delete, goHome, goCalendar }

/// Resultado del panel de detalles: la acción y la tarea con las ediciones.
class TaskDetailResult {
  const TaskDetailResult(this.action, this.task, {this.edited = false});

  final TaskDetailAction action;
  final Task task;

  /// La tarea cambió respecto de la original (hay que guardarla).
  final bool edited;
}

/// Panel compacto y centrado para ver y editar una tarea o evento.
///
/// Todos los campos se editan en el mismo panel; los opcionales sin valor se
/// muestran en gris. Nada se guarda hasta pulsar "Guardar" (o una acción que
/// guarda primero las ediciones).
class TaskDetailPanel extends StatefulWidget {
  const TaskDetailPanel({super.key, required this.task, this.now, this.categories = const [], this.justCreated = false});

  final Task task;
  final DateTime? now;
  final List<String> categories;

  /// Se acaba de crear: se muestra para comprobar que todo quedó bien, con
  /// accesos al Home y al Calendario.
  final bool justCreated;

  @override
  State<TaskDetailPanel> createState() => _TaskDetailPanelState();
}

class _TaskDetailPanelState extends State<TaskDetailPanel> {
  late Task _draft = widget.task;
  late final _title = TextEditingController(text: widget.task.title);
  late final _description = TextEditingController(text: widget.task.description ?? '');
  bool _confirmDelete = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Task get _current {
    final description = _description.text.trim();
    return _draft.copyWith(
      title: _title.text.trim(),
      description: description.isEmpty ? null : description,
      clearDescription: description.isEmpty,
    );
  }

  /// Grupo de controles del dato que falta para planificar.
  FieldGroup? _missingGroup(Task task) {
    if (task.category == null) return FieldGroup.category;
    if (task.importance == null) return FieldGroup.priority;
    if (task.satisfaction == null) return FieldGroup.satisfaction;
    return FieldGroup.time;
  }

  bool get _edited => _current.toJson().toString() != widget.task.toJson().toString();

  /// Qué quedó registrado, en una línea.
  String _createdSummary(Task task) {
    if (task.isNote) return 'Nota guardada.';
    final start = task.scheduledStart;
    if (start != null) return 'Quedó para ${TaskLabels.day(start, today: widget.now).toLowerCase()} a las ${TimeFormat.clock(start)}.';
    if (task.scheduledDate != null) return 'Quedó para ${TaskLabels.day(task.scheduledDate!, today: widget.now).toLowerCase()}, sin hora.';
    return 'Quedó en pendientes, sin fecha.';
  }

  void _finish(TaskDetailAction action) {
    final task = _current;
    if (action == TaskDetailAction.plan || action == TaskDetailAction.reschedule) {
      final missing = task.copyWith(isNote: false).validateForPlanning();
      if (missing != null) {
        setState(() => _error = missing);
        return;
      }
    }
    final invalid = task.validate();
    if (invalid != null && (_edited || action == TaskDetailAction.save) && action != TaskDetailAction.delete) {
      setState(() => _error = invalid);
      return;
    }
    Navigator.pop(context, TaskDetailResult(action, task, edited: _edited));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = _current;
    final edited = _edited;
    return SheetScaffold(
      title: task.isNote ? 'Nota' : (task.isEvent ? 'Evento' : 'Tarea'),
      subtitle: switch (task.status) {
        TaskStatus.completed => task.isEvent ? 'Asististe' : 'Completada',
        TaskStatus.notDone => task.isEvent ? 'No asististe' : 'No realizada',
        TaskStatus.cancelled => 'Cancelada',
        _ => task.isOverdueAt(widget.now ?? DateTime.now()) ? 'Atrasada' : null,
      },
      actions: widget.justCreated && !_confirmDelete && !edited
          ? [
              TextButton.icon(
                key: const ValueKey('detail-go-calendar'),
                onPressed: () => _finish(TaskDetailAction.goCalendar),
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: const Text('Ver en calendario'),
              ),
              FilledButton.icon(
                key: const ValueKey('detail-go-home'),
                onPressed: () => _finish(TaskDetailAction.goHome),
                icon: const Icon(Icons.home_rounded, size: 18),
                label: const Text('Ir al inicio'),
              ),
            ]
          : _confirmDelete
          ? [
              TextButton(onPressed: () => setState(() => _confirmDelete = false), child: const Text('Conservar')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                onPressed: () => Navigator.pop(context, TaskDetailResult(TaskDetailAction.delete, widget.task)),
                child: const Text('Eliminar definitivamente'),
              ),
            ]
          : [
              IconButton(
                tooltip: 'Eliminar',
                onPressed: () => setState(() => _confirmDelete = true),
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
              ),
              if (task.isNote)
                PrimaryButton(
                  key: const ValueKey('detail-plan'),
                  icon: Icons.auto_awesome_rounded,
                  label: 'Planificar',
                  onPressed: () => _finish(TaskDetailAction.plan),
                )
              else ...[
                if (task.isActive || task.resolution == TaskResolution.notDone)
                  OutlinedButton.icon(
                    key: const ValueKey('detail-reschedule'),
                    onPressed: () => _finish(TaskDetailAction.reschedule),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Reprogramar'),
                  ),
                if (edited)
                  FilledButton(
                    key: const ValueKey('detail-save'),
                    onPressed: () => _finish(TaskDetailAction.save),
                    child: const Text('Guardar'),
                  )
                else if (task.isClosed)
                  FilledButton.icon(
                    onPressed: () => _finish(TaskDetailAction.reopen),
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('Reabrir'),
                  )
                else
                  PrimaryButton.green(
                    key: const ValueKey('detail-complete'),
                    icon: task.isEvent ? Icons.event_available_rounded : Icons.check_rounded,
                    label: task.isEvent ? 'Asistí' : 'Completar',
                    onPressed: () => _finish(TaskDetailAction.complete),
                  ),
              ],
            ],
      children: [
        if (widget.justCreated)
          Container(
            key: const ValueKey('detail-created'),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: AppSurfaces.tonal(AppColors.leaf, radius: 14, alpha: 0.12),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AppColors.leafDeep, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _createdSummary(task),
                    style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        if (_confirmDelete)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '¿Eliminar "${widget.task.title}"? Esta acción no se puede deshacer.',
              style: AppText.body.copyWith(color: AppColors.red),
            ),
          ),
        TextField(
          key: const ValueKey('detail-title'),
          controller: _title,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 18),
          decoration: const InputDecoration(isDense: true, hintText: 'Título'),
        ),
        const SizedBox(height: 10),
        if (!task.isNote || _error != null) ...[
          TaskFieldsEditor(
            task: _draft,
            now: widget.now,
            categories: widget.categories,
            missing: _error == null ? const {} : {?_missingGroup(task)},
            onChanged: (field, updated) => setState(() {
              _draft = applyTaskField(_draft, updated, field);
              if (field == TaskField.time) _draft = applyTaskField(_draft, updated, TaskField.date);
              _error = null;
            }),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _description,
          onChanged: (_) => setState(() {}),
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.body.copyWith(color: moody.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Sin descripción',
            hintStyle: AppText.body.copyWith(color: moody.textMuted, fontStyle: FontStyle.italic),
          ),
        ),
        if (task.aiReason != null && task.aiReason!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: AppSurfaces.tonal(AppColors.cyan, radius: 14, alpha: 0.1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome_rounded, size: 16, color: AppColors.cyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(task.aiReason!, style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 13)),
                ),
              ],
            ),
          ),
        ],
        if (task.energyFeedback != null || task.lastAttemptOutcome != null) ...[
          const SizedBox(height: 8),
          Text(
            [
              if (task.lastAttemptOutcome != null)
                switch (task.lastAttemptOutcome!) {
                  TaskAttemptOutcome.completed => task.isEvent ? 'Asististe' : 'Completada',
                  TaskAttemptOutcome.postponed => 'Pospuesta',
                  TaskAttemptOutcome.interrupted => 'Interrumpida',
                },
              if (task.energyFeedback != null) 'energía: ${TaskLabels.feedback(task.energyFeedback!).toLowerCase()}',
              if (task.actualDurationMinutes != null) '${task.actualDurationMinutes} min reales',
              if (task.actualSatisfaction != null) 'satisfacción ${task.actualSatisfaction}/5',
            ].join(' · '),
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: AppText.caption.copyWith(color: AppColors.red)),
          ),
      ],
    );
  }
}

Future<TaskDetailResult?> showTaskDetail(
  BuildContext context,
  Task task, {
  DateTime? now,
  List<String> categories = const [],
  bool justCreated = false,
}) => showMoodyDialog<TaskDetailResult>(
  context,
  maxWidth: 480,
  builder: (_) => TaskDetailPanel(task: task, now: now, categories: categories, justCreated: justCreated),
);
