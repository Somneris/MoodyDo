import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task.dart';
import '../services/input_interpreter_service.dart';
import '../theme/app_theme.dart';
import 'task_fields.dart';

/// Espacio inferior que dejan las listas para que la barra flotante no tape
/// el último elemento.
const double kFloatingBarClearance = 96;

/// Barra flotante de creación de tareas y eventos.
///
/// Mientras hay texto aparecen, encima de la barra, una vista previa
/// compacta y la franja de campos editables. Ambas viven dentro de la misma
/// región del campo de texto, por lo que tocarlas no quita el foco: el
/// teclado y el texto se conservan mientras se ajustan los detalles.
class InputBar extends StatefulWidget {
  const InputBar({super.key, required this.onSave, this.onRecommend, this.now});

  final Future<bool> Function(Task task) onSave;
  final Future<bool> Function(Task task)? onRecommend;
  final DateTime Function()? now;

  @override
  State<InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<InputBar> {
  final _controller = TextEditingController();
  late final _interpreter = InputInterpreterService(clock: widget.now);
  final _focusNode = FocusNode();

  TaskType _type = TaskType.task;
  bool _saving = false;

  /// Valores elegidos a mano; tienen prioridad sobre lo interpretado del texto.
  final Map<TaskField, Task> _overrides = {};

  bool get _hasContent => _controller.text.trim().isNotEmpty;

  Task get _draft {
    final base = _interpreter.interpret(_hasContent ? _controller.text : ' ');
    var draft = Task(
      id: null,
      title: base.title,
      type: _type,
      scheduledDate: base.scheduledDate,
      scheduledHour: base.scheduledHour,
      scheduledMinute: base.scheduledMinute,
      deadline: _type == TaskType.task ? base.deadline : null,
      // Los eventos muestran por defecto 60 min (visible y editable); las
      // tareas pueden quedar sin duración.
      durationMinutes: _type == TaskType.event ? 60 : null,
      // Tareas reprogramables y eventos fijos por defecto; se puede cambiar.
      schedulingFlexibility: _type == TaskType.event
          ? TaskSchedulingFlexibility.fixed
          : TaskSchedulingFlexibility.reprogrammable,
    );
    for (final entry in _overrides.entries) {
      draft = applyTaskField(draft, entry.value, entry.key);
    }
    return draft;
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clearAll() {
    _controller.clear();
    setState(() {
      _overrides.clear();
      _type = TaskType.task;
    });
  }

  Future<void> _confirmSave() async {
    if (!_hasContent || _saving) return;
    final draft = _draft;
    if (draft.type == TaskType.event && (draft.scheduledDate == null || draft.scheduledHour == null)) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Un evento necesita fecha y hora. Elígelas arriba.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await widget.onSave(draft);
      if (saved && mounted) {
        _focusNode.unfocus();
        _clearAll();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _requestRecommendation() async {
    final callback = widget.onRecommend;
    if (!_hasContent || _saving || callback == null) return;
    _focusNode.unfocus();
    setState(() => _saving = true);
    try {
      final saved = await callback(_draft);
      if (saved && mounted) _clearAll();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final draft = _draft;
    return Focus(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
          _focusNode.unfocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TextFieldTapRegion(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedSize(
              duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: _hasContent
                  ? Container(
                      key: const ValueKey('input-extras'),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: moody.surface.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: moody.stroke),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Icon(
                                draft.isEvent ? Icons.event_rounded : Icons.check_circle_outline_rounded,
                                size: 18,
                                color: AppColors.cyan,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  draft.title.isEmpty ? 'Sin título' : draft.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TaskFieldsEditor(
                            key: const ValueKey('input-fields'),
                            task: draft,
                            now: widget.now?.call(),
                            onChanged: (field, updated) => setState(() {
                              _overrides[field] = updated;
                              // Elegir una hora también fija la fecha usada.
                              if (field == TaskField.time) _overrides[TaskField.date] = updated;
                            }),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('input-empty')),
            ),
            _bar(context, moody),
          ],
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, MoodyColors moody) {
    final isTask = _type == TaskType.task;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    return AnimatedScale(
      scale: _saving ? 0.97 : 1,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: Container(
        key: const ValueKey('task-input-bar'),
        // Flotante: superficie translúcida con contorno, sin fondo opaco.
        decoration: BoxDecoration(
          color: moody.surface.withValues(alpha: moody.isDark ? 0.82 : 0.92),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: moody.stroke),
        ),
        padding: const EdgeInsets.all(6),
        child: Row(
          children: [
            Tooltip(
              message: isTask ? 'Cambiar a evento' : 'Cambiar a tarea',
              child: Material(
                color: AppColors.electricBlue.withValues(alpha: moody.isDark ? 0.22 : 0.1),
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => setState(() {
                    _type = isTask ? TaskType.event : TaskType.task;
                    // La flexibilidad por defecto depende del tipo.
                    _overrides.remove(TaskField.flexibility);
                  }),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.blue.withValues(alpha: 0.6)),
                          ),
                          child: Icon(
                            isTask ? Icons.add_rounded : Icons.calendar_month_rounded,
                            size: 18,
                            color: moody.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isTask ? 'Tarea' : 'Evento',
                          style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _confirmSave(),
                onChanged: (_) => setState(() {}),
                style: AppText.body.copyWith(color: moody.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Escribe una tarea o evento...',
                  hintStyle: AppText.body.copyWith(color: moody.textMuted),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                ),
              ),
            ),
            if (_hasContent && widget.onRecommend != null && isTask)
              IconButton(
                tooltip: 'Buscar horarios recomendados',
                onPressed: _saving ? null : _requestRecommendation,
                icon: const Icon(Icons.auto_awesome_rounded),
                color: AppColors.cyan,
              ),
            Tooltip(
              message: 'Guardar',
              child: GestureDetector(
                onTap: _confirmSave,
                child: AnimatedContainer(
                  duration: duration,
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _hasContent
                        ? AppGradients.leaf
                        : LinearGradient(colors: [
                            AppColors.leafDeep.withValues(alpha: 0.55),
                            AppColors.leafDeep.withValues(alpha: 0.45),
                          ]),
                  ),
                  child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
