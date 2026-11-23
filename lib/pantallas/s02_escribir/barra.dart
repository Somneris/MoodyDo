// Qué hace: 2 · La barra (C0–C6): elegir tarea, evento o nota, escribir, ver lo que
//   se entendió y enviar a planificar.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s01_reposo/reposo.dart, pantallas/s07_agenda/agenda.dart
// Depende de: models/task.dart, pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/campos.dart,
//   pantallas/s02_escribir/variables.dart, services/haptics.dart,
//   services/input_interpreter_service.dart, services/time_format.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/task.dart';
import '../../services/haptics.dart';
import '../../services/input_interpreter_service.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';
import 'variables.dart';
import 'campos.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';

/// Espacio inferior que dejan las listas para que la barra flotante no tape
/// el último elemento.
const double kFloatingBarClearance = 96;

/// Qué se está creando.
enum EntryKind {
  task('Tarea', Icons.check_circle_outline_rounded, AppColors.leafDeep),
  event('Evento', Icons.event_rounded, AppColors.electricBlue),
  note('Nota', Icons.sticky_note_2_rounded, Color(0xFF8660EE));

  const EntryKind(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}

const kInputHint = '¿Qué quieres guardar?';

Color _partColor(TextPartKind kind) => switch (kind) {
  TextPartKind.date => AppColors.electricBlue,
  TextPartKind.time => AppColors.leafDeep,
  TextPartKind.duration => AppColors.amber,
  TextPartKind.deadline => AppColors.red,
};

IconData _partIcon(TextPartKind kind) => switch (kind) {
  TextPartKind.date => Icons.calendar_today_rounded,
  TextPartKind.time => Icons.schedule_rounded,
  TextPartKind.duration => Icons.timelapse_rounded,
  TextPartKind.deadline => Icons.event_busy_rounded,
};

/// Controlador que colorea en el texto lo que se entendió como fecha u hora.
class _HighlightController extends TextEditingController {
  List<TextPart> parts = const [];

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final valid = parts.where((part) => part.end <= text.length && text.substring(part.start, part.end) == part.text).toList();
    if (valid.isEmpty) return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    final children = <TextSpan>[];
    var index = 0;
    for (final part in valid) {
      if (part.start > index) children.add(TextSpan(text: text.substring(index, part.start)));
      final color = _partColor(part.kind);
      children.add(
        TextSpan(
          text: part.text,
          style: TextStyle(color: color, fontWeight: FontWeight.w800, backgroundColor: color.withValues(alpha: 0.12)),
        ),
      );
      index = part.end;
    }
    if (index < text.length) children.add(TextSpan(text: text.substring(index)));
    return TextSpan(style: style, children: children);
  }
}

/// Barra flotante de creación: se escribe con lenguaje natural, se ajustan las
/// variables y se envía al algoritmo.
class InputBar extends StatefulWidget {
  const InputBar({super.key, required this.onPlan, required this.onSaveNote, required this.categories, this.now, this.onCreatingAt, this.active, this.onKind});

  /// El tipo elegido (o `null` mientras no se elige): tiñe la luz de abajo.
  final ValueChanged<EntryKind?>? onKind;

  /// Se enciende mientras se escribe (foco o borrador): la pantalla desenfoca
  /// lo de atrás.
  final ValueNotifier<bool>? active;

  /// Hora en la que se está creando una actividad, para señalarla en el día.
  final ValueChanged<DateTime?>? onCreatingAt;

  /// Envía el borrador al algoritmo. Devuelve `true` si quedó guardado.
  final Future<bool> Function(Task task) onPlan;

  /// Guarda el texto como nota, sin planificar.
  final Future<bool> Function(String title) onSaveNote;

  /// Categorías activas que se pueden elegir.
  final List<String> categories;

  final DateTime Function()? now;

  @override
  State<InputBar> createState() => InputBarState();
}

class InputBarState extends State<InputBar> {
  final _controller = _HighlightController();
  late final _interpreter = InputInterpreterService(clock: widget.now);
  final _focusNode = FocusNode();

  /// Lo que se está creando. Nada viene elegido: se elige al tocar la barra.
  EntryKind? _chosen;
  EntryKind get _kind => _chosen ?? EntryKind.task;
  EntryKind? _published;
  bool _saving = false;

  /// Lo que falta por completar, tras intentar enviar.
  String? _message;
  bool _showMissing = false;

  /// El usuario eligió "No lo sé" para la duración.
  bool _durationUnknown = false;

