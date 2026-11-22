// Qué hace: Variables de la barra como círculos pequeños: cuándo, categoría,
//   prioridad y cómo te sientes; aparte y en gris, energía, duración y (eventos) si
//   se mueve. Al elegir queda el icono en su color; la fecha, la hora y la duración
//   muestran texto.
// Usado por: widgets/input_bar.dart, widgets/task_sheets.dart
// Depende de: models/task.dart, services/time_format.dart, theme/app_theme.dart,
//   widgets/task_fields.dart, widgets/ui_kit.dart
// Notas: Las opciones se despliegan debajo en una fila desplazable; la duración usa
//   una rueda con una X para borrar.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/task.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'task_fields.dart';
import 'ui_kit.dart';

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
    this.whenAsIcon = false,
  });

  final Task task;

  /// La X de la píldora de fecha y hora: borra el valor y lo escrito.
  final VoidCallback? onClearWhen;

  /// La fecha y hora solo como icono (cuando ya se lee en otra parte).
  final bool whenAsIcon;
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

enum _Circle { when, category, priority, satisfaction, duration, flexibility }

class _FieldCirclesState extends State<FieldCircles> {
  _Circle? _open;

  Task get task => widget.task;

  DateTime get _today {
    final value = widget.now ?? DateTime.now();
    return DateTime(value.year, value.month, value.day);
  }

  void _toggle(_Circle circle) => setState(() => _open = _open == circle ? null : circle);

  void _close() => setState(() => _open = null);

  void _set(TaskField field, Task updated, {bool close = true}) {
    widget.onChanged(field, updated);
    if (close) _close();
  }

  // --- Valores mostrados ------------------------------------------------------

  String? get _whenLabel {
    final date = task.scheduledDate;
    final hour = task.scheduledHour;
    if (date == null && hour == null && !task.allDay) return null;
    final minute = task.scheduledMinute ?? 0;
    String? time;
    if (hour != null) {
      time = TimeFormat.parts(hour, minute);
      // Con duración, el rango completo: «Hoy 18:00–23:00».
      if (task.hasKnownDuration) {
        final end = (hour * 60 + minute + task.durationMinutes!) % (24 * 60);
        time = '$time–${TimeFormat.parts(end ~/ 60, end % 60)}';
      }
    }
    final parts = [
      if (date != null) TaskLabels.day(date, today: widget.now),
      if (task.allDay) 'todo el día' else ?time,
    ];
    return parts.join(' ');
  }

  // --- Selectores que necesitan una ventana -----------------------------------

  Future<void> _pickDate() async {
    final picked = await showDateDialog(
      context,
      initial: task.scheduledDate ?? _today,
      first: _today.subtract(const Duration(days: 365)),
      allowNone: !task.isEvent,
    );
    if (picked == null) return;
    _set(
      TaskField.date,
      picked.cleared ? task.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true) : task.copyWith(scheduledDate: picked.date),
      close: false,
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimeDialog(
      context,
      title: task.isEvent ? 'Hora de inicio' : 'Hora',
      hour: task.scheduledHour,
      minute: task.scheduledMinute,
      allowNone: !task.isEvent,
    );
    if (picked == null) return;
    if (picked.cleared) {
      _set(TaskField.time, task.copyWith(clearScheduledHour: true, clearScheduledMinute: true));
      return;
    }
    final time = picked.time!;
    _set(
      TaskField.time,
      task.copyWith(scheduledHour: time.hour, scheduledMinute: time.minute, scheduledDate: task.scheduledDate ?? _today),
      close: task.isEvent ? false : true,
    );
  }

