// Qué hace: 2 · Las variables de la barra en círculos: fecha y hora, categoría,
//   importancia, satisfacción y fija.
// Usado por: pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/crear/componentes/barra_de_crear.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/calendario.dart, comun/componentes/ruedas_de_hora.dart,
//   comun/diseno/escala.dart, comun/diseno/tema.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart, modelos/rutina.dart,
//   pantallas/crear/componentes/burbuja_de_fecha_y_hora.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/opciones_y_circulos.dart,
//   servicios/formato_de_hora.dart, servicios/vibracion.dart, paquete provider
import '../../../modelos/rutina.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/componentes/ruedas_de_hora.dart';
import '../../../comun/componentes/calendario.dart';
import 'package:flutter/material.dart';
import '../../../estado/controlador_de_la_app.dart';
import 'package:provider/provider.dart';


import '../../../comun/diseno/escala.dart';

import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';
import 'campos_y_selectores.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import 'burbuja_de_fecha_y_hora.dart';
import 'opciones_y_circulos.dart';

/// Variables de la barra de creación como círculos pequeños.
///
/// Primero los cuatro obligatorios (cuándo, categoría, prioridad y cómo se
/// siente), luego, tras una línea, los opcionales en gris (duración, energía y,
/// en los eventos, si se puede mover). Tocar un círculo despliega debajo una
/// fila pequeña de opciones; al elegir, el círculo se convierte en una píldora
/// de color con el valor. Lo que se escribe en el texto también los llena.
class FieldCircles extends StatefulWidget {
  const FieldCircles({
    super.key,
    required this.task,
    required this.onChanged,
    required this.categories,
    this.now,
    this.durationUnknown = false,
    this.onDurationUnknown,
    this.missing = const {},
    this.onClearWhen,
    this.onClearTime,
    this.onClearDuration,
    this.onlyCategory = false,
    this.rule,
    this.onRule,
    this.alwaysRoutine = false,
  });

  /// Cada cuánto se repite; `null` si no es una rutina.
  final RoutineRule? rule;

  /// Cambia la regla (`null` deja de repetirse). Sin él, no hay rutinas.
  final ValueChanged<RoutineRule?>? onRule;

  /// No se puede dejar de repetir.
  final bool alwaysRoutine;

  /// Una nota: solo se le puede poner la categoría.
  final bool onlyCategory;

  /// Las ✕ de la hora y de la duración: cada una borra solo lo suyo.
  final VoidCallback? onClearTime;
  final VoidCallback? onClearDuration;


  final Task task;

  /// La ✕ del día: borra el valor y lo escrito.
  final VoidCallback? onClearWhen;

  final void Function(TaskField field, Task updated) onChanged;
  final List<String> categories;
  final DateTime? now;
  final bool durationUnknown;
  final ValueChanged<bool>? onDurationUnknown;

  /// Grupos con datos obligatorios pendientes; se resaltan.
  final Set<FieldGroup> missing;

  @override
  State<FieldCircles> createState() => _FieldCirclesState();
}

enum _Circle { when, time, category, priority, satisfaction, duration, flexibility }

class _FieldCirclesState extends State<FieldCircles> {
  _Circle? _open;

  /// «Otro día»: el calendario, ahí mismo.
  bool _calendar = false;

  /// Los números del mes (1–31), a la vista.
  bool _monthDays = false;

  Task get task => widget.task;

  DateTime get _today {
    final value = widget.now ?? DateTime.now();
    return DateTime(value.year, value.month, value.day);
  }

  void _toggle(_Circle circle) {
    final opening = _open != circle;
    setState(() {
      _open = opening ? circle : null;
      _calendar = false;
    });
    // Las ruedas muestran una hora: esa es la que queda mientras no se mueva.
    if (opening && circle == _Circle.time && !task.allDay) _startTime();
  }

  void _startTime() {
    final now = widget.now ?? DateTime.now();
    final hour = task.scheduledHour;
    final start = hour == null ? ((now.hour * 60 + now.minute) ~/ 30 + 1) * 30 % (24 * 60) : hour * 60 + (task.scheduledMinute ?? 0);
    if (hour == null) _setStart(start);
    if (task.isEvent && !task.hasKnownDuration) widget.onChanged(TaskField.endTime, task.copyWith(scheduledHour: start ~/ 60, scheduledMinute: start % 60, scheduledDate: task.scheduledDate ?? _today, durationMinutes: 60));
  }