  /// Se quitó el día con su ✕.
  bool _noDate = false;

  /// Valores elegidos a mano; tienen prioridad sobre lo interpretado del texto.
  final Map<TaskField, Task> _overrides = {};

  double _lastKeyboard = 0;

  /// La creación empezó tocando un espacio del día.
  bool _fromSlot = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  void _publishSlot(DateTime? start) {
    if (start == null) _fromSlot = false;
    widget.onCreatingAt?.call(start);
  }

  bool get _hasText => _controller.text.trim().isNotEmpty;
  bool get _expanded => _chosen != null && (_hasText || _overrides.isNotEmpty || _focusNode.hasFocus);
  bool get _picking => _chosen == null && (_focusNode.hasFocus || _hasText || _overrides.isNotEmpty);
  bool get _active => _focusNode.hasFocus || _expanded || _picking;

  /// Avisa el estado activo después del cuadro (no durante la construcción).
  void _publishActive() {
    final kind = _active ? _chosen : null;
    if (kind != _published) {
      _published = kind;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onKind?.call(kind);
      });
    }
    final notifier = widget.active;
    if (notifier == null || notifier.value == _active) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) notifier.value = _active;
    });
  }

  TaskType get _type => _kind == EntryKind.event ? TaskType.event : TaskType.task;

  /// Si el usuario cierra el teclado (botón atrás), el campo suelta el foco. Si
  /// lo conservara, el teclado reaparecería solo al cerrar cualquier panel.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_lastKeyboard > 0 && keyboard == 0 && _focusNode.hasFocus) _focusNode.unfocus();
    _lastKeyboard = keyboard;
  }

  /// Abre la barra para escribir (el «+» de la Agenda).
  void open() => _focusNode.requestFocus();

  /// Tocar fuera: sin nada escrito se cierra; con algo, solo baja el teclado
  /// (lo escrito no se pierde).
  void dismiss() {
    if (_hasText) {
      _focusNode.unfocus();
    } else {
      _cancel();
    }
  }

  /// Abre la creación con una fecha y hora ya puestas (calendario).
  void startAt(DateTime start) {
    final placed = Task(id: null, title: '', scheduledDate: DateTime(start.year, start.month, start.day), scheduledHour: start.hour, scheduledMinute: start.minute);
    setState(() {
      // Crear desde un espacio del día es crear una actividad.
      if (_chosen == null || _chosen == EntryKind.note) _chosen = EntryKind.task;
      _overrides[TaskField.date] = placed;
      _overrides[TaskField.time] = placed;
      _message = null;
      _fromSlot = true;
    });
    _publishSlot(start);
    _focusNode.requestFocus();
  }

  Interpretation get _interpretation => _interpreter.interpretWithParts(_hasText ? _controller.text : ' ');

  Task _draftFrom(Interpretation interpretation) {
    final base = interpretation.task;
    var draft = Task(
      id: null,
      title: base.title,
      type: _type,
      scheduledDate: base.scheduledDate,
      scheduledHour: base.scheduledHour,
      scheduledMinute: base.scheduledMinute,
      deadline: _type == TaskType.task ? base.deadline : null,
      durationMinutes: base.durationMinutes,
      // La importancia no viene elegida: la decide la persona.
      importance: null,
      // Tareas flexibles y eventos obligatorios por defecto; se puede cambiar.
      schedulingFlexibility: _type == TaskType.event ? TaskSchedulingFlexibility.fixed : TaskSchedulingFlexibility.reprogrammable,
    );
    for (final entry in _overrides.entries) {
      draft = applyTaskField(draft, entry.value, entry.key);
    }
    // Se quitó el día: la hora se queda, aunque por sí sola diría «hoy».
    if (_noDate && !_overrides.containsKey(TaskField.date) && interpretation.partOf(TextPartKind.date) == null) {
      draft = draft.copyWith(clearScheduledDate: true);
    }
    return draft;
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.removeListener(_onFocus);
    _focusNode.dispose();
    super.dispose();
  }

  void _cancel() {
    _controller.clear();
    _focusNode.unfocus();
    setState(() {
      _overrides.clear();
      _chosen = null;
      _message = null;
      _showMissing = false;
      _durationUnknown = false;
      _noDate = false;
    });
    _publishSlot(null);
  }

  /// Datos obligatorios pendientes, nombrados para decírselos al usuario. Son
  /// los de `Task.validateForPlanning`; la duración de una tarea es opcional.
  List<(String, FieldGroup?)> _missingFields(Task draft) => [
    if (draft.title.trim().isEmpty) ('qué quieres hacer', null),
    if (_kind != EntryKind.note) ...[
      if (draft.importance == null) ('la prioridad', FieldGroup.priority),
      if (draft.needsCategory && draft.category == null) ('la categoría', FieldGroup.category),
      if (draft.needsSatisfaction && draft.satisfaction == null) ('cómo te sientes con ella', FieldGroup.satisfaction),
      if (draft.isEvent) ...[
        if (draft.scheduledDate == null) ('la fecha', FieldGroup.time),
        if (!draft.allDay && draft.scheduledHour == null) ('la hora de inicio', FieldGroup.time),
        if (!draft.allDay && !draft.hasKnownDuration) ('la hora de fin', FieldGroup.time),
      ],
    ],
  ];

  /// Sin listar lo que falta: los círculos marcados ya lo muestran.
  static String _pendingMessage(List<String> names) => names.first != 'qué quieres hacer'
      ? 'Te falta indicar lo que está marcado.'
      : names.length == 1
      ? 'Cuéntame qué quieres hacer.'
      : 'Cuéntame qué quieres hacer e indica lo marcado.';

  Future<void> _submit() async {
    if (_saving) return;
    if (_chosen == null) {
      setState(() => _message = 'Elige primero si es una tarea, un evento o una nota.');
      return;
    }
    final draft = _draftFrom(_interpretation);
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
      final saved = _kind == EntryKind.note ? await widget.onSaveNote(_interpreter.cleanTitle(_controller.text)) : await widget.onPlan(draft);
      if (saved && mounted) _cancel();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _choose(EntryKind kind) => setState(() {
    _chosen = kind;
    // La flexibilidad y los datos de tiempo dependen del tipo.
    _overrides.remove(TaskField.flexibility);
    _overrides.remove(TaskField.allDay);
    _message = null;
    _showMissing = false;
  });

  /// Quita una expresión del texto; la vista previa la pierde también.
  void _removePart(TextPart part) {
    final text = InputInterpreterService.removePart(_controller.text, part);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _message = null);
  }

  /// Quita del texto las expresiones de esos tipos y lo elegido a mano.
  void _clear(Interpretation interpretation, List<TextPartKind> kinds, List<TaskField> fields, VoidCallback then) {
    var text = _controller.text;
    final parts = [for (final kind in kinds) ?interpretation.partOf(kind)]..sort((a, b) => b.start.compareTo(a.start));
    for (final part in parts) {
      text = InputInterpreterService.removePart(text, part);
    }
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {
      fields.forEach(_overrides.remove);
      then();
      _message = null;
    });
    if (_fromSlot) _publishSlot(_draftFrom(_interpretation).scheduledStart);
  }

  /// La ✕ del día: borra solo el día («mañana»); la hora se queda.
  void _clearDate(Interpretation interpretation) => _clear(interpretation, const [TextPartKind.date], const [TaskField.date, TaskField.allDay], () => _noDate = true);

  /// La ✕ de la hora: borra solo la hora («a las 9»); el día se queda.
  void _clearTime(Interpretation interpretation) {
    final base = _draftFrom(interpretation);
    _clear(interpretation, const [TextPartKind.time], const [TaskField.time, TaskField.endTime, TaskField.allDay], () {
      // El día que se veía se conserva, aunque viniera de la hora.
      if (base.scheduledDate != null && interpretation.partOf(TextPartKind.date) == null) _overrides[TaskField.date] = base;
    });
  }

  /// La ✕ de la duración.
  void _clearDuration(Interpretation interpretation) => _clear(interpretation, const [TextPartKind.duration], const [TaskField.duration], () => _durationUnknown = false);

  /// Al elegir fecha u hora en el selector, la expresión escrita sobra.
  void _onFieldChanged(TaskField field, Task updated, Interpretation interpretation) {
    final kind = switch (field) {
      TaskField.date => TextPartKind.date,
      TaskField.time || TaskField.endTime => TextPartKind.time,
      TaskField.duration => TextPartKind.duration,
      TaskField.deadline => TextPartKind.deadline,
      _ => null,
    };
    final part = kind == null ? null : interpretation.partOf(kind);
    if (part != null) {
      // Lo que la expresión aportaba y no se cambió se conserva como elegido.
      final base = _draftFrom(interpretation);
      if (kind == TextPartKind.time && field != TaskField.time && base.scheduledHour != null) _overrides[TaskField.time] = base;
      if (kind == TextPartKind.date && base.scheduledDate != null && field != TaskField.date) _overrides[TaskField.date] = base;
      final text = InputInterpreterService.removePart(_controller.text, part);
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    setState(() {
      _overrides[field] = updated;
      // Elegir una hora también fija la fecha usada.
      if (field == TaskField.time && updated.scheduledDate != null) _overrides[TaskField.date] = updated;
      _message = null;
    });
    if (_fromSlot) _publishSlot(_draftFrom(_interpretation).scheduledStart);
  }

  String _partValue(TextPart part, Task draft) => switch (part.kind) {
    TextPartKind.date => draft.scheduledDate == null ? '' : TaskLabels.day(draft.scheduledDate!, today: widget.now?.call()),
    TextPartKind.time => draft.scheduledHour == null ? '' : TimeFormat.parts(draft.scheduledHour!, draft.scheduledMinute ?? 0),
    TextPartKind.duration => draft.hasKnownDuration ? formatDuration(draft.durationMinutes!) : '',
    TextPartKind.deadline => draft.deadline == null ? '' : TaskLabels.day(draft.deadline!, today: widget.now?.call()),
  };

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final interpretation = _interpretation;
    _controller.parts = _kind == EntryKind.note ? const [] : interpretation.parts;
    final draft = _draftFrom(interpretation);
    final pending = _missingFields(draft);
    final missingGroups = _showMissing ? {for (final (_, group) in pending) ?group} : const <FieldGroup>{};
    _publishActive();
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
              child: _picking
                  ? _TypePick(
                      key: const ValueKey('type-pick'),
                      message: _message,
                      onChoose: (kind) {
                        _choose(kind);
                        _focusNode.requestFocus();
                      },
                    )
                  : _expanded
                  ? ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.55),
                      child: Container(
                        key: const ValueKey('input-extras'),
                        margin: EdgeInsets.only(bottom: context.px(6)),
                        decoration: BoxDecoration(
                          color: Superficie.de(context).withValues(alpha: .94),
                          borderRadius: BorderRadius.circular(context.px(22)),
                          border: Border.all(color: _kind.color.withValues(alpha: .45), width: 1.2),
                          // La luz del tipo va aquí, no en la barra: así no tapa nada.
                          boxShadow: [
                            ...?Superficie.sombra(context),
                            BoxShadow(color: _kind.color.withValues(alpha: context.moody.isDark ? .38 : .3), blurRadius: context.px(26), spreadRadius: -context.px(4)),
                          ],
                        ),
                        child: SingleChildScrollView(
                          padding: context.pad(11, 11, 11, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _preview(context, moody, draft, interpretation),
                              if (_message != null)
                                Padding(
                                  padding: EdgeInsets.only(top: context.px(6)),
                                  child: Text(
                                    _message!,
                                    key: const ValueKey('input-message'),
                                    textAlign: TextAlign.center,
                                    style: AppText.caption.copyWith(color: AppColors.amber, fontWeight: FontWeight.w800, fontSize: context.px(9.5)),
                                  ),
                                ),
                              if (_kind != EntryKind.note) ...[
                                SizedBox(height: context.px(6)),
                                FieldCircles(
                                  key: const ValueKey('input-fields'),
                                  task: draft,
                                  now: widget.now?.call(),
                                  categories: widget.categories,
                                  durationUnknown: _durationUnknown,
                                  onDurationUnknown: (value) => setState(() => _durationUnknown = value),
                                  missing: missingGroups,
                                  onClearWhen: () => _clearDate(interpretation),
                                  onClearTime: () => _clearTime(interpretation),
                                  onClearDuration: () => _clearDuration(interpretation),
                                  onChanged: (field, updated) => _onFieldChanged(field, updated, interpretation),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('input-empty')),
            ),
            _bar(context, moody, draft),
          ],
        ),
      ),
    );
  }

  Widget _preview(BuildContext context, MoodyColors moody, Task draft, Interpretation interpretation) {
    final title = _kind == EntryKind.note ? _interpreter.cleanTitle(_controller.text) : draft.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_kind.icon, size: context.px(10), color: _kind.color),
            SizedBox(width: context.px(3)),
            Text(
              _kind.label,
              key: const ValueKey('input-preview-type'),
              style: AppText.caption.copyWith(color: _kind.color, fontWeight: FontWeight.w800, fontSize: context.px(9.5)),
            ),
          ],
        ),
        SizedBox(height: context.px(6)),
        Text(
          title.trim().isEmpty ? (_kind == EntryKind.note ? 'Nueva nota' : 'Nueva actividad') : title,
          key: const ValueKey('input-preview-title'),
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: AppText.headline.copyWith(color: title.trim().isEmpty ? moody.textMuted : moody.textPrimary, fontSize: context.px(15), height: 1.2),
        ),
        if (_kind == EntryKind.note)
          Padding(
            padding: EdgeInsets.only(top: context.px(6)),
            child: Text(
              'Una nota es algo sin fecha ni hora. Se guarda en Notas.',
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10)),
            ),
          )
        // Fecha, hora y duración se ven en sus círculos; el límite no tiene
        // círculo, así que se muestra aquí.
        else if (interpretation.partOf(TextPartKind.deadline) != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final part in interpretation.parts.where((p) => p.kind == TextPartKind.deadline))
                  _PartChip(kind: part.kind, written: part.text, value: _partValue(part, draft), onRemove: () => _removePart(part)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _bar(BuildContext context, MoodyColors moody, Task draft) {
    final ready = _missingFields(draft).isEmpty;
    final base = AppSurfaces.raised(context, radius: context.px(24), depth: 6);
    return AnimatedContainer(
      key: const ValueKey('task-input-bar'),
      duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
      // El borde fino de vidrio.
      decoration: base.copyWith(border: Border.all(color: moody.isDark ? Colors.white.withValues(alpha: .16) : AppColors.electricBlue.withValues(alpha: .18), width: 1.2)),
      padding: context.pad(4, 4, 4, 4),
      child: Row(
        // Los botones quedan centrados aunque el texto ocupe varias líneas.
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Un solo hueco fijo a la izquierda: el campo no cambia de posición
          // al aparecer el botón del tipo (así el teclado no se cierra).
          AnimatedSize(
            duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
            child: _chosen != null
                ? Padding(
                    padding: EdgeInsets.only(right: context.px(6)),
                    child: _TypeToggle(kind: _kind, onChoose: _choose),
                  )
                : SizedBox(width: context.px(9), height: context.px(29)),
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.25),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: context.px(6)),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  minLines: 1,
                  maxLines: null,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _submit(),
                  onTapOutside: (_) => _focusNode.unfocus(),
                  onChanged: (_) => setState(() => _message = null),
                  style: AppText.body.copyWith(color: moody.textPrimary, fontSize: context.px(11.5)),
                  decoration: InputDecoration(
                    hintText: _kind == EntryKind.note ? 'Escribe tu nota' : kInputHint,
                    // Una sola línea: el alto de la barra depende solo de lo escrito.
                    hintMaxLines: 1,
                    hintStyle: AppText.body.copyWith(color: moody.textMuted, overflow: TextOverflow.ellipsis, fontSize: context.px(11.5)),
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
          if (_expanded || _picking)
            IconButton(
              key: const ValueKey('input-cancel'),
              tooltip: 'Cancelar',
              onPressed: _cancel,
              icon: Icon(Icons.close_rounded, color: moody.textMuted),
            ),
          const SizedBox(width: 2),
          Tooltip(
            message: _kind == EntryKind.note ? 'Guardar nota' : 'Guardar actividad',
            child: Semantics(
              button: true,
              enabled: ready,
              label: _kind == EntryKind.note ? 'Guardar nota' : 'Guardar actividad',
              child: GestureDetector(
                key: const ValueKey('plan-send'),
                behavior: HitTestBehavior.opaque,
                onTap: _submit,
                child: AnimatedContainer(
                  duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
                  width: context.px(29),
                  height: context.px(29),
                  // `.send`: oscuro en claro, blanco en oscuro; atenuado mientras
                  // falten datos (tocarlo explica cuáles).
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (moody.isDark ? const Color(0xFFF4F6FA) : const Color(0xFF10141C)).withValues(alpha: ready ? 1 : .35),
                  ),
                  child: Icon(Icons.arrow_upward_rounded, color: moody.isDark ? const Color(0xFF05070B) : Colors.white, size: context.px(15)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta de una expresión entendida: lo escrito y cómo se interpretó. Su X
/// borra la expresión del texto.
class _PartChip extends StatelessWidget {
  const _PartChip({required this.kind, required this.written, required this.value, required this.onRemove});

  final TextPartKind kind;
  final String written;
  final String value;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final color = _partColor(kind);
    final moody = context.moody;
    return Container(
      key: ValueKey('part-${kind.name}'),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_partIcon(kind), size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              written,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.pill.copyWith(color: color, fontSize: 12.5),
            ),
          ),
          // El límite no tiene círculo: su valor se muestra aquí.
          if (value.isNotEmpty && kind == TextPartKind.deadline) ...[
            Icon(Icons.arrow_right_alt_rounded, size: 16, color: moody.textMuted),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 12.5),
              ),
            ),
          ],
          IconButton(
            key: ValueKey('part-remove-${kind.name}'),
            tooltip: 'Quitar',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            iconSize: 16,
            onPressed: onRemove,
            icon: Icon(Icons.close_rounded, color: moody.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Botón del tipo a la izquierda de la barra. Al tocarlo aparece encima una
/// píldora pequeña con tarea, evento y nota.
class _TypeToggle extends StatefulWidget {
  const _TypeToggle({required this.kind, required this.onChoose});

  final EntryKind kind;
  final ValueChanged<EntryKind> onChoose;

  @override
  State<_TypeToggle> createState() => _TypeToggleState();
}

class _TypeToggleState extends State<_TypeToggle> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  void _pick(EntryKind kind) {
    _portal.hide();
    widget.onChoose(kind);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final kind = widget.kind;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.topLeft,
          followerAnchor: Alignment.bottomLeft,
          offset: const Offset(-4, -10),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: TapRegion(
              onTapOutside: (_) => _portal.hide(),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                curve: Curves.easeOutBack,
                builder: (context, value, child) => Transform.scale(
                  scale: value,
                  alignment: Alignment.bottomLeft,
                  child: Opacity(opacity: ((value - 0.6) / 0.4).clamp(0.0, 1.0), child: child),
                ),
                child: Material(
                  color: moody.surface,
                  elevation: 6,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    key: const ValueKey('type-menu'),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final option in EntryKind.values)
                          Tooltip(
                            message: option.label,
                            child: InkResponse(
                              key: ValueKey('type-${option.name}'),
                              radius: 24,
                              onTap: () => _pick(option),
                              child: AnimatedContainer(
                                duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(color: option == kind ? option.color.withValues(alpha: 0.16) : Colors.transparent, borderRadius: BorderRadius.circular(18)),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(option.icon, color: option.color, size: 22),
                                    const SizedBox(height: 2),
                                    Text(
                                      option.label,
                                      style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 11, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        child: Tooltip(
          message: 'Tipo: ${kind.label}',
          child: InkResponse(
            key: const ValueKey('type-toggle'),
            radius: 24,
            onTap: _portal.toggle,
            child: AnimatedContainer(
              duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
              width: context.px(29),
              height: context.px(29),
              // `.tyb`: el color del tipo, con su brillo.
              decoration: BoxDecoration(shape: BoxShape.circle, color: kind.color, boxShadow: [BoxShadow(color: kind.color.withValues(alpha: .7), blurRadius: context.px(12), spreadRadius: -context.px(2))]),
              child: Icon(kind.icon, color: Colors.white, size: context.px(14)),
            ),
          ),
        ),
      ),
    );
  }
}

/// «¿Qué vas a crear?»: tres botones juntos, pegados a la barra, para elegir
/// con el pulgar. Nada viene elegido.
class _TypePick extends StatelessWidget {
  const _TypePick({super.key, required this.onChoose, this.message});

  final ValueChanged<EntryKind> onChoose;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: EdgeInsets.only(bottom: context.px(6)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message ?? '¿Qué vas a crear?',
            key: const ValueKey('type-pick-message'),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: message == null ? moody.textPrimary : AppColors.flame, fontWeight: FontWeight.w800, fontSize: context.px(10)),
          ),
          SizedBox(height: context.px(6)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final kind in EntryKind.values)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: context.px(3)),
                    child: Material(
                      color: Superficie.fondo(context),
                      elevation: 3,
                      shadowColor: Colors.black26,
                      shape: StadiumBorder(side: BorderSide(color: kind.color.withValues(alpha: .35))),
                      child: InkWell(
                        key: ValueKey('pick-${kind.name}'),
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          Haptics.selection();
                          onChoose(kind);
                        },
                        child: Padding(
                          padding: context.pad(13, 9, 13, 9),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(kind.icon, size: context.px(13), color: kind.color),
                              SizedBox(width: context.px(4)),
                              Text(kind.label, style: AppText.pill.copyWith(color: kind.color, fontSize: context.px(11.5))),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
