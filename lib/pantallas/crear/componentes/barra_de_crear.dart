// Qué hace: 2 · La barra (C0–C6): elegir tarea, evento o nota, escribir, ver lo que
//   se entendió y enviar a planificar.
// Usado por: pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart, modelos/actividad.dart,
//   modelos/rutina.dart, pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/opciones_y_circulos.dart,
//   pantallas/crear/componentes/selector_de_tipo.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   servicios/formato_de_hora.dart, servicios/interprete_de_texto.dart
import '../../../modelos/rutina.dart';
import 'opciones_y_circulos.dart' show FieldOption, routineColor;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../modelos/actividad.dart';
import '../../../servicios/interprete_de_texto.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';
import 'variables_de_la_actividad.dart';
import 'campos_y_selectores.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import 'selector_de_tipo.dart';

/// Espacio inferior que dejan las listas para que la barra flotante no tape
/// el último elemento.
const double kFloatingBarClearance = 96;

const kInputHint = '¿Qué quieres guardar?';

Color _partColor(TextPartKind kind) => switch (kind) {
  TextPartKind.date => AppColors.electricBlue,
  TextPartKind.time => AppColors.leafDeep,
  TextPartKind.duration => AppColors.amber,
  TextPartKind.deadline => AppColors.red,
  TextPartKind.routine => routineColor,
};