  Future<void> _pickEnd() async {
    final start = (task.scheduledHour ?? 9) * 60 + (task.scheduledMinute ?? 0);
    final currentEnd = task.hasKnownDuration ? start + task.durationMinutes! : start + 60;
    final picked = await showTimeDialog(context, title: 'Hora de fin', hour: (currentEnd ~/ 60) % 24, minute: currentEnd % 60);
    if (picked?.time == null) return;
    final end = picked!.time!.hour * 60 + picked.time!.minute;
    // Terminar antes de empezar significa que acaba al día siguiente.
    final minutes = end > start ? end - start : end + 24 * 60 - start;
    _set(TaskField.endTime, task.copyWith(durationMinutes: minutes));
  }

  Future<void> _pickDuration() async {
    final picked = await showDurationDialog(context, minutes: task.durationMinutes);
    if (picked == null) return;
    _setDuration(picked.cleared ? null : picked.minutes);
  }

  void _setDuration(int? minutes, {bool close = true}) {
    widget.onDurationUnknown?.call(minutes == null);
    _set(
      TaskField.duration,
      minutes == null ? task.copyWith(clearDurationMinutes: true) : task.copyWith(durationMinutes: minutes),
      close: close,
    );
  }

  // --- Construcción -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final missing = widget.missing;
    final isEvent = task.isEvent;
    final satisfaction = SatisfactionLevel.of(task);
    final category = task.category;
    final whenMissing = missing.contains(FieldGroup.time);