  void _setStart(int minute) => _set(TaskField.time, task.copyWith(scheduledHour: minute ~/ 60, scheduledMinute: minute % 60, scheduledDate: task.scheduledDate ?? _today), close: false);

  /// Terminar antes de empezar significa que acaba al día siguiente.
  void _setEnd(int minute) {
    final start = (task.scheduledHour ?? 9) * 60 + (task.scheduledMinute ?? 0);
    final length = (minute - start) % (24 * 60);
    _set(TaskField.endTime, task.copyWith(durationMinutes: length == 0 ? 5 : length), close: false);
  }

  void _close() => setState(() => _open = null);

  void _set(TaskField field, Task updated, {bool close = true}) {
    widget.onChanged(field, updated);
    if (close) _close();
  }

  void _setDuration(int? minutes, {bool close = true}) {
    widget.onDurationUnknown?.call(minutes == null);
    _set(TaskField.duration, minutes == null ? task.copyWith(clearDurationMinutes: true) : task.copyWith(durationMinutes: minutes), close: close);
  }

  // --- Construcción -----------------------------------------------------------

  @override
  Widget build(BuildContext context) => _composerLayout(context);

  /// C1–C5: una sola burbuja con el día, la hora y la duración (cada parte
  /// con su ✕) y, debajo, solo los iconos. Al abrir un selector, ocupa el
  /// lugar de los iconos y se cierra con «Listo» (C1b).
  Widget _composerLayout(BuildContext context) {
    final moody = context.moody;
    final missing = widget.missing;
    final isEvent = task.isEvent;
    final satisfaction = SatisfactionLevel.of(task);
    final category = task.category;
    final date = task.scheduledDate;
    final rule = widget.rule;
    final hour = task.scheduledHour;
    String? time;
    if (task.allDay) {
      time = 'Todo el día';
    } else if (hour != null) {
      final minute = task.scheduledMinute ?? 0;
      time = TimeFormat.parts(hour, minute);
      if (isEvent && task.hasKnownDuration) {
        final end = (hour * 60 + minute + task.durationMinutes!) % (24 * 60);
        time = '$time–${TimeFormat.parts(end ~/ 60, end % 60)}';
      } else if (isEvent) {
        time = '$time – fin';
      }
    }
    final duration = task.hasKnownDuration ? formatDuration(task.durationMinutes!) : (widget.durationUnknown ? 'No lo sé' : null);
    final whenMissing = missing.contains(FieldGroup.time);
    final segments = <WhenSegment>[
      WhenSegment(
        key: const ValueKey('field-when'),
        icon: rule != null ? Icons.repeat_rounded : Icons.calendar_today_rounded,
        text: rule != null ? rule.short : (date == null ? '+ día' : TaskLabels.day(date, today: widget.now)),
        empty: rule != null ? rule.isEmpty : date == null,
        missing: whenMissing && (rule != null ? rule.isEmpty : date == null),
        glow: rule != null && !rule.isEmpty,
        open: _open == _Circle.when,
        onTap: () => _toggle(_Circle.when),
        clearKey: const ValueKey('field-when-clear'),
        color: rule != null ? routineColor : AppColors.electricBlue,
        onClear: rule != null || date == null || widget.onClearWhen == null
            ? null
            : () {
                setState(() => _open = null);
                widget.onClearWhen!();
              },
      ),
      WhenSegment(
        key: const ValueKey('field-when-time'),
        icon: Icons.schedule_rounded,
        text: time ?? '+ hora',
        empty: time == null,
        missing: whenMissing && isEvent && (time == null || (!task.allDay && !task.hasKnownDuration)),
        open: _open == _Circle.time,
        onTap: () => _toggle(_Circle.time),
        clearKey: const ValueKey('field-time-clear'),
        color: AppColors.leafDeep,
        onClear: time == null ? null : widget.onClearTime ?? () => _set(TaskField.time, task.copyWith(clearScheduledHour: true, clearScheduledMinute: true, allDay: false, clearDurationMinutes: isEvent)),
      ),
      if (!task.allDay)
        WhenSegment(
          key: const ValueKey('field-duration'),
          text: duration ?? '+ duración',
          empty: duration == null,
          icon: Icons.timelapse_rounded,
          color: _durationColor(context),
          open: _open == _Circle.duration,
          onTap: () => _toggle(_Circle.duration),
          clearKey: const ValueKey('field-duration-clear'),
          onClear: duration == null || isEvent ? null : widget.onClearDuration ?? () => _setDuration(null),
        ),
    ];
    final icons = <Widget>[
      FieldIconCircle(
        key: const ValueKey('field-category'),
        icon: category == null ? Icons.sell_rounded : TaskLabels.categoryIcon(category),
        tooltip: category ?? 'Categoría',
        color: category == null ? null : TaskLabels.categoryColor(category),
        missing: missing.contains(FieldGroup.category),
        open: _open == _Circle.category,
        onTap: () => _toggle(_Circle.category),
      ),
      FieldIconCircle(
        key: const ValueKey('field-priority'),
        icon: Icons.flag_rounded,
        tooltip: task.importance == null ? 'Importancia' : 'Importancia ${TaskLabels.priority(task.importance).toLowerCase()}',
        color: task.importance == null ? null : AppColors.priority(task.importance),
        missing: missing.contains(FieldGroup.priority),
        open: _open == _Circle.priority,
        onTap: () => _toggle(_Circle.priority),
      ),
      FieldIconCircle(
        key: const ValueKey('field-satisfaction'),
        icon: satisfaction?.icon ?? Icons.sentiment_satisfied_alt_rounded,
        tooltip: satisfaction?.label ?? '¿Cómo te sientes con ella?',
        color: satisfaction?.color,
        missing: missing.contains(FieldGroup.satisfaction),
        open: _open == _Circle.satisfaction,
        onTap: () => _toggle(_Circle.satisfaction),
      ),
      // Una rutina, también si es tarea, se puede dejar fija o flexible.
      if (isEvent || rule != null)
        FieldIconCircle(
          key: const ValueKey('field-flexibility'),
          icon: task.isFixed ? Icons.lock_rounded : Icons.open_with_rounded,
          tooltip: task.isFixed ? 'Fija' : 'Flexible',
          color: task.isFixed ? AppColors.blueShade : AppColors.leafDeep,
          optional: true,
          open: _open == _Circle.flexibility,
          onTap: () => _toggle(_Circle.flexibility),
        ),
    ];
    final duration220 = AppMotion.duration(context, const Duration(milliseconds: 220));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!task.isNote && !widget.onlyCategory)
          Center(
            child: WhenBubble(key: const ValueKey('field-row'), segments: segments),
          ),
        AnimatedSize(
          duration: duration220,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
            // Lo que se va no ocupa sitio: el cuadro se contrae de una vez.
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [
                for (final old in previous) Positioned(top: 0, left: 0, right: 0, child: old),
                ?current,
              ],
            ),
            child: _open == null
                ? Padding(
                    key: const ValueKey('options-closed'),
                    padding: EdgeInsets.only(top: context.px(8)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (i, icon) in (widget.onlyCategory ? icons.take(1) : icons).indexed) ...[if (i > 0) SizedBox(width: context.px(8)), icon],
                      ],
                    ),
                  )
                : Padding(
                    key: ValueKey('options-${_open!.name}'),
                    padding: EdgeInsets.only(top: context.px(8)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _options(context, _open!),
                        // RE6: solo si la persona lo pidió en Progreso.
                        if (_open == _Circle.duration && context.read<AppController?>()?.durationReminderFor(category) != null)
                          Padding(
                            padding: EdgeInsets.only(top: context.px(4)),
                            child: Text(
                              '$category suele tomarte un ${context.read<AppController?>()!.durationReminderFor(category)} % más.',
                              key: const ValueKey('duration-reminder'),
                              textAlign: TextAlign.center,
                              style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(9.5)),
                            ),
                          ),
                        // Las variables se cierran solas al elegir.
                        if (_open == _Circle.when || _open == _Circle.time || _open == _Circle.duration) SizedBox(height: context.px(9)),
                        if (_open == _Circle.when || _open == _Circle.time || _open == _Circle.duration) Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                          if (_open == _Circle.when && widget.onRule != null && !widget.alwaysRoutine)
                            TextButton(
                              key: const ValueKey('routine-toggle'),
                              onPressed: () {
                                setState(() => _calendar = _monthDays = false);
                                widget.onRule!(rule != null ? null : RoutineRule(weekdays: [(date ?? _today).weekday]));
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(rule != null ? Icons.close_rounded : Icons.repeat_rounded, size: context.px(11), color: routineColor),
                                  SizedBox(width: context.px(3)),
                                  Flexible(child: Text(rule != null ? 'Cancelar rutina' : 'Rutinario', style: AppText.pill.copyWith(color: routineColor, fontSize: context.px(10.5)))),
                                ],
                              ),
                            ),
                          TextButton(
                            key: const ValueKey('options-done'),
                            onPressed: _close,
                            child: Text(
                              'Listo',
                              style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(10.5)),
                            ),
                          ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _options(BuildContext context, _Circle circle) {
    final moody = context.moody;
    Widget row(List<Widget> children) => LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(width: context.px(5)), children[i]],
            ],
          ),
        ),
      ),
    );
    // Dos filas: cada opción va a la más corta. Si pasan un poco del ancho se
    // encogen; si son muchas más, se desplazan.
    Widget rows(List<FieldOption> options) {
      final lines = [<Widget>[], <Widget>[]];
      final widths = [0.0, 0.0];
      for (final option in options) {
        final at = widths[0] <= widths[1] ? 0 : 1;
        if (lines[at].isNotEmpty) lines[at].add(SizedBox(width: context.px(5)));
        lines[at].add(option);
        widths[at] += context.px(option.text.length * 5.4 + 40);
      }
      final both = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: lines[0]),
          SizedBox(height: context.px(5)),
          Row(mainAxisSize: MainAxisSize.min, children: lines[1]),
        ],
      );
      return LayoutBuilder(
        builder: (context, box) {
          if ((widths[0] > widths[1] ? widths[0] : widths[1]) <= box.maxWidth * 1.3) return Center(child: FittedBox(fit: BoxFit.scaleDown, child: both));
          return SingleChildScrollView(scrollDirection: Axis.horizontal, child: both);
        },
      );
    }

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 4, top: 2),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10.5), fontWeight: FontWeight.w800),
      ),
    );
    switch (circle) {
      case _Circle.when when widget.rule != null:
        return _routineOptions(context, widget.rule!);
      case _Circle.when:
        final date = task.scheduledDate;
        DateTime day(int offset) => DateTime(_today.year, _today.month, _today.day + offset);
        final quick = [(day(0), 'Hoy', 'when-today'), (day(1), 'Mañana', 'when-tomorrow'), (day(2), 'Pasado mañana', 'when-after')];
        final custom = date != null && !quick.any((q) => q.$1 == date);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            rows([
              // Hoy y mañana arriba; pasado mañana y otro día abajo.
              for (final (value, text, key) in [quick[0], quick[2], quick[1]])
                FieldOption(
                  key: ValueKey(key),
                  text: text,
                  selected: date == value,
                  onTap: () => _set(TaskField.date, task.copyWith(scheduledDate: value)),
                ),
              FieldOption(
                key: const ValueKey('field-date'),
                icon: Icons.event_rounded,
                text: custom ? TaskLabels.day(date, today: widget.now) : 'Otro día',
                selected: custom || _calendar,
                onTap: () => setState(() => _calendar = !_calendar),
              ),
            ]),
            if (_calendar)
              Padding(
                padding: EdgeInsets.only(top: context.px(6)),
                child: MoodyCalendar(
                  selected: date,
                  today: _today,
                  onPick: (value) => _set(TaskField.date, task.copyWith(scheduledDate: value)),
                ),
              ),
          ],
        );
      case _Circle.time:
        final hour = task.scheduledHour;
        final start = (hour ?? 9) * 60 + (task.scheduledMinute ?? 0);
        final end = (start + (task.durationMinutes ?? 60)) % (24 * 60);
        Widget wheels(String text, String prefix, int minute, ValueChanged<int> onPick) => Column(
          children: [label(text), TimeWheels(keyPrefix: prefix, minute: minute, compact: isEventTask, onChanged: onPick)],
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!task.allDay)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: isEventTask
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          wheels('Empieza', 'field-start', start, _setStart),
                          SizedBox(width: context.px(8)),
                          wheels('Termina', 'field-end', end, _setEnd),
                        ],
                      )
                    : TimeWheels(keyPrefix: 'field-time', minute: start, onChanged: _setStart),
              ),
            if (isEventTask) ...[
              SizedBox(height: context.px(6)),
              row([
                FieldOption(
                  key: const ValueKey('field-all-day'),
                  icon: Icons.wb_sunny_rounded,
                  text: 'Todo el día',
                  selected: task.allDay,
                  onTap: () => _set(TaskField.allDay, task.copyWith(allDay: !task.allDay), close: false),
                ),
              ]),
            ],
          ],
        );
      case _Circle.category:
        return rows([
          for (final name in widget.categories)
            FieldOption(
              key: ValueKey('category-$name'),
              icon: TaskLabels.categoryIcon(name),
              color: TaskLabels.categoryColor(name),
              text: name,
              selected: task.category == name,
              onTap: () => _set(TaskField.category, task.category == name ? task.copyWith(clearCategory: true) : task.copyWith(category: name)),
            ),
        ]);
      case _Circle.priority:
        return row([
          for (final level in const [3, 2, 1])
            FieldOption(
              key: ValueKey('priority-$level'),
              icon: Icons.flag_rounded,
              color: AppColors.priority(level),
              text: TaskLabels.priority(level),
              selected: task.importance == level,
              onTap: () => _set(TaskField.priority, Task.fromJson({...task.toJson(), 'importance': level})),
            ),
        ]);
      case _Circle.satisfaction:
        return rows([
          for (final level in SatisfactionLevel.values)
            FieldOption(
              key: ValueKey('satisfaction-${level.name}'),
              icon: level.icon,
              color: level.color,
              text: level.label,
              selected: SatisfactionLevel.of(task) == level,
              onTap: () => _set(TaskField.satisfaction, Task.fromJson({...task.toJson(), 'satisfaction': level.score, 'mood': level.mood.name})),
            ),
        ]);
      case _Circle.duration:
        return Center(
          child: DurationWheels(
            key: const ValueKey('duration-inline'),
            minutes: task.durationMinutes,
            onChanged: (minutes) => isEventTask ? _set(TaskField.endTime, task.copyWith(durationMinutes: minutes ?? 5), close: false) : _setDuration(minutes, close: false),
          ),
        );
      case _Circle.flexibility:
        return row([
          for (final (fixed, text, key, icon) in const [(true, 'Obligatoria', 'flex-fixed', Icons.lock_rounded), (false, 'Flexible', 'flex-flexible', Icons.open_with_rounded)])
            FieldOption(
              key: ValueKey(key),
              icon: icon,
              text: text,
              selected: task.isFixed == fixed,
              onTap: () => _set(TaskField.flexibility, task.copyWith(schedulingFlexibility: fixed ? TaskSchedulingFlexibility.fixed : TaskSchedulingFlexibility.reprogrammable)),
            ),
        ]);
    }
  }

  /// Lunes a domingo y, aparte, los números del mes. Se pueden juntar.
  Widget _routineOptions(BuildContext context, RoutineRule rule) {
    final moody = context.moody;
    Set<int> toggled(Set<int> from, int value) => from.contains(value) ? ({...from}..remove(value)) : {...from, value};
    Widget dot(Key key, String text, bool on, double size, VoidCallback onTap) => InkResponse(
      key: key,
      radius: size * .7,
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: on ? routineColor : moody.surfaceSunken),
        child: Text(text, style: AppText.pill.copyWith(color: on ? Colors.white : moody.textSecondary, fontSize: context.px(9.5))),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, letter) in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'].indexed)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.px(2)),
                  child: dot(ValueKey('routine-day-${i + 1}'), letter, rule.weekdays.contains(i + 1), context.px(25), () => widget.onRule!(RoutineRule(weekdays: toggled(rule.weekdays, i + 1), monthDays: rule.monthDays))),
                ),
            ],
          ),
        ),
        SizedBox(height: context.px(6)),
        FieldOption(
          key: const ValueKey('routine-month-days'),
          icon: Icons.event_rounded,
          color: routineColor,
          text: rule.monthDays.isEmpty ? 'Días del mes' : 'Día ${(rule.monthDays.toList()..sort()).join(', ')}',
          selected: rule.monthDays.isNotEmpty || _monthDays,
          onTap: () => setState(() => _monthDays = !_monthDays),
        ),
        if (_monthDays)
          Padding(
            padding: EdgeInsets.only(top: context.px(6)),
            child: Column(
              key: const ValueKey('routine-numbers'),
              children: [
                for (var start = 1; start <= 31; start += 8)
                  Padding(
                    padding: EdgeInsets.only(bottom: context.px(2)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var n = start; n < start + 8 && n <= 31; n++)
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: context.px(1)),
                            child: dot(ValueKey('routine-number-$n'), '$n', rule.monthDays.contains(n), context.px(22), () => widget.onRule!(RoutineRule(weekdays: rule.weekdays, monthDays: toggled(rule.monthDays, n)))),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  bool get isEventTask => task.isEvent;

  /// El mismo amarillo de la duración en el texto, legible sobre claro.
  static Color _durationColor(BuildContext context) => context.moody.isDark ? AppColors.amber : const Color(0xFFFF8A1F);
}
