// Qué hace: 7 · Detalle de una actividad (AG7, AG7b): la hoja con tipo, hora,
//   variables y acciones.
// Usado por: comun/navegacion/flujos.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart
// Depende de: algoritmo/recomendar_al_planificar.dart,
//   comun/componentes/boton_con_relieve.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart, modelos/actividad.dart,
//   modelos/rutina.dart, pantallas/agenda/componentes/piezas_del_detalle.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/opciones_y_circulos.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   servicios/formato_de_hora.dart, servicios/vibracion.dart
import '../../../comun/diseno/superficies.dart';
import 'dart:async';
import '../../../modelos/rutina.dart';
import '../../crear/componentes/opciones_y_circulos.dart' show routineColor;
import '../../../comun/componentes/boton_con_relieve.dart';
import '../../../comun/componentes/cambio_rodante.dart' show boldSpan;
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';

import '../../../algoritmo/recomendar_al_planificar.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';
import '../../crear/componentes/variables_de_la_actividad.dart';
import '../../crear/componentes/campos_y_selectores.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../componentes/piezas_del_detalle.dart';

enum TaskDetailAction { save, complete, reopen, reschedule, plan, delete, notAttended }

/// Resultado del panel de detalles: la acción y la tarea con las ediciones.
class TaskDetailResult {
  const TaskDetailResult(this.action, this.task, {this.edited = false, this.rule, this.saved = false});

  /// Ya quedó guardado antes de cerrar.
  final bool saved;

  /// La regla nueva, si cambió cada cuánto se repite.
  final RoutineRule? rule;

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
  const TaskDetailPanel({super.key, required this.task, this.now, this.categories = const [], this.justCreated = false, this.better, this.onSave, this.onReopen, this.routine, this.templateOnly = false, this.onSaveRoutine});

  /// Guarda una rutina sin cerrar todavía: `true` si quedó guardada (y entonces
  /// se cierra), `false` si no, `null` si lo sigue quien abrió el detalle.
  final Future<bool?> Function(BuildContext context, Task edited, RoutineRule? rule)? onSaveRoutine;

  /// La rutina de la que es una repetición.
  final Routine? routine;

  /// Se edita la rutina misma, no una repetición.
  final bool templateOnly;

  /// Guarda sin cerrar: (lo guardado, error). Con los dos vacíos hay que cerrar,
  /// porque el cambio de horario pasa por Moody.
  final Future<(Task?, String?)> Function(Task edited)? onSave;

  /// Reabre sin cerrar el detalle.
  final Future<(Task?, String?)> Function(Task task)? onReopen;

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
  /// Lo guardado: cambia al guardar o reabrir sin cerrar.
  late Task _base = widget.task;
  late Task _draft = _base;
  late RoutineRule? _rule = widget.routine?.rule;

  bool get _ruleChanged => _rule != null && _rule != widget.routine?.rule;
  late final _title = TextEditingController(text: _base.title);
  late final _description = TextEditingController(text: _base.description ?? '');
  bool _busy = false;
  bool _confirmDelete = false;
  bool _durationUnknown = false;
  String? _error;