    final required = <Widget>[
      _Pill(
        key: const ValueKey('field-when'),
        icon: Icons.schedule_rounded,
        tooltip: 'Fecha y hora',
        value: _whenLabel,
        showText: !widget.whenAsIcon,
        color: AppColors.electricBlue,
        open: _open == _Circle.when,
        missing: whenMissing,
        onTap: () => _toggle(_Circle.when),
        onClear: widget.onClearWhen == null ? null : () {
          setState(() => _open = null);
          widget.onClearWhen!();
        },
        clearKey: const ValueKey('field-when-clear'),
      ),
      _Pill(
        key: const ValueKey('field-category'),
        icon: category == null ? Icons.sell_rounded : TaskLabels.categoryIcon(category),
        tooltip: 'Categoría',
        value: category,
        color: category == null ? AppColors.electricBlue : TaskLabels.categoryColor(category),
        open: _open == _Circle.category,
        missing: missing.contains(FieldGroup.category),
        onTap: () => _toggle(_Circle.category),
      ),
      _Pill(
        key: const ValueKey('field-priority'),
        icon: Icons.flag_rounded,
        tooltip: 'Prioridad',
        value: task.importance == null ? null : TaskLabels.priority(task.importance),
        color: task.importance == null ? AppColors.electricBlue : AppColors.priority(task.importance),
        open: _open == _Circle.priority,
        missing: missing.contains(FieldGroup.priority),
        onTap: () => _toggle(_Circle.priority),
      ),
      _Pill(
        key: const ValueKey('field-satisfaction'),
        icon: satisfaction?.icon ?? Icons.sentiment_satisfied_alt_rounded,
        tooltip: '¿Cómo te sientes con ella?',
        value: satisfaction?.label,
        color: satisfaction?.color ?? AppColors.electricBlue,
        open: _open == _Circle.satisfaction,
        missing: missing.contains(FieldGroup.satisfaction),
        onTap: () => _toggle(_Circle.satisfaction),
      ),
    ];
    final optional = <Widget>[
      if (!isEvent)
        _Pill(
          key: const ValueKey('field-duration'),
          icon: Icons.timelapse_rounded,
          tooltip: 'Duración (opcional)',
          value: task.hasKnownDuration ? formatDuration(task.durationMinutes!) : (widget.durationUnknown ? 'No lo sé' : null),
          showText: true,
          color: AppColors.cyan,
          optional: true,
          open: _open == _Circle.duration,
          onTap: () => _toggle(_Circle.duration),
        ),
      if (isEvent)
        _Pill(
          key: const ValueKey('field-flexibility'),
          icon: task.isFixed ? Icons.lock_rounded : Icons.open_with_rounded,
          tooltip: 'Si se puede mover (opcional)',
          value: task.isFixed ? 'Obligatoria' : 'Flexible',
          color: AppColors.blueShade,
          optional: true,
          open: _open == _Circle.flexibility,
          onTap: () => _toggle(_Circle.flexibility),
        ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Siempre en una sola línea, centrada; si no cabe, se desliza.
        LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            key: const ValueKey('field-row'),
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final pill in required) ...[pill, const SizedBox(width: 4)],
                  Container(width: 1, height: 22, margin: const EdgeInsets.symmetric(horizontal: 2), color: moody.stroke),
                  for (final pill in optional) ...[const SizedBox(width: 4), pill],
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SizeTransition(sizeFactor: animation, alignment: Alignment.topCenter, child: child),
            ),
            child: _open == null
                ? const SizedBox(key: ValueKey('options-closed'), width: double.infinity)
                : Padding(
                    key: ValueKey('options-${_open!.name}'),
                    padding: const EdgeInsets.only(top: 8),
                    child: _options(context, _open!),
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
              for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 6), children[i]],
            ],
          ),
        ),
      ),
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 4, top: 2),
      child: Text(text, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
    switch (circle) {
      case _Circle.when:
        final date = task.scheduledDate;
        DateTime day(int offset) => DateTime(_today.year, _today.month, _today.day + offset);
        final quick = [(day(0), 'Hoy', 'when-today'), (day(1), 'Mañana', 'when-tomorrow'), (day(2), 'Pasado mañana', 'when-after')];
        final custom = date != null && !quick.any((q) => q.$1 == date);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label('Día'),
            row([
              for (final (value, text, key) in quick)
                _Option(
                  key: ValueKey(key),
                  text: text,
                  selected: date == value,
                  onTap: () => _set(TaskField.date, task.copyWith(scheduledDate: value), close: false),
                ),
              _Option(
                key: const ValueKey('field-date'),
                icon: Icons.calendar_month_rounded,
                text: custom ? TaskLabels.day(date, today: widget.now) : 'Otro día',
                selected: custom,
                onTap: _pickDate,
              ),
              if (!isEventTask && date != null)
                _Option(
                  key: const ValueKey('when-none'),
                  text: 'Sin fecha',
                  onTap: () => _set(TaskField.date, task.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)),
                ),
            ]),
            label(task.isEvent ? 'Hora' : 'Hora (opcional)'),
            row([
              if (task.isEvent)
                _Option(
                  key: const ValueKey('field-all-day'),
                  icon: Icons.wb_sunny_rounded,
                  text: 'Todo el día',
                  selected: task.allDay,
                  onTap: () => _set(TaskField.allDay, task.copyWith(allDay: !task.allDay), close: false),
                ),
              if (!task.allDay)
                _Option(
                  key: const ValueKey('field-time'),
                  icon: Icons.schedule_rounded,
                  text: task.scheduledHour == null
                      ? (task.isEvent ? 'Inicio' : 'Elegir hora')
                      : '${task.isEvent ? 'Inicio ' : ''}${TimeFormat.parts(task.scheduledHour!, task.scheduledMinute ?? 0)}',
                  selected: task.scheduledHour != null,
                  onTap: _pickTime,
                ),
              if (task.isEvent && !task.allDay)
                _Option(
                  key: const ValueKey('field-end'),
                  icon: Icons.schedule_send_rounded,
                  text: task.scheduledHour == null || !task.hasKnownDuration
                      ? 'Fin'
                      : 'Fin ${TimeFormat.clockMinutes(((task.scheduledHour! * 60 + (task.scheduledMinute ?? 0)) + task.durationMinutes!) % (24 * 60))}',
                  selected: task.hasKnownDuration,
                  onTap: _pickEnd,
                ),
              if (!task.isEvent && task.scheduledHour != null)
                _Option(
                  key: const ValueKey('when-no-time'),
                  text: 'Sin hora',
                  onTap: () => _set(TaskField.time, task.copyWith(clearScheduledHour: true, clearScheduledMinute: true)),
                ),
            ]),
          ],
        );
      case _Circle.category:
        return row([
          for (final name in widget.categories)
            _Option(
              key: ValueKey('category-$name'),
              icon: TaskLabels.categoryIcon(name),
              color: TaskLabels.categoryColor(name),
              text: name,
              selected: task.category == name,
              onTap: () => _set(
                TaskField.category,
                task.category == name ? task.copyWith(clearCategory: true) : task.copyWith(category: name),
              ),
            ),
        ]);
      case _Circle.priority:
        return row([
          for (final level in const [3, 2, 1])
            _Option(
              key: ValueKey('priority-$level'),
              icon: Icons.flag_rounded,
              color: AppColors.priority(level),
              text: TaskLabels.priority(level),
              selected: task.importance == level,
              onTap: () => _set(TaskField.priority, Task.fromJson({...task.toJson(), 'importance': level})),
            ),
        ]);
      case _Circle.satisfaction:
        return row([
          for (final level in SatisfactionLevel.values)
            _Option(
              key: ValueKey('satisfaction-${level.name}'),
              icon: level.icon,
              color: level.color,
              text: level.label,
              selected: SatisfactionLevel.of(task) == level,
              onTap: () => _set(TaskField.satisfaction, Task.fromJson({...task.toJson(), 'satisfaction': level.score, 'mood': level.mood.name})),
            ),
        ]);
      case _Circle.duration:
        return _InlineDuration(
          minutes: task.durationMinutes,
          onChanged: (minutes) => _setDuration(minutes, close: false),
          onClear: () => _setDuration(null),
          onType: _pickDuration,
        );
      case _Circle.flexibility:
        return row([
          for (final (fixed, text, key, icon) in const [
            (true, 'Obligatoria', 'flex-fixed', Icons.lock_rounded),
            (false, 'Flexible', 'flex-flexible', Icons.open_with_rounded),
          ])
            _Option(
              key: ValueKey(key),
              icon: icon,
              text: text,
              selected: task.isFixed == fixed,
              onTap: () => _set(
                TaskField.flexibility,
                task.copyWith(schedulingFlexibility: fixed ? TaskSchedulingFlexibility.fixed : TaskSchedulingFlexibility.reprogrammable),
              ),
            ),
        ]);
    }
  }

  bool get isEventTask => task.isEvent;
}

