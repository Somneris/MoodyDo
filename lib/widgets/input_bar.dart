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
    this.onCreatingAt,
  });

  /// Hora en la que se está creando una actividad, para señalarla en el día.
  final ValueChanged<DateTime?>? onCreatingAt;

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

  /// Lo que falta por completar, tras intentar enviar.
  String? _message;
  bool _showMissing = false;

  /// El usuario eligió "No lo sé" para la duración.
  bool _durationUnknown = false;

  /// Sugerencias de categoría que el usuario descartó para este texto.
  final Set<String> _dismissedSuggestions = {};

  /// Valores elegidos a mano; tienen prioridad sobre lo interpretado del texto.
  final Map<TaskField, Task> _overrides = {};

  double _lastKeyboard = 0;

  /// La creación empezó tocando un espacio del día.
  bool _fromSlot = false;

  void _publishSlot(DateTime? start) {
    if (start == null) _fromSlot = false;
    widget.onCreatingAt?.call(start);
  }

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
      _fromSlot = true;
    });
    _publishSlot(start);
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
  bool _durationDecided(Task draft) => draft.hasKnownDuration || _durationUnknown;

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
      _showMissing = false;
      _durationUnknown = false;
      _dismissedSuggestions.clear();
    });
    _publishSlot(null);
  }

  /// Datos obligatorios pendientes, nombrados para decírselos al usuario. Son los
  /// mismos de `Task.validateForPlanning`, más decidir la duración de una tarea.
  List<(String, FieldGroup?)> _missingFields(Task draft) => [
    if (draft.title.trim().isEmpty) ('qué quieres hacer', null),
    if (draft.category == null) ('la categoría', FieldGroup.category),
    if (draft.importance == null) ('la prioridad', FieldGroup.priority),
    if (draft.satisfaction == null) ('la satisfacción', FieldGroup.satisfaction),
    if (draft.isEvent) ...[
      if (draft.scheduledDate == null) ('la fecha', FieldGroup.time),
      if (!draft.allDay && draft.scheduledHour == null) ('la hora de inicio', FieldGroup.time),
      if (!draft.allDay && !draft.hasKnownDuration) ('la hora de fin', FieldGroup.time),
    ] else if (!_durationDecided(draft))
      ('la duración', FieldGroup.time),
  ];

  static String _pendingMessage(List<String> names) {
    final list = names.length == 1
        ? names.single
        : '${names.sublist(0, names.length - 1).join(', ')} y ${names.last}';
    return names.first == 'qué quieres hacer' && names.length == 1
        ? 'Cuéntame qué quieres hacer.'
        : 'Todavía necesitas indicar $list.';
  }

  Future<void> _plan() async {
    if (_saving) return;
    final draft = _draft;
    final missing = _missingFields(draft);
    if (missing.isNotEmpty) {
      setState(() {
        _showMissing = true;
        _message = _pendingMessage([for (final (name, _) in missing) name]);
      });
      return;
    }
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
    _showMissing = false;
  });

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final draft = _draft;
    final pending = _missingFields(draft);
    final missingGroups = _showMissing
        ? {for (final (_, group) in pending) ?group}
        : const <FieldGroup>{};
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
                                    style: AppText.caption.copyWith(color: AppColors.flame, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              Text(
                                draft.title.isEmpty ? 'Nueva actividad' : draft.title,
                                key: const ValueKey('input-preview-title'),
                                textAlign: TextAlign.center,
                                style: AppText.cardTitle.copyWith(
                                  color: draft.title.isEmpty ? moody.textMuted : moody.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TaskFieldsEditor(
                                key: const ValueKey('input-fields'),
                                task: draft,
                                now: widget.now?.call(),
                                categories: widget.categories,
                                suggestedCategories: [
                                  for (final name in _interpreter.suggestCategories(_controller.text, widget.categories))
                                    if (!_dismissedSuggestions.contains(name)) name,
                                ],
                                onDismissSuggestion: (name) => setState(() => _dismissedSuggestions.add(name)),
                                suggestedDuration: widget.durationFor?.call(draft.category),
                                durationUnknown: _durationUnknown,
                                onDurationUnknown: (value) => setState(() {
                                  _durationUnknown = value;
                                  _message = null;
                                }),
                                missing: missingGroups,
                                onCategoryPicked: _focusNode.requestFocus,
                                onChanged: (field, updated) {
                                  setState(() {
                                    _overrides[field] = updated;
                                    // Elegir una hora también fija la fecha usada.
                                    if (field == TaskField.time && updated.scheduledDate != null) {
                                      _overrides[TaskField.date] = updated;
                                    }
                                    _message = null;
                                  });
                                  if (_fromSlot) _publishSlot(_draft.scheduledStart);
                                },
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
    final ready = _missingFields(_draft).isEmpty;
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
            message: 'Crear actividad',
            child: Semantics(
              button: true,
              enabled: ready,
              label: 'Crear actividad',
              child: GestureDetector(
                key: const ValueKey('plan-send'),
                behavior: HitTestBehavior.opaque,
                onTap: _plan,
                child: AnimatedContainer(
                  duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
                  width: 42,
                  height: 42,
                  // Atenuado mientras falten datos; tocarlo explica cuáles.
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ready ? AppColors.electricBlue : AppColors.electricBlue.withValues(alpha: 0.28),
                  ),
                  child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