IconData _partIcon(TextPartKind kind) => switch (kind) {
  TextPartKind.date => Icons.calendar_today_rounded,
  TextPartKind.time => Icons.schedule_rounded,
  TextPartKind.duration => Icons.timelapse_rounded,
  TextPartKind.deadline => Icons.event_busy_rounded,
  TextPartKind.routine => Icons.repeat_rounded,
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
  const InputBar({super.key, required this.onPlan, required this.onSaveNote, required this.categories, this.now, this.onCreatingAt, this.active, this.onKind, this.onRoutine, this.onlyRoutines = false});

  /// Guarda algo que se repite. Sin él, no se ofrecen rutinas.
  final Future<bool> Function(Task draft, RoutineRule rule)? onRoutine;

  /// Solo rutinas (la configuración inicial y la página de rutinas).
  final bool onlyRoutines;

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
  final Future<bool> Function(String title, String? category) onSaveNote;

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

  /// La categoría desde la que se abrió: «¿Qué vas a agregar a Estudio?».
  String? _into;

  /// El día desde el que se abrió.
  DateTime? _intoDay;

  /// Cada cuánto se repite, elegido a mano; manda sobre lo escrito.
  RoutineRule? _rule;

  /// La regla que vale ahora; `null` si no es una rutina.
  RoutineRule? _ruleOf(Interpretation interpretation) =>
      _kind == EntryKind.note || widget.onRoutine == null ? null : _rule ?? interpretation.rule ?? (widget.onlyRoutines ? RoutineRule() : null);

  /// Lo escrito dice un día suelto y también que se repite: hay que elegir.
  bool _mixed(Interpretation interpretation) => _rule == null && interpretation.rule != null && interpretation.partOf(TextPartKind.date) != null;

  /// Cambia la regla a mano: lo escrito («cada martes») sobra.
  void _setRule(RoutineRule? rule, Interpretation interpretation) {
    for (final kind in [TextPartKind.routine, if (rule != null) TextPartKind.date]) {
      final part = _interpretation.partOf(kind);
      if (part == null) continue;
      final base = _draftFrom(interpretation);
      _keepTime(base, interpretation);
      final text = InputInterpreterService.removePart(_controller.text, part);
      _controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    }
    setState(() {
      _rule = rule;
      if (rule != null) _overrides.remove(TaskField.date);
      _message = null;
    });
  }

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
  ///
  /// Desde una lista, la categoría (o la nota) ya viene elegida.
  void open({String? category, bool note = false, DateTime? day}) {
    setState(() {
      _into = category;
      _intoDay = day;
      if (day != null) _overrides[TaskField.date] = Task(id: null, title: '', scheduledDate: day);
      if (category != null) _overrides[TaskField.category] = Task(id: null, title: '', category: category);
      if (note) _chosen = EntryKind.note;
    });
    _focusNode.requestFocus();
  }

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
    // Una rutina no tiene un día: se usa el primero que le toca.
    final rule = _ruleOf(interpretation);
    if (rule != null) {
      final now = (widget.now ?? DateTime.now)();
      return draft.copyWith(scheduledDate: rule.next(now) ?? DateTime(now.year, now.month, now.day));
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
      _written.clear();
      _wasRange = false;
      _beforeRange = null;
      _keptTime = null;
      _chosen = null;
      _message = null;
      _showMissing = false;
      _durationUnknown = false;
      _noDate = false;
      _rule = null;
      _into = null;
      _intoDay = null;
    });
    _publishSlot(null);
  }

  bool _past(Task draft, RoutineRule? rule) {
    final start = draft.scheduledStart;
    final now = (widget.now ?? DateTime.now)();
    return rule == null && _kind != EntryKind.note && !draft.allDay && start != null && DateUtils.isSameDay(start, now) && start.isBefore(now);
  }

  /// Datos obligatorios pendientes, nombrados para decírselos al usuario. Son
  /// los de `Task.validateForPlanning`; la duración de una tarea es opcional.
  List<(String, FieldGroup?)> _missingFields(Task draft, RoutineRule? rule) => [
    if (draft.title.trim().isEmpty) ('qué quieres hacer', null),
    if (_kind != EntryKind.note) ...[
      if (draft.importance == null) ('la prioridad', FieldGroup.priority),
      if ((draft.needsCategory || rule != null) && draft.category == null) ('la categoría', FieldGroup.category),
      if (rule != null && rule.isEmpty) ('qué días se repite', FieldGroup.time),
      if (draft.needsSatisfaction && draft.satisfaction == null) ('cómo te sientes con ella', FieldGroup.satisfaction),
      if (draft.isEvent) ...[
        if (rule == null && draft.scheduledDate == null) ('la fecha', FieldGroup.time),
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
    final interpretation = _interpretation;
    final draft = _draftFrom(interpretation);
    final rule = _ruleOf(interpretation);
    if (_mixed(interpretation)) {
      setState(() => _message = 'Elige si es un solo día o se repite.');
      return;
    }
    if (widget.onlyRoutines && interpretation.rule == null && interpretation.partOf(TextPartKind.date) != null) {
      setState(() => _message = 'Aquí solo van rutinas: dime cada cuánto se repite.');
      return;
    }
    final missing = _missingFields(draft, rule);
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
      final saved = _kind == EntryKind.note ? await widget.onSaveNote(_interpreter.cleanTitle(_controller.text), draft.category) : rule != null
          ? await widget.onRoutine!(draft, rule)
          : await widget.onPlan(draft);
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
      if (fields.contains(TaskField.time)) _keptTime = null;
      then();
      _message = null;
    });
    if (_fromSlot) _publishSlot(_draftFrom(_interpretation).scheduledStart);
  }

  /// La hora escrita que se conservó al quitar el día.
  String? _keptTime;

  void _keepTime(Task base, Interpretation interpretation) {
    final part = interpretation.partOf(TextPartKind.time);
    if (part == null || base.scheduledHour == null || _overrides.containsKey(TaskField.time)) return;
    _keptTime = part.text;
    _overrides[TaskField.time] = Task(id: null, title: '', scheduledHour: base.scheduledHour, scheduledMinute: base.scheduledMinute);
  }

  /// Al escribir otra hora, manda lo escrito.
  void _onText() => setState(() {
    _message = null;
    if (_keptTime != null && _interpretation.partOf(TextPartKind.time)?.text != _keptTime) {
      _overrides.remove(TaskField.time);
      _keptTime = null;
    }
    // El texto manda: lo que se acaba de escribir reemplaza a lo elegido.
    final now = _interpretation;
    // Con inicio y fin es un evento; si se borra, vuelve a lo que era.
    if (now.isRange && !_wasRange && _kind != EntryKind.note && _chosen != EntryKind.event) {
      _beforeRange = (_chosen,);
      _choose(EntryKind.event);
    } else if (!now.isRange && _wasRange && _beforeRange != null && _chosen == EntryKind.event) {
      _chosen = _beforeRange!.$1 ?? EntryKind.task;
      _beforeRange = null;
    }
    _wasRange = now.isRange;
    for (final (kind, fields) in const [
      (TextPartKind.date, [TaskField.date, TaskField.allDay]),
      (TextPartKind.time, [TaskField.time, TaskField.endTime]),
      (TextPartKind.duration, [TaskField.duration]),
      (TextPartKind.routine, <TaskField>[]),
    ]) {
      final written = now.partOf(kind)?.text;
      if (written != _written[kind] && written != null) {
        // La hora conservada se trata arriba.
        if (kind != TextPartKind.time || written != _keptTime) fields.forEach(_overrides.remove);
        if (kind == TextPartKind.routine) _rule = null;
        if (kind == TextPartKind.date) _noDate = false;
        if (kind == TextPartKind.duration) _durationUnknown = false;
      }
      _written[kind] = written;
    }
  });

  /// El texto decía un rango, y qué se creaba antes de escribirlo.
  bool _wasRange = false;
  (EntryKind?,)? _beforeRange;

  /// Lo que el texto decía la última vez.
  final _written = <TextPartKind, String?>{};

  /// La ✕ del día: borra solo el día («mañana»); la hora se queda.
  void _clearDate(Interpretation interpretation) {
    final base = _draftFrom(interpretation);
    _clear(interpretation, const [TextPartKind.date], const [TaskField.date, TaskField.allDay], () {
      _noDate = true;
      _keepTime(base, interpretation);
    });
  }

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
      // Sin el día escrito, «a las 9» podría entenderse como las 21: se conserva.
      if (kind == TextPartKind.date) _keepTime(base, interpretation);
      final text = InputInterpreterService.removePart(_controller.text, part);
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    setState(() {
      if (field == TaskField.time) _keptTime = null;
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
    TextPartKind.routine => '',
    TextPartKind.deadline => draft.deadline == null ? '' : TaskLabels.day(draft.deadline!, today: widget.now?.call()),
  };

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final interpretation = _interpretation;
    _controller.parts = _kind == EntryKind.note ? const [] : interpretation.parts;
    final draft = _draftFrom(interpretation);
    final rule = _ruleOf(interpretation);
    final pending = _missingFields(draft, rule);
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
              // Sin recorte: la luz del tipo no se apaga al abrir una variable.
              clipBehavior: Clip.none,
              child: _picking
                  ? TypePick(
                      onlyRoutines: widget.onlyRoutines,
                      key: const ValueKey('type-pick'),
                      message: _message,
                      category: _into,
                      day: _intoDay == null ? null : TaskLabels.day(_intoDay!, today: widget.now?.call()),
                      onChoose: (kind) {
                        _beforeRange = null;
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
                          color: MoodySurface.card(context).withValues(alpha: .94),
                          borderRadius: BorderRadius.circular(context.px(22)),
                          border: Border.all(color: _kind.color.withValues(alpha: .45), width: 1.2),
                                          boxShadow: [
                            ...?MoodySurface.shadow(context),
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
                              // Un día suelto y una rutina a la vez: se pregunta.
                              if (_mixed(interpretation)) _askMixed(context, interpretation),
                              // No bloquea: puede querer registrarla.
                              if (_message == null && _past(draft, rule))
                                Padding(
                                  padding: EdgeInsets.only(top: context.px(6)),
                                  child: Text(
                                    'Esa hora de hoy ya pasó.',
                                    key: const ValueKey('input-past'),
                                    textAlign: TextAlign.center,
                                    style: AppText.caption.copyWith(color: AppColors.amber, fontWeight: FontWeight.w800, fontSize: context.px(9.5)),
                                  ),
                                ),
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
                              ...[
                                SizedBox(height: context.px(6)),
                                FieldCircles(
                                  key: ValueKey(_kind == EntryKind.note ? 'note-fields' : 'input-fields'),
                                  onlyCategory: _kind == EntryKind.note,
                                  rule: rule,
                                  onRule: widget.onRoutine == null ? null : (value) => _setRule(value, interpretation),
                                  alwaysRoutine: widget.onlyRoutines,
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
            if (_ruleOf(interpretation) != null) ...[Icon(Icons.repeat_rounded, key: const ValueKey('input-preview-routine'), size: context.px(11), color: routineColor), SizedBox(width: context.px(3))],
            Text(
              _ruleOf(interpretation) != null ? '${_kind.label} ${_kind == EntryKind.event ? 'rutinario' : 'rutinaria'}' : _kind.label,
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

  /// «Cada martes» y «mañana» en el mismo texto: cuál vale.
  Widget _askMixed(BuildContext context, Interpretation interpretation) {
    void drop(TextPartKind kind) {
      final part = _interpretation.partOf(kind);
      if (part == null) return;
      final text = InputInterpreterService.removePart(_controller.text, part);
      _controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
      _onText();
    }

    final date = interpretation.partOf(TextPartKind.date)!.text;
    return Padding(
      padding: EdgeInsets.only(top: context.px(7)),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: context.px(6),
        runSpacing: context.px(5),
        children: [
          FieldOption(key: const ValueKey('mixed-routine'), icon: Icons.repeat_rounded, color: routineColor, text: interpretation.rule!.label, onTap: () => drop(TextPartKind.date)),
          FieldOption(key: const ValueKey('mixed-day'), icon: Icons.event_rounded, text: 'Solo $date', onTap: () => drop(TextPartKind.routine)),
        ],
      ),
    );
  }

  Widget _bar(BuildContext context, MoodyColors moody, Task draft) {
    final ready = _missingFields(draft, _ruleOf(_interpretation)).isEmpty;
    final base = AppSurfaces.raised(context, radius: context.px(24), depth: 6);
    return AnimatedContainer(
      key: const ValueKey('task-input-bar'),
      duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
      // El borde fino de vidrio; con un tipo elegido, su color y su luz.
      decoration: base.copyWith(
        boxShadow: _chosen == null || !_active ? base.boxShadow : [...?base.boxShadow, BoxShadow(color: _kind.color.withValues(alpha: moody.isDark ? .38 : .3), blurRadius: context.px(22), spreadRadius: -context.px(4))],
        border: _chosen != null && _active ? Border.all(color: _kind.color.withValues(alpha: .45), width: 1.2) : Border.all(color: moody.isDark ? Colors.white.withValues(alpha: .16) : AppColors.electricBlue.withValues(alpha: .18), width: 1.2)),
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
                    child: TypeToggle(kind: _kind, onChoose: (kind) {
                      _beforeRange = null;
                      _choose(kind);
                    }, notes: !widget.onlyRoutines),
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
                  // Sin autocompletar: en el navegador escribía el texto de ayuda encima.
                  autofillHints: null,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _submit(),
                  onTapOutside: (_) => _focusNode.unfocus(),
                  onChanged: (_) => _onText(),
                  style: AppText.body.copyWith(color: moody.textPrimary, fontSize: context.px(11.5)),
                  decoration: InputDecoration(
                    hintText: _kind == EntryKind.note ? 'Escribe tu nota' : (widget.onlyRoutines ? 'Almuerzo cada día a las 12' : kInputHint),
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
