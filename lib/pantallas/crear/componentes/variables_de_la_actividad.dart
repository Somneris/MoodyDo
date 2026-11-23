// Qué hace: 2 · Las variables de la barra en círculos: fecha y hora, categoría,
//   importancia, satisfacción y fija.
// Usado por: pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/crear/componentes/barra_de_crear.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   modelos/actividad.dart,
//   pantallas/crear/componentes/burbuja_de_fecha_y_hora.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/opciones_y_circulos.dart,
//   servicios/formato_de_hora.dart, paquete provider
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
  });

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

  // --- Selectores que necesitan una ventana -----------------------------------

  Future<void> _pickDate() async {
    final picked = await showDateDialog(context, initial: task.scheduledDate ?? _today, first: _today.subtract(const Duration(days: 365)), allowNone: !task.isEvent);
    if (picked == null) return;
    _set(TaskField.date, picked.cleared ? task.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true) : task.copyWith(scheduledDate: picked.date), close: false);
  }

  Future<void> _pickTime() async {
    final picked = await showTimeDialog(context, title: task.isEvent ? 'Hora de inicio' : 'Hora', hour: task.scheduledHour, minute: task.scheduledMinute, allowNone: !task.isEvent);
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
      }
    }
    final duration = task.hasKnownDuration ? formatDuration(task.durationMinutes!) : (widget.durationUnknown ? 'No lo sé' : null);
    final whenMissing = missing.contains(FieldGroup.time);
    final segments = <WhenSegment>[
      WhenSegment(
        key: const ValueKey('field-when'),
        icon: Icons.calendar_today_rounded,
        text: date == null ? '+ día' : TaskLabels.day(date, today: widget.now),
        empty: date == null,
        missing: whenMissing && date == null,
        open: _open == _Circle.when,
        onTap: () => _toggle(_Circle.when),
        clearKey: const ValueKey('field-when-clear'),
        color: AppColors.electricBlue,
        onClear: date == null || widget.onClearWhen == null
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
        missing: whenMissing && isEvent && time == null,
        onTap: () => _toggle(_Circle.when),
        clearKey: const ValueKey('field-time-clear'),
        color: AppColors.leafDeep,
        onClear: time == null ? null : widget.onClearTime ?? () => _set(TaskField.time, task.copyWith(clearScheduledHour: true, clearScheduledMinute: true, allDay: false, clearDurationMinutes: isEvent)),
      ),
      if (isEvent && task.hasKnownDuration && !task.allDay) WhenSegment(text: '$duration aprox', icon: Icons.timelapse_rounded, color: _durationColor(context)),
      if (!isEvent)
        WhenSegment(
          key: const ValueKey('field-duration'),
          text: duration ?? '+ duración',
          empty: duration == null,
          icon: Icons.timelapse_rounded,
          color: _durationColor(context),
          open: _open == _Circle.duration,
          onTap: () => _toggle(_Circle.duration),
          clearKey: const ValueKey('field-duration-clear'),
          onClear: duration == null ? null : widget.onClearDuration ?? () => _setDuration(null),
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
      if (isEvent)
        FieldIconCircle(
          key: const ValueKey('field-flexibility'),
          icon: task.isFixed ? Icons.lock_rounded : Icons.open_with_rounded,
          tooltip: task.isFixed ? 'Fija' : 'Flexible',
          color: task.isFixed ? AppColors.blueShade : null,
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
        if (!task.isNote)
          Center(
            child: WhenBubble(key: const ValueKey('field-row'), segments: segments),
          ),
        AnimatedSize(
          duration: duration220,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
            child: _open == null
                ? Padding(
                    key: const ValueKey('options-closed'),
                    padding: EdgeInsets.only(top: context.px(8)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (i, icon) in icons.indexed) ...[if (i > 0) SizedBox(width: context.px(8)), icon],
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
                        if (_open == _Circle.when || _open == _Circle.duration) Center(
                          child: TextButton(
                            key: const ValueKey('options-done'),
                            onPressed: _close,
                            child: Text(
                              'Listo',
                              style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(10.5)),
                            ),
                          ),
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
              for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 6), children[i]],
            ],
          ),
        ),
      ),
    );
    // Dos filas, para que se vean casi todas de una vez.
    Widget rows(List<Widget> children) {
      if (children.length < 4) return row(children);
      final half = (children.length + 1) ~/ 2;
      Widget line(Iterable<Widget> items) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [for (final (i, item) in items.indexed) ...[if (i > 0) const SizedBox(width: 6), item]],
      );
      return LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Column(children: [line(children.take(half)), const SizedBox(height: 6), line(children.skip(half))]),
          ),
        ),
      );
    }

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 4, top: 2),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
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
                FieldOption(
                  key: ValueKey(key),
                  text: text,
                  selected: date == value,
                  onTap: () => _set(TaskField.date, task.copyWith(scheduledDate: value), close: false),
                ),
              FieldOption(
                key: const ValueKey('field-date'),
                icon: Icons.calendar_month_rounded,
                text: custom ? TaskLabels.day(date, today: widget.now) : 'Otro día',
                selected: custom,
                onTap: _pickDate,
              ),
              if (!isEventTask && date != null)
                FieldOption(
                  key: const ValueKey('when-none'),
                  text: 'Sin fecha',
                  onTap: () => _set(TaskField.date, task.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)),
                ),
            ]),
            label(task.isEvent ? 'Hora' : 'Hora (opcional)'),
            row([
              if (task.isEvent)
                FieldOption(
                  key: const ValueKey('field-all-day'),
                  icon: Icons.wb_sunny_rounded,
                  text: 'Todo el día',
                  selected: task.allDay,
                  onTap: () => _set(TaskField.allDay, task.copyWith(allDay: !task.allDay), close: false),
                ),
              if (!task.allDay)
                FieldOption(
                  key: const ValueKey('field-time'),
                  icon: Icons.schedule_rounded,
                  text: task.scheduledHour == null ? (task.isEvent ? 'Inicio' : 'Elegir hora') : '${task.isEvent ? 'Inicio ' : ''}${TimeFormat.parts(task.scheduledHour!, task.scheduledMinute ?? 0)}',
                  selected: task.scheduledHour != null,
                  onTap: _pickTime,
                ),
              if (task.isEvent && !task.allDay)
                FieldOption(
                  key: const ValueKey('field-end'),
                  icon: Icons.schedule_send_rounded,
                  text: task.scheduledHour == null || !task.hasKnownDuration
                      ? 'Fin'
                      : 'Fin ${TimeFormat.clockMinutes(((task.scheduledHour! * 60 + (task.scheduledMinute ?? 0)) + task.durationMinutes!) % (24 * 60))}',
                  selected: task.hasKnownDuration,
                  onTap: _pickEnd,
                ),
              if (!task.isEvent && task.scheduledHour != null)
                FieldOption(key: const ValueKey('when-no-time'), text: 'Sin hora', onTap: () => _set(TaskField.time, task.copyWith(clearScheduledHour: true, clearScheduledMinute: true))),
            ]),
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
        return row([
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
        return InlineDuration(minutes: task.durationMinutes, onChanged: (minutes) => _setDuration(minutes, close: false), onClear: () => _setDuration(null), onType: _pickDuration);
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

  bool get isEventTask => task.isEvent;

  /// El mismo amarillo de la duración en el texto, legible sobre claro.
  static Color _durationColor(BuildContext context) => context.moody.isDark ? AppColors.amber : const Color(0xFFB87400);
}