/// Círculo gris sin valor o píldora de color con el valor elegido.
class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.value,
    required this.color,
    required this.open,
    required this.onTap,
    this.optional = false,
    this.missing = false,
    this.showText = false,
    this.onClear,
    this.clearKey,
  });

  /// Si hay valor, una X al final que lo borra.
  final VoidCallback? onClear;
  final Key? clearKey;

  /// Muestra el valor como texto (fecha, hora, duración). Lo demás se reconoce
  /// por el icono y su color.
  final bool showText;

  final IconData icon;
  final String tooltip;
  final String? value;
  final Color color;
  final bool open;
  final bool optional;
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final filled = value != null;
    final withText = filled && showText;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 220));
    final foreground = filled ? color : moody.textMuted.withValues(alpha: optional ? 0.55 : 1);
    return Tooltip(
      message: filled ? '$tooltip: $value' : tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            height: 34,
            constraints: const BoxConstraints(minWidth: 34),
            padding: EdgeInsets.symmetric(horizontal: withText ? 9 : 0),
            decoration: BoxDecoration(
              color: filled
                  ? color.withValues(alpha: 0.16)
                  : moody.surfaceSunken.withValues(alpha: optional ? 0.5 : 1),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: missing
                    ? AppColors.amber
                    : open
                    ? (filled ? color : AppColors.electricBlue).withValues(alpha: 0.7)
                    : Colors.transparent,
                width: 1.4,
              ),
            ),
            child: AnimatedSize(
              duration: duration,
              curve: Curves.easeOutCubic,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!withText) const SizedBox(width: 8),
                  Icon(icon, size: filled && !withText ? 19 : 17, color: foreground),
                  if (withText) ...[
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 170),
                      child: Text(
                        value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 12),
                      ),
                    ),
                    if (onClear != null)
                      Semantics(
                        button: true,
                        label: 'Quitar $tooltip',
                        child: GestureDetector(
                          key: clearKey,
                          behavior: HitTestBehavior.opaque,
                          onTap: onClear,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Icon(Icons.close_rounded, size: 16, color: moody.textSecondary),
                          ),
                        ),
                      ),
                  ] else
                    const SizedBox(width: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opción pequeña dentro de la fila desplegada.
class _Option extends StatelessWidget {
  const _Option({super.key, required this.text, required this.onTap, this.icon, this.color, this.selected = false});

  final String text;
  final IconData? icon;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final accent = color ?? AppColors.electricBlue;
    return Material(
      color: selected ? accent.withValues(alpha: 0.16) : moody.surfaceSunken,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 15, color: accent), const SizedBox(width: 5)],
              Text(
                text,
                style: AppText.pill.copyWith(
                  color: moody.textPrimary,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rueda pequeña de horas y minutos (de 5 en 5) que guarda al moverse, con una
/// X para borrar y la opción de escribirla.
class _InlineDuration extends StatefulWidget {
  const _InlineDuration({required this.minutes, required this.onChanged, required this.onClear, required this.onType});

  final int? minutes;
  final ValueChanged<int?> onChanged;
  final VoidCallback onClear;
  final VoidCallback onType;

  @override
  State<_InlineDuration> createState() => _InlineDurationState();
}

class _InlineDurationState extends State<_InlineDuration> {
  late int _hours = (widget.minutes ?? 0) ~/ 60;
  late int _minutes = ((widget.minutes ?? 0) % 60) ~/ 5 * 5;
  late final _hourController = FixedExtentScrollController(initialItem: _hours);
  late final _minuteController = FixedExtentScrollController(initialItem: _minutes ~/ 5);

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  void _emit() {
    final total = _hours * 60 + _minutes;
    widget.onChanged(total == 0 ? null : total);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    TextStyle style() => AppText.body.copyWith(color: moody.textPrimary, fontSize: 15);
    Widget wheel(FixedExtentScrollController controller, int count, String Function(int) label, ValueChanged<int> onSelected, String key) => SizedBox(
      width: 74,
      height: 96,
      child: CupertinoPicker(
        key: ValueKey(key),
        scrollController: controller,
        itemExtent: 30,
        selectionOverlay: CupertinoPickerDefaultSelectionOverlay(background: AppColors.cyan.withValues(alpha: 0.12)),
        onSelectedItemChanged: onSelected,
        children: [for (var i = 0; i < count; i++) Center(child: Text(label(i), style: style()))],
      ),
    );
    return Row(
      key: const ValueKey('duration-inline'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        wheel(_hourController, 16, (i) => '$i h', (i) {
          _hours = i;
          _emit();
        }, 'duration-hours-inline'),
        wheel(_minuteController, 12, (i) => '${i * 5} min', (i) {
          _minutes = i * 5;
          _emit();
        }, 'duration-minutes-inline'),
        const SizedBox(width: 4),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const ValueKey('duration-clear'),
              tooltip: 'Borrar duración',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                _hourController.jumpToItem(0);
                _minuteController.jumpToItem(0);
                widget.onClear();
              },
              icon: Icon(Icons.close_rounded, color: moody.textMuted),
            ),
            IconButton(
              key: const ValueKey('duration-other'),
              tooltip: 'Escribirla',
              visualDensity: VisualDensity.compact,
              onPressed: widget.onType,
              icon: Icon(Icons.keyboard_rounded, color: moody.textMuted, size: 20),
            ),
          ],
        ),
      ],
    );
  }
}
