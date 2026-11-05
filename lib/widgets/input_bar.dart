// Qué hace: Barra flotante de creación: el usuario escribe, ajusta los controles y
//   pulsa la esfera, que valida y envía todo al algoritmo.
// Usado por: screens/calendar_screen.dart, screens/home_screen.dart,
//   screens/shell_screen.dart
// Depende de: models/task.dart, services/input_interpreter_service.dart,
//   theme/app_theme.dart, widgets/moody_orb.dart, widgets/task_fields.dart
// Notas: La única salida sin analizar es "Guardar como nota". Tocar los controles
//   no cierra el teclado ni borra el texto.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task.dart';
import '../services/input_interpreter_service.dart';
import '../theme/app_theme.dart';
import 'moody_orb.dart';
import 'task_fields.dart';

/// Espacio inferior que dejan las listas para que la barra flotante no tape
/// el último elemento.
const double kFloatingBarClearance = 96;

class InputBar extends StatefulWidget {
  const InputBar({
    super.key,
    required this.onPlan,
    required this.onSaveNote,
    required this.categories,
    this.durationFor,
    this.now,
  });

  /// Envía el borrador al algoritmo. Devuelve `true` si quedó guardado.
  final Future<bool> Function(Task task) onPlan;

  /// Guarda el texto como anotación, sin planificar.
  final Future<bool> Function(String title) onSaveNote;

  /// Categorías activas que se pueden elegir.
  final List<String> categories;

  /// Duración sugerida por el historial de una categoría.
  final int? Function(String? category)? durationFor;
  final DateTime Function()? now;

  @override
  State<InputBar> createState() => InputBarState();
}

class InputBarState extends State<InputBar> {
  final _controller = TextEditingController();
  late final _interpreter = InputInterpreterService(clock: widget.now);
  final _focusNode = FocusNode();

  TaskType _type = TaskType.task;
  bool _saving = false;

  /// Lo que la esfera le pide al usuario, por ejemplo el dato que falta.
  String? _message;
  FieldGroup? _openGroup;
  TimeTab? _openTab;
  int _openRequest = 0;

  /// Valores elegidos a mano; tienen prioridad sobre lo interpretado del texto.
  final Map<TaskField, Task> _overrides = {};

  double _lastKeyboard = 0;

  bool get _hasText => _controller.text.trim().isNotEmpty;
  bool get _expanded => _hasText || _overrides.isNotEmpty;

