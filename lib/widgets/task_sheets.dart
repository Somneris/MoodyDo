// Qué hace: Detalle de una tarea, evento o nota con el mismo aspecto que la barra:
//   título centrado, círculos editables y quién eligió el horario (MoodyDo con su
//   porqué, o la persona con lo que MoodyDo propondría).
// Usado por: screens/flows.dart
// Depende de: algorithm/algorithm_topics.dart, algorithm/plan_advisor.dart,
//   models/task.dart, services/time_format.dart, theme/app_theme.dart,
//   widgets/field_circles.dart, widgets/moody_badge.dart, widgets/plan_cards.dart,
//   widgets/sheets.dart, widgets/task_fields.dart, widgets/ui_kit.dart
// Notas: Con cambios aparecen Guardar y Deshacer cambios; devuelve la acción a
//   flows.dart.
import 'package:flutter/material.dart';

import '../algorithm/algorithm_topics.dart';
import '../algorithm/plan_advisor.dart';
import '../models/task.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'field_circles.dart';
import 'moody_badge.dart';
import 'plan_cards.dart';
import 'sheets.dart';
import 'task_fields.dart';
import 'ui_kit.dart';

enum TaskDetailAction { save, complete, reopen, reschedule, plan, delete }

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
  const TaskDetailPanel({super.key, required this.task, this.now, this.categories = const [], this.justCreated = false, this.better});

  final Task task;
  final DateTime? now;
  final List<String> categories;

  /// Se acaba de crear: se muestra para comprobar que todo quedó bien.
  final bool justCreated;

  /// Si la persona eligió el horario y MoodyDo ve uno claramente mejor.
  final PlanOption? better;

  @override
  State<TaskDetailPanel> createState() => _TaskDetailPanelState();
}

class _TaskDetailPanelState extends State<TaskDetailPanel> {
  late Task _draft = widget.task;
  late final _title = TextEditingController(text: widget.task.title);
  late final _description = TextEditingController(text: widget.task.description ?? '');
  bool _confirmDelete = false;
  bool _durationUnknown = false;
  String? _error;