  /// Vuelve a como estaba al abrir.
  void _undo() => setState(() {
    _draft = _base;
    _rule = widget.routine?.rule;
    _title.text = _base.title;
    _description.text = _base.description ?? '';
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

  bool get _edited => _ruleChanged || _current.toJson().toString() != _base.toJson().toString();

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
    if (_rule?.isEmpty ?? false) {
      setState(() => _error = 'Elige qué días se repite.');
      return;
    }
    if (invalid != null && (_edited || action == TaskDetailAction.save) && action != TaskDetailAction.delete) {
      setState(() => _error = invalid);
      return;
    }
    if (action == TaskDetailAction.save && widget.onSaveRoutine != null) {
      unawaited(_saveRoutine(task));
      return;
    }
    if (action == TaskDetailAction.save && widget.onSave != null) {
      _stay(() => widget.onSave!(task), otherwise: () => Navigator.pop(context, TaskDetailResult(action, task, edited: true, rule: _ruleChanged ? _rule : null)));
      return;
    }
    if (action == TaskDetailAction.reopen && widget.onReopen != null && !_edited) {
      _stay(() => widget.onReopen!(task), otherwise: () => Navigator.pop(context, TaskDetailResult(action, task)));
      return;
    }
    Navigator.pop(context, TaskDetailResult(action, task, edited: _edited, rule: _ruleChanged ? _rule : null));
  }

  /// La hoja se cierra cuando ya se guardó y se vio el aviso.
  Future<void> _saveRoutine(Task task) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final rule = _ruleChanged ? _rule : null;
    final saved = await widget.onSaveRoutine!(context, task, rule);
    if (!mounted) return;
    if (saved == true) await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved == false) return;
    Navigator.pop(context, TaskDetailResult(TaskDetailAction.save, task, edited: true, rule: rule, saved: saved ?? false));
  }

  /// Aplica el cambio y deja el detalle abierto con lo nuevo.
  Future<void> _stay(Future<(Task?, String?)> Function() change, {required VoidCallback otherwise}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final (saved, error) = await change();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      if (saved != null) {
        _base = saved;
        _undo();
      }
    });
    if (saved != null) {
      FocusScope.of(context).unfocus();
      Haptics.success();
    } else if (error == null) {
      otherwise();
    }
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = _current;
    final edited = _edited;
    final kindColor = task.isNote ? AppColors.amber : (task.isEvent ? AppColors.electricBlue : AppColors.leafDeep);
    final status = widget.templateOnly ? null : switch (task.status) {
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
    final repeats = widget.routine != null;
    final kindLabel = task.isNote ? 'Nota' : (task.isEvent ? (repeats ? 'Evento rutinario' : 'Evento') : (repeats ? 'Tarea rutinaria' : 'Tarea'));
    final now = widget.now ?? DateTime.now();
    final end = task.scheduledEnd;
    final passed = task.isActive && task.isEvent && end != null && !end.isAfter(now);
    final origin = task.isNote || repeats || task.scheduledStart == null ? null : (task.generatedByAlgorithm ? 'Lo recomendó Moody' : 'Lo elegiste tú');
    Widget link(String label, VoidCallback onTap, {Key? key, Color? color}) => TextButton(
      key: key,
      onPressed: onTap,
      child: Text(label, style: AppText.pill.copyWith(color: color ?? moody.textSecondary, fontSize: context.px(9.2))),
    );
    final List<Widget> actions;
    if (_confirmDelete) {
      actions = [
        Text.rich(
          boldSpan('¿Eliminar **${_base.title}**? Esta acción no se puede deshacer.', AppText.body.copyWith(color: AppColors.red), color: moody.textPrimary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        SheetButton(
          label: 'Eliminar definitivamente',
          color: AppColors.red,
          onTap: () => Navigator.pop(context, TaskDetailResult(TaskDetailAction.delete, _base)),
        ),
        link('Conservar', () => setState(() => _confirmDelete = false)),
      ];
    } else if (edited) {
      actions = [
        SheetButton(key: const ValueKey('detail-save'), label: 'Guardar', solid: true, busy: _busy, onTap: () => _finish(TaskDetailAction.save)),
        if (!_busy) link('Deshacer cambios', _undo, key: const ValueKey('detail-undo')),
      ];
    } else if (widget.templateOnly) {
      actions = [
        Tooltip(message: 'Eliminar', child: link('Eliminar la rutina', () => setState(() => _confirmDelete = true), key: const ValueKey('detail-delete'))),
      ];
    } else if (task.isNote) {
      actions = [
        SheetButton(key: const ValueKey('detail-plan'), label: 'Planificar', solid: true, onTap: () => _finish(TaskDetailAction.plan)),
        Tooltip(message: 'Eliminar', child: link('Eliminar', () => setState(() => _confirmDelete = true), key: const ValueKey('detail-delete'))),
      ];
    } else if (task.isClosed) {
      actions = [
        SheetButton(key: const ValueKey('detail-reopen'), label: 'Reabrir', onTap: () => _finish(TaskDetailAction.reopen)),
        if (task.resolution == TaskResolution.notDone)
          SheetButton(key: const ValueKey('detail-reschedule'), label: repeats ? 'Reprogramar solo esta' : 'Reprogramar', onTap: () => _finish(TaskDetailAction.reschedule)),
        Tooltip(message: 'Eliminar', child: link('Eliminar', () => setState(() => _confirmDelete = true), key: const ValueKey('detail-delete'))),
      ];
    } else if (passed) {
      // Un evento que ya pasó: Asistí, No asistí o Eliminar (nunca ocurrió).
      actions = [
        Row(
          children: [
            Expanded(child: SheetButton(key: const ValueKey('detail-complete'), label: 'Asistí', mark: reliefBlue, onTap: () => _finish(TaskDetailAction.complete))),
            const SizedBox(width: 8),
            Expanded(child: SheetButton(key: const ValueKey('detail-not-attended'), label: 'No asistí', onTap: () => _finish(TaskDetailAction.notAttended))),
          ],
        ),
        Tooltip(message: 'Eliminar', child: link('Eliminar: nunca ocurrió', () => setState(() => _confirmDelete = true), key: const ValueKey('detail-delete'))),
      ];
    } else {
      actions = [
        if (!task.isEvent || task.scheduledStart == null || !task.scheduledStart!.isAfter(now))
          SheetButton(
            key: const ValueKey('detail-complete'),
            label: task.isEvent ? 'Asistí' : 'Completar',
            mark: task.isEvent ? reliefBlue : AppColors.leaf,
            onTap: () => _finish(TaskDetailAction.complete),
          ),
        SheetButton(key: const ValueKey('detail-reschedule'), label: repeats ? 'Reprogramar solo esta' : 'Reprogramar', onTap: () => _finish(TaskDetailAction.reschedule)),
        Tooltip(message: 'Eliminar', child: link('Eliminar', () => setState(() => _confirmDelete = true), key: const ValueKey('detail-delete'))),
      ];
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        // Más allá de esto, se desplaza.
        child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, context.px(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.justCreated)
                Center(
                  child: Container(
                    key: const ValueKey('detail-created'),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: AppSurfaces.tonal(AppColors.leaf, radius: 14, alpha: 0.14),
                    child: Text(_createdSummary(task), style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
                  ),
                ),
              // El tipo y quién lo eligió, en pequeño.
              Row(
                key: const ValueKey('detail-kind'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(task.isNote ? Icons.sticky_note_2_rounded : (task.isEvent ? Icons.calendar_today_rounded : Icons.check_rounded), size: 14, color: kindColor),
                  const SizedBox(width: 4),
                  if (repeats) ...[const Icon(Icons.repeat_rounded, size: 15, color: routineColor), const SizedBox(width: 4)],
                  Flexible(
                    child: Text(
                      [kindLabel, ?origin, ?status].join(' · '),
                      style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(7.9)),
                    ),
                  ),
                ],
              ),
              TextField(
                key: const ValueKey('detail-title'),
                controller: _title,
                onChanged: (_) => setState(() {}),
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.sentences,
                maxLines: null,
                style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(18), height: 1.15),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Título',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  prefixIcon: const SizedBox(width: 22),
                  prefixIconConstraints: const BoxConstraints(minWidth: 22),
                  suffixIcon: Icon(Icons.edit_rounded, key: const ValueKey('detail-title-edit'), size: 16, color: moody.textMuted),
                  suffixIconConstraints: const BoxConstraints(minWidth: 22),
                ),
              ),
              const SizedBox(height: 10),
              // Debajo del título, el día, la hora y la duración; luego, las tres
              // variables. Todo se toca para editarlo, como al crear.
              ...[
                FieldCircles(
                  key: const ValueKey('detail-fields'),
                  // Una nota solo lleva categoría; al planificarla pide lo demás.
                  onlyCategory: task.isNote && _error == null,
                  rule: _rule,
                  onRule: repeats ? (value) => setState(() => _rule = value ?? _rule) : null,
                  alwaysRoutine: repeats,
                  onClearWhen: task.isEvent || repeats
                      ? null
                      : () => setState(() => _draft = _draft.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)),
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
                const SizedBox(height: 6),
              ],
              // Crece con lo que se escribe; la hoja crece con ella.
              Container(
                margin: EdgeInsets.only(top: context.px(4)),
                padding: context.pad(11, 8, 11, 8),
                decoration: BoxDecoration(color: moody.isDark ? Colors.white.withValues(alpha: .05) : MoodySurface.background(context), borderRadius: BorderRadius.circular(context.px(14))),
                child: TextField(
                  key: const ValueKey('detail-description'),
                  controller: _description,
                  onChanged: (_) => setState(() {}),
                  minLines: 3,
                  maxLines: null,
                  autofillHints: null,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppText.body.copyWith(color: moody.textPrimary, height: 1.4),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Añade una descripción',
                    hintStyle: AppText.body.copyWith(color: moody.textMuted, fontStyle: FontStyle.italic),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (!task.isNote && task.scheduledStart != null && !task.generatedByAlgorithm && widget.better != null) ...[
                const SizedBox(height: 6),
                // Lleva a reprogramar, donde está la jornada y su porqué.
                InkWell(
                  key: const ValueKey('detail-better'),
                  borderRadius: BorderRadius.circular(context.px(13)),
                  onTap: () => _finish(TaskDetailAction.reschedule),
                  child: Padding(
                    padding: context.pad(8, 6, 8, 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.eco_rounded, size: context.px(13), color: AppColors.leaf),
                        SizedBox(width: context.px(5)),
                        Flexible(
                          child: Text.rich(
                            boldSpan('Veo un momento mejor. **Ver cuál y por qué**', AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(10.5)), color: AppColors.leafDeep),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (task.energyFeedback != null || task.lastAttemptOutcome != null) ...[
                const SizedBox(height: 6),
                Text(
                  [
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
              const SizedBox(height: 12),
              for (final action in actions) Padding(padding: const EdgeInsets.only(bottom: 6), child: action),
            ],
          ),
        ),
        ),
      ),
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
  Future<(Task?, String?)> Function(Task edited)? onSave,
  Future<(Task?, String?)> Function(Task task)? onReopen,
  Routine? routine,
  bool templateOnly = false,
  Future<bool?> Function(BuildContext context, Task edited, RoutineRule? rule)? onSaveRoutine,
}) => showModalBottomSheet<TaskDetailResult>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
  builder: (_) => TaskDetailPanel(task: task, now: now, categories: categories, justCreated: justCreated, better: better, onSave: onSave, onReopen: onReopen, routine: routine, templateOnly: templateOnly, onSaveRoutine: onSaveRoutine),
);