  /// Si el usuario cierra el teclado (botón atrás), el campo suelta el foco. Si
  /// lo conservara, el teclado reaparecería solo al cerrar cualquier panel.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_lastKeyboard > 0 && keyboard == 0 && _focusNode.hasFocus) _focusNode.unfocus();
    _lastKeyboard = keyboard;
  }

  /// Abre la creación con una fecha y hora ya puestas (calendario).
  void startAt(DateTime start) {
    final placed = Task(
      id: null,
      title: '',
      scheduledDate: DateTime(start.year, start.month, start.day),
      scheduledHour: start.hour,
      scheduledMinute: start.minute,
    );
    setState(() {
      _overrides[TaskField.date] = placed;
      _overrides[TaskField.time] = placed;
      _message = null;
    });
    _focusNode.requestFocus();
  }

  Task get _draft {
    final base = _interpreter.interpret(_hasText ? _controller.text : ' ');
    var draft = Task(
      id: null,
      title: base.title,
      type: _type,
      scheduledDate: base.scheduledDate,
      scheduledHour: base.scheduledHour,
      scheduledMinute: base.scheduledMinute,
      deadline: _type == TaskType.task ? base.deadline : null,
      durationMinutes: base.durationMinutes,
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

  /// La duración se escribió, se eligió o se marcó "No lo sé".
  bool _durationDecided(Task draft) =>
      draft.hasKnownDuration || _overrides.containsKey(TaskField.duration);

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
      _message = null;
      _openGroup = null;
      _openTab = null;
    });
  }

  void _ask(String message, FieldGroup group, [TimeTab? tab]) => setState(() {
    _message = message;
    _openGroup = group;
    _openTab = tab;
    _openRequest++;
  });

  /// Revisa lo que falta y lo pregunta sin cerrar nada. Devuelve `true` si el
  /// borrador se puede enviar al algoritmo.
  bool _validate(Task draft) {
    if (draft.title.trim().isEmpty) {
      setState(() => _message = 'Cuéntame qué quieres hacer.');
      return false;
    }
    if (draft.category == null) {
      _ask('¿En qué categoría va?', FieldGroup.category);
      return false;
    }
    if (draft.importance == null) {
      _ask('¿Qué prioridad tiene?', FieldGroup.priority);
      return false;
    }
    if (draft.satisfaction == null) {
      _ask('¿Cómo te hace sentir?', FieldGroup.satisfaction);
      return false;
    }
    if (draft.isEvent) {
      if (draft.scheduledDate == null) {
        _ask('¿Qué día es?', FieldGroup.time, TimeTab.date);
        return false;
      }
      if (!draft.allDay && draft.scheduledHour == null) {
        _ask('¿A qué hora empieza?', FieldGroup.time, TimeTab.start);
        return false;
      }
      if (!draft.allDay && !draft.hasKnownDuration) {
        _ask('¿A qué hora termina?', FieldGroup.time, TimeTab.end);
        return false;
      }
    } else if (!_durationDecided(draft)) {
      _ask('¿Cuánto te tomará? Puedes elegir «No lo sé».', FieldGroup.time, TimeTab.duration);
      return false;
    }
    return true;
  }

  Future<void> _plan() async {
    if (_saving) return;
    final draft = _draft;
    if (!_validate(draft)) return;
    _focusNode.unfocus();
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final saved = await widget.onPlan(draft);
      if (saved && mounted) _clearAll();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveNote() async {
    if (_saving || !_hasText) return;
    final title = _interpreter.cleanTitle(_controller.text);
    setState(() => _saving = true);
    try {
      final saved = await widget.onSaveNote(title);
      if (saved && mounted) {
        _focusNode.unfocus();
        _clearAll();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _changeType() => setState(() {
    _type = _type == TaskType.task ? TaskType.event : TaskType.task;
    // La flexibilidad y los datos de tiempo dependen del tipo.
    _overrides.remove(TaskField.flexibility);
    _overrides.remove(TaskField.allDay);
    _message = null;
  });

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final draft = _draft;
    final summary = fieldsSummary(draft, widget.now?.call());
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
              duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: _expanded
                  ? ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.55),
                      child: Container(
                        key: const ValueKey('input-extras'),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: AppSurfaces.raised(context, radius: 22, depth: 6),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_message != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    _message!,
                                    key: const ValueKey('input-message'),
                                    textAlign: TextAlign.center,
                                    style: AppText.cardTitle.copyWith(color: AppColors.electricBlue),
                                  ),
                                ),
                              Text(
                                draft.title.isEmpty ? '¿Qué quieres hacer?' : draft.title,
                                key: const ValueKey('input-preview-title'),
                                textAlign: TextAlign.center,
                                style: AppText.cardTitle.copyWith(
                                  color: draft.title.isEmpty ? moody.textMuted : moody.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                summary,
                                key: const ValueKey('input-preview-summary'),
                                textAlign: TextAlign.center,
                                style: AppText.caption.copyWith(color: moody.textSecondary),
                              ),
                              const SizedBox(height: 10),
                              TaskFieldsEditor(
                                key: const ValueKey('input-fields'),
                                task: draft,
                                now: widget.now?.call(),
                                categories: widget.categories,
                                suggestedCategory: _interpreter.suggestCategory(_controller.text, widget.categories),
                                suggestedDuration: widget.durationFor?.call(draft.category),
                                openGroup: _openGroup,
                                openTab: _openTab,
                                openRequest: _openRequest,
                                onCategoryPicked: _focusNode.requestFocus,
                                onChanged: (field, updated) => setState(() {
                                  _overrides[field] = updated;
                                  // Elegir una hora también fija la fecha usada.
                                  if (field == TaskField.time) _overrides[TaskField.date] = updated;
                                  _message = null;
                                }),
                              ),
                              Wrap(
                                alignment: WrapAlignment.center,
                                children: [
                                  TextButton(
                                    key: const ValueKey('input-clear'),
                                    onPressed: _clearAll,
                                    child: Text('Borrar', style: TextStyle(color: moody.textSecondary)),
                                  ),
                                  if (_type == TaskType.task && _hasText)
                                    TextButton(
                                      key: const ValueKey('save-note'),
                                      onPressed: _saving ? null : _saveNote,
                                      child: const Text('Guardar como nota'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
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
    return Container(
      key: const ValueKey('task-input-bar'),
      decoration: AppSurfaces.raised(context, radius: 28, depth: 6),
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Tooltip(
            message: isTask ? 'Cambiar a evento' : 'Cambiar a tarea',
            child: Material(
              color: (isTask ? AppColors.electricBlue : AppColors.leaf).withValues(alpha: 0.12),
              shape: const StadiumBorder(),
              child: InkWell(
                key: const ValueKey('type-toggle'),
                customBorder: const StadiumBorder(),
                onTap: _changeType,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isTask ? Icons.check_circle_outline_rounded : Icons.event_rounded,
                        size: 18,
                        color: isTask ? AppColors.electricBlue : AppColors.leafDeep,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isTask ? 'Tarea' : 'Evento',
                        style: AppText.pill.copyWith(color: isTask ? AppColors.electricBlue : AppColors.leafDeep),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.25),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  minLines: 1,
                  maxLines: null,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _plan(),
                  onTapOutside: (_) => _focusNode.unfocus(),
                  onChanged: (_) => setState(() => _message = null),
                  style: AppText.body.copyWith(color: moody.textPrimary),
                  decoration: InputDecoration(
                    hintText: '¿Qué quieres hacer?',
                    hintStyle: AppText.body.copyWith(color: moody.textMuted),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: 'Planificar con MoodyDo',
            child: Opacity(
              opacity: _expanded ? 1 : 0.8,
              child: Semantics(
                button: true,
                label: 'Planificar con MoodyDo',
                child: GestureDetector(
                  key: const ValueKey('plan-orb'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _plan,
                  child: IgnorePointer(
                    child: MoodyOrb(size: 44, thinking: _saving),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