  /// Vuelve a como estaba al abrir.
  void _undo() => setState(() {
    _draft = widget.task;
    _title.text = widget.task.title;
    _description.text = widget.task.description ?? '';
    _error = null;
  });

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
    final kindColor = task.isNote ? AppColors.amber : (task.isEvent ? AppColors.electricBlue : AppColors.leafDeep);
    final status = switch (task.status) {
      TaskStatus.completed => task.isEvent ? 'Asististe' : 'Completada',
      TaskStatus.notDone => task.isEvent ? 'No asististe' : 'No realizada',
      TaskStatus.cancelled => 'Cancelada',
      // Atrasada es desde el día siguiente; el mismo día, «Sin marcar».
      _ => task.isPastDueAt(widget.now ?? DateTime.now())
          ? 'Atrasada'
          : task.isOverdueAt(widget.now ?? DateTime.now())
          ? 'Sin marcar'
          : null,
    };
    final kindLabel = task.isNote ? 'Nota' : (task.isEvent ? 'Evento' : 'Tarea');
    final idle = !_confirmDelete && !edited;
    return SheetScaffold(
      title: '',
      subtitle: status,
      // Eliminar es un icono en la esquina, junto a la X.
      headerActions: [
        if (!_confirmDelete)
          IconButton(
            key: const ValueKey('detail-delete'),
            tooltip: 'Eliminar',
            onPressed: () => setState(() => _confirmDelete = true),
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
          ),
      ],
      // La acción principal arriba y a todo el ancho; reprogramar debajo.
      verticalActions: idle,
      actions: _confirmDelete
          ? [
              TextButton(onPressed: () => setState(() => _confirmDelete = false), child: const Text('Conservar')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                onPressed: () => Navigator.pop(context, TaskDetailResult(TaskDetailAction.delete, widget.task)),
                child: const Text('Eliminar definitivamente'),
              ),
            ]
          : edited
          // Con cambios: guardarlos o volver a como estaba.
          ? [
              TextButton.icon(
                key: const ValueKey('detail-undo'),
                onPressed: _undo,
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: const Text('Deshacer cambios'),
              ),
              FilledButton(
                key: const ValueKey('detail-save'),
                onPressed: () => _finish(TaskDetailAction.save),
                child: const Text('Guardar'),
              ),
            ]
          : [
              if (task.isNote)
                PrimaryButton(
                  key: const ValueKey('detail-plan'),
                  icon: Icons.auto_awesome_rounded,
                  label: 'Planificar',
                  onPressed: () => _finish(TaskDetailAction.plan),
                )
              else ...[
                if (task.isClosed)
                  FilledButton.icon(
                    key: const ValueKey('detail-reopen'),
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
                if (task.isActive || task.resolution == TaskResolution.notDone)
                  OutlinedButton.icon(
                    key: const ValueKey('detail-reschedule'),
                    onPressed: () => _finish(TaskDetailAction.reschedule),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Reprogramar'),
                  ),
              ],
            ],
      children: [
        if (widget.justCreated)
          Center(
            child: Container(
              key: const ValueKey('detail-created'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: AppSurfaces.tonal(AppColors.leaf, radius: 14, alpha: 0.14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded, color: AppColors.leafDeep, size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _createdSummary(task),
                      style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_confirmDelete)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '¿Eliminar "${widget.task.title}"? Esta acción no se puede deshacer.',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: AppColors.red),
            ),
          ),
        Row(
          key: const ValueKey('detail-kind'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(task.isNote ? Icons.sticky_note_2_rounded : (task.isEvent ? Icons.event_rounded : Icons.check_circle_outline_rounded), size: 15, color: kindColor),
            const SizedBox(width: 4),
            Text(kindLabel, style: AppText.caption.copyWith(color: kindColor, fontWeight: FontWeight.w800, fontSize: 12)),
          ],
        ),
        TextField(
          key: const ValueKey('detail-title'),
          controller: _title,
          onChanged: (_) => setState(() {}),
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.sentences,
          maxLines: null,
          style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: 20),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Título',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            // El lápiz dice que el título se edita; el hueco de la izquierda
            // lo mantiene centrado.
            prefixIcon: const SizedBox(width: 22),
            prefixIconConstraints: const BoxConstraints(minWidth: 22),
            suffixIcon: Icon(Icons.edit_rounded, key: const ValueKey('detail-title-edit'), size: 16, color: moody.textMuted),
            suffixIconConstraints: const BoxConstraints(minWidth: 22),
          ),
        ),
        const SizedBox(height: 10),
        if (!task.isNote || _error != null) ...[
          FieldCircles(
            key: const ValueKey('detail-fields'),
            task: _draft,
            now: widget.now,
            categories: widget.categories,
            durationUnknown: _durationUnknown,
            onDurationUnknown: (value) => setState(() => _durationUnknown = value),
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
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.body.copyWith(color: moody.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Añade una descripción',
            hintStyle: AppText.body.copyWith(color: moody.textMuted, fontStyle: FontStyle.italic),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        if (!task.isNote && task.scheduledStart != null) ...[
          const SizedBox(height: 8),
          _Origin(task: widget.task, better: widget.better, now: widget.now),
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
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
          ),
      ],
    );
  }
}

/// Quién eligió el horario: MoodyDo (con su porqué) o la persona (y, si MoodyDo
/// ve algo claramente mejor, qué propondría y por qué).
class _Origin extends StatelessWidget {
  const _Origin({required this.task, required this.better, required this.now});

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
                    style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 2),
                const MoodyBadge(topic: AlgorithmTopic.origin, compact: true),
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
            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 12),
          ),
        ],
        if (!byAlgorithm && better != null && better!.slot != null) ...[
          const SizedBox(height: 8),
          Text(
            'Si yo lo hubiera elegido, te propondría:',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          TaskPreviewCard(task: task, start: better!.slot!.start, end: better!.slot!.end, today: now, highlight: true, badge: 'MoodyDo'),
          const SizedBox(height: 4),
          Text(
            better!.reason,
            key: const ValueKey('detail-better-reason'),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 12.5),
          ),
        ],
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
  PlanOption? better,
}) => showMoodyDialog<TaskDetailResult>(
  context,
  maxWidth: 480,
  builder: (_) => TaskDetailPanel(task: task, now: now, categories: categories, justCreated: justCreated, better: better),
);
