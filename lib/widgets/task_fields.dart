// Qué hace: Variables de una actividad en una fila fija (fecha, hora, duración,
//   prioridad, etc.), categorías con color e icono, satisfacción visual y ventanas
//   pequeñas de selección.
// Usado por: screens/profile_screen.dart, widgets/day_timeline.dart,
//   widgets/field_circles.dart, widgets/input_bar.dart, widgets/moody_dialogs.dart,
//   widgets/preference_editors.dart, widgets/recommendation_panel.dart,
//   widgets/routine_editor.dart, widgets/task_sheets.dart
// Depende de: models/task.dart, services/time_format.dart, theme/app_theme.dart,
//   widgets/ui_kit.dart
// Notas: Lo usan la barra de creación y el detalle.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/task.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Campos editables de una tarea o evento.
enum TaskField { category, date, time, endTime, allDay, duration, priority, energy, satisfaction, flexibility, deadline }

/// Grupos de controles que se despliegan al tocar su icono.
enum FieldGroup { category, time, energy, priority, satisfaction }

/// Satisfacción esperada: guarda la escala 1–5 del puntaje y el ánimo que ajusta
/// el costo de energía.
enum SatisfactionLevel {
  enjoy('Me entusiasma', 5, Mood.happy, Icons.sentiment_very_satisfied_rounded, AppColors.leaf),
  neutral('Me da igual', 3, Mood.neutral, Icons.sentiment_neutral_rounded, AppColors.electricBlue),
  hard('Me cuesta', 1, Mood.tired, Icons.sentiment_dissatisfied_rounded, AppColors.flame);

  const SatisfactionLevel(this.label, this.score, this.mood, this.icon, this.color);

  final String label;
  final int score;
  final Mood mood;
  final IconData icon;
  final Color color;

  static SatisfactionLevel? of(Task task) {
    final score = task.satisfaction;
    if (score != null) {
      return score >= 4
          ? enjoy
          : score == 3
          ? neutral
          : hard;
    }
    return switch (task.mood) {
      Mood.happy || Mood.fun => enjoy,
      Mood.neutral => neutral,
      Mood.tired || Mood.stressed => hard,
      null => null,
    };
  }
}

/// Demanda de energía estimada; se guarda en `Task.complexity`.
enum EnergyDemand {
  low('Poca', 1),
  medium('Media', 3),
  high('Mucha', 5);

  const EnergyDemand(this.label, this.complexity);

  final String label;
  final int complexity;

  static EnergyDemand? of(Task task) {
    final value = task.complexity;
    if (value == null) return null;
    return value <= 2
        ? low
        : value == 3
        ? medium
        : high;
  }
}

/// Copia un campo de [source] a [target], incluido el caso de "sin valor".
Task applyTaskField(Task target, Task source, TaskField field) => switch (field) {
  TaskField.category => source.category == null ? target.copyWith(clearCategory: true) : target.copyWith(category: source.category),
  TaskField.date =>
    source.scheduledDate == null
        ? target.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)
        : target.copyWith(scheduledDate: source.scheduledDate),
  TaskField.time =>
    source.scheduledHour == null
        ? target.copyWith(clearScheduledHour: true, clearScheduledMinute: true)
        : target.copyWith(
            scheduledHour: source.scheduledHour,
            scheduledMinute: source.scheduledMinute ?? 0,
            scheduledDate: target.scheduledDate ?? source.scheduledDate,
          ),
  TaskField.duration || TaskField.endTime =>
    source.durationMinutes == null ? target.copyWith(clearDurationMinutes: true) : target.copyWith(durationMinutes: source.durationMinutes),
  TaskField.allDay =>
    source.allDay
        ? target.copyWith(allDay: true, clearScheduledHour: true, clearScheduledMinute: true, clearDurationMinutes: true)
        : target.copyWith(allDay: false),
  TaskField.priority => Task.fromJson({...target.toJson(), 'importance': source.importance}),
  TaskField.energy => Task.fromJson({...target.toJson(), 'complexity': source.complexity}),
  TaskField.satisfaction => Task.fromJson({...target.toJson(), 'satisfaction': source.satisfaction, 'mood': source.mood?.name}),
  TaskField.flexibility => target.copyWith(schedulingFlexibility: source.schedulingFlexibility),
  TaskField.deadline => source.deadline == null ? target.copyWith(clearDeadline: true) : target.copyWith(deadline: source.deadline),
};

String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// Variables de una tarea o evento, compactas: categorías en una fila
/// desplazable, una fila de variables de ancho fijo que no saltan al elegir, y
/// la satisfacción con tres opciones visuales. Cada selector abre una ventana
/// pequeña con Aceptar y Cancelar.
class TaskFieldsEditor extends StatelessWidget {
  const TaskFieldsEditor({
    super.key,
    required this.task,
    required this.onChanged,
    required this.categories,
    this.now,
    this.suggestedDuration,
    this.durationUnknown = false,
    this.onDurationUnknown,
    this.missing = const {},
  });

  final Task task;
  final void Function(TaskField field, Task updated) onChanged;

  /// Categorías activas que se pueden elegir.
  final List<String> categories;
  final DateTime? now;

  /// Duración que suele tomar esta categoría, para proponerla.
  final int? suggestedDuration;

  /// Eligió "No lo sé": es distinto de no haber respondido.
  final bool durationUnknown;
  final ValueChanged<bool>? onDurationUnknown;

  /// Grupos con datos obligatorios pendientes; se resaltan.
  final Set<FieldGroup> missing;

  DateTime get _today {
    final value = now ?? DateTime.now();
    return DateTime(value.year, value.month, value.day);
  }

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDateDialog(
      context,
      initial: task.scheduledDate ?? _today,
      first: _today.subtract(const Duration(days: 365)),
      allowNone: !task.isEvent,
    );
    if (picked == null) return;
    onChanged(
      TaskField.date,
      picked.cleared
          ? task.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)
          : task.copyWith(scheduledDate: picked.date),
    );
  }

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimeDialog(
      context,
      title: task.isEvent ? 'Hora de inicio' : 'Hora',
      hour: task.scheduledHour,
      minute: task.scheduledMinute,
      allowNone: !task.isEvent,
    );
    if (picked == null) return;
    if (picked.cleared) {
      onChanged(TaskField.time, task.copyWith(clearScheduledHour: true, clearScheduledMinute: true));
      return;
    }
    final time = picked.time!;
    onChanged(
      TaskField.time,
      task.copyWith(scheduledHour: time.hour, scheduledMinute: time.minute, scheduledDate: task.scheduledDate ?? _today),
    );
  }

  Future<void> _pickEnd(BuildContext context) async {
    final start = (task.scheduledHour ?? 9) * 60 + (task.scheduledMinute ?? 0);
    final currentEnd = task.hasKnownDuration ? start + task.durationMinutes! : start + 60;
    final picked = await showTimeDialog(
      context,
      title: 'Hora de fin',
      hour: (currentEnd ~/ 60) % 24,
      minute: currentEnd % 60,
      allowNone: false,
    );
    if (picked?.time == null) return;
    final end = picked!.time!.hour * 60 + picked.time!.minute;
    // Terminar antes de empezar significa que acaba al día siguiente.
    final minutes = end > start ? end - start : end + 24 * 60 - start;
    onChanged(TaskField.endTime, task.copyWith(durationMinutes: minutes));
  }

  Future<void> _pickDuration(BuildContext context) async {
    final picked = await showDurationDialog(context, minutes: task.durationMinutes ?? suggestedDuration);
    if (picked == null) return;
    if (picked.cleared) {
      onDurationUnknown?.call(true);
      onChanged(TaskField.duration, task.copyWith(clearDurationMinutes: true));
      return;
    }
    onDurationUnknown?.call(false);
    onChanged(TaskField.duration, task.copyWith(durationMinutes: picked.minutes));
  }

  Future<void> _pickDeadline(BuildContext context) async {
    final picked = await showDateDialog(context, initial: task.deadline ?? _today, first: _today, allowNone: true, title: 'Fecha límite');
    if (picked == null) return;
    final date = picked.date;
    onChanged(
      TaskField.deadline,
      picked.cleared || date == null
          ? task.copyWith(clearDeadline: true)
          : task.copyWith(deadline: DateTime(date.year, date.month, date.day, 23, 59)),
    );
  }

  Future<void> _pickPriority(BuildContext context) async {
    final value = await showOptionsDialog<int>(
      context,
      title: 'Prioridad',
      options: [
        for (final level in const [3, 2, 1])
          (ValueKey('priority-$level'), level, TaskLabels.priority(level), Icons.flag_rounded, AppColors.priority(level)),
      ],
    );
    if (value != null) onChanged(TaskField.priority, Task.fromJson({...task.toJson(), 'importance': value}));
  }

  Future<void> _pickEnergy(BuildContext context) async {
    final value = await showOptionsDialog<EnergyDemand>(
      context,
      title: '¿Cuánta energía te pedirá?',
      options: [
        for (final level in EnergyDemand.values)
          (ValueKey('energy-${level.name}'), level, level.label, Icons.bolt_rounded, AppColors.amber),
      ],
    );
    if (value != null) onChanged(TaskField.energy, Task.fromJson({...task.toJson(), 'complexity': value.complexity}));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final isEvent = task.isEvent;
    final timeMissing = missing.contains(FieldGroup.time);
    final energy = EnergyDemand.of(task);
    final tiles = <Widget>[
      _FieldTile(
        key: const ValueKey('field-date'),
        icon: Icons.calendar_today_rounded,
        label: 'Fecha',
        value: task.scheduledDate == null ? null : TaskLabels.day(task.scheduledDate!, today: now),
        missing: timeMissing && task.scheduledDate == null && isEvent,
        onTap: () => _pickDate(context),
      ),
      if (isEvent)
        _FieldTile(
          key: const ValueKey('field-all-day'),
          icon: Icons.wb_sunny_rounded,
          label: 'Todo el día',
          value: task.allDay ? 'Sí' : 'No',
          onTap: () => onChanged(TaskField.allDay, task.copyWith(allDay: !task.allDay)),
        ),
      if (!task.allDay)
        _FieldTile(
          key: const ValueKey('field-time'),
          icon: Icons.schedule_rounded,
          label: isEvent ? 'Inicio' : 'Hora',
          value: task.scheduledHour == null ? null : TimeFormat.parts(task.scheduledHour!, task.scheduledMinute ?? 0),
          missing: timeMissing && isEvent && task.scheduledHour == null,
          onTap: () => _pickTime(context),
        ),
      if (isEvent && !task.allDay)
        _FieldTile(
          key: const ValueKey('field-end'),
          icon: Icons.schedule_send_rounded,
          label: 'Fin',
          value: task.scheduledHour == null || !task.hasKnownDuration
              ? null
              : TimeFormat.clockMinutes(((task.scheduledHour! * 60 + (task.scheduledMinute ?? 0)) + task.durationMinutes!) % (24 * 60)),
          missing: timeMissing && !task.hasKnownDuration,
          onTap: () => _pickEnd(context),
        ),
      if (!isEvent)
        _FieldTile(
          key: const ValueKey('field-duration'),
          icon: Icons.timelapse_rounded,
          label: 'Duración',
          value: task.hasKnownDuration ? formatDuration(task.durationMinutes!) : (durationUnknown ? 'No lo sé' : null),
          onTap: () => _pickDuration(context),
        ),
      // Solo los eventos eligen si se pueden mover; las tareas son flexibles.
      if (isEvent)
        _FieldTile(
          key: const ValueKey('field-flexibility'),
          icon: task.isFixed ? Icons.lock_rounded : Icons.open_with_rounded,
          label: 'Se mueve',
          value: task.isFixed ? 'Obligatoria' : 'Flexible',
          onTap: () => onChanged(
            TaskField.flexibility,
            task.copyWith(schedulingFlexibility: task.isFixed ? TaskSchedulingFlexibility.reprogrammable : TaskSchedulingFlexibility.fixed),
          ),
        ),
      _FieldTile(
        key: const ValueKey('field-priority'),
        icon: Icons.flag_rounded,
        label: 'Prioridad',
        value: task.importance == null ? null : TaskLabels.priority(task.importance),
        accent: task.importance == null ? null : AppColors.priority(task.importance),
        missing: missing.contains(FieldGroup.priority),
        onTap: () => _pickPriority(context),
      ),
      // El límite se escribe («antes del viernes»); aquí solo se ve o se quita.
      if (!isEvent && task.deadline != null)
        _FieldTile(
          key: const ValueKey('field-deadline'),
          icon: Icons.event_busy_rounded,
          label: 'Límite',
          value: task.deadline == null ? null : TaskLabels.day(task.deadline!, today: now),
          onTap: () => _pickDeadline(context),
        ),
      _FieldTile(
        key: const ValueKey('field-energy'),
        icon: Icons.bolt_rounded,
        label: 'Energía',
        value: energy?.label,
        optional: true,
        onTap: () => _pickEnergy(context),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _CategoryRow(
          categories: categories,
          selected: task.category,
          missing: missing.contains(FieldGroup.category),
          onPick: (name) =>
              onChanged(TaskField.category, name == null ? task.copyWith(clearCategory: true) : task.copyWith(category: name)),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 58,
          child: SingleChildScrollView(
            key: const ValueKey('field-row'),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(width: 6), tiles[i]],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final level in SatisfactionLevel.values) ...[
              if (level != SatisfactionLevel.values.first) const SizedBox(width: 6),
              Expanded(
                child: _SatisfactionOption(
                  level: level,
                  selected: SatisfactionLevel.of(task) == level,
                  missing: missing.contains(FieldGroup.satisfaction),
                  onTap: () => onChanged(
                    TaskField.satisfaction,
                    Task.fromJson({...task.toJson(), 'satisfaction': level.score, 'mood': level.mood.name}),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (missing.contains(FieldGroup.satisfaction))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '¿Cómo te sientes con esta actividad?',
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

/// Fila desplazable de categorías con su color e icono.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.categories, required this.selected, required this.missing, required this.onPick});

  final List<String> categories;
  final String? selected;
  final bool missing;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      decoration: missing
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.amber, width: 1.4),
            )
          : null,
      padding: missing ? const EdgeInsets.all(3) : EdgeInsets.zero,
      child: SizedBox(
        height: 38,
        child: SingleChildScrollView(
          key: const ValueKey('category-row'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final name in categories) ...[
                if (name != categories.first) const SizedBox(width: 6),
                Builder(
                  builder: (context) {
                    final active = name == selected;
                    final color = TaskLabels.categoryColor(name);
                    return Material(
                      color: active ? color.withValues(alpha: 0.18) : moody.surfaceSunken,
                      shape: StadiumBorder(side: BorderSide(color: active ? color : Colors.transparent, width: 1.4)),
                      child: InkWell(
                        key: ValueKey('category-$name'),
                        customBorder: const StadiumBorder(),
                        onTap: () => onPick(active ? null : name),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(TaskLabels.categoryIcon(name), size: 16, color: color),
                              const SizedBox(width: 6),
                              Text(
                                name,
                                style: AppText.pill.copyWith(
                                  color: moody.textPrimary,
                                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Variable de ancho fijo: icono, nombre y valor. Elegir no la mueve de sitio.
class _FieldTile extends StatelessWidget {
  const _FieldTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.missing = false,
    this.optional = false,
    this.accent,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool missing;
  final bool optional;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final set = value != null;
    final color = missing ? AppColors.amber : (accent ?? (set ? AppColors.electricBlue : moody.textMuted));
    return SizedBox(
      width: 84,
      child: Material(
        color: set ? AppColors.electricBlue.withValues(alpha: 0.08) : moody.surfaceSunken,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: missing ? AppColors.amber : Colors.transparent, width: 1.4),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 14, color: color),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  value ?? (optional ? 'Opcional' : '—'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.pill.copyWith(
                    color: set ? moody.textPrimary : moody.textMuted,
                    fontSize: 12.5,
                    fontWeight: set ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SatisfactionOption extends StatelessWidget {
  const _SatisfactionOption({required this.level, required this.selected, required this.missing, required this.onTap});

  final SatisfactionLevel level;
  final bool selected;
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Material(
      color: selected ? level.color.withValues(alpha: 0.16) : moody.surfaceSunken,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? level.color : (missing ? AppColors.amber : Colors.transparent), width: 1.4),
      ),
      child: InkWell(
        key: ValueKey('satisfaction-${level.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            children: [
              AnimatedScale(
                scale: selected ? 1.15 : 1,
                duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
                child: Icon(level.icon, size: 22, color: selected ? level.color : moody.textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                level.label,
                style: AppText.caption.copyWith(
                  color: selected ? moody.textPrimary : moody.textSecondary,
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Ventanas pequeñas de selección
// -----------------------------------------------------------------------------

/// Resultado de una ventana: un valor, "sin valor" o nada si se canceló.
class PickResult<T> {
  const PickResult.value(T this.value) : cleared = false;
  const PickResult.cleared() : value = null, cleared = true;

  final T? value;
  final bool cleared;

  DateTime? get date => value as DateTime?;
  TimeOfDay? get time => value as TimeOfDay?;
  int? get minutes => value as int?;
}

Widget _smallDialog(BuildContext context, {required String title, required Widget child}) {
  final moody = context.moody;
  return Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    backgroundColor: moody.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 16),
            ),
            const SizedBox(height: 6),
            child,
          ],
        ),
      ),
    ),
  );
}

/// Calendario compacto con Aceptar y Cancelar.
Future<PickResult<DateTime>?> showDateDialog(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  bool allowNone = false,
  String title = 'Fecha',
}) {
  var selected = initial.isBefore(first) ? first : initial;
  return showDialog<PickResult<DateTime>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => _smallDialog(
        context,
        title: title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 300,
              child: CalendarDatePicker(
                initialDate: selected,
                firstDate: first,
                lastDate: first.add(const Duration(days: 365 * 3)),
                onDateChanged: (value) => setState(() => selected = value),
              ),
            ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 4,
              children: [
                if (allowNone)
                  TextButton(
                    key: const ValueKey('date-none'),
                    onPressed: () => Navigator.pop(context, const PickResult<DateTime>.cleared()),
                    child: const Text('Sin fecha'),
                  ),
                TextButton(key: const ValueKey('dialog-cancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                FilledButton(
                  key: const ValueKey('date-apply'),
                  onPressed: () => Navigator.pop(context, PickResult.value(DateTime(selected.year, selected.month, selected.day))),
                  child: const Text('Aceptar'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Rueda de hora en una ventana pequeña.
Future<PickResult<TimeOfDay>?> showTimeDialog(
  BuildContext context, {
  required String title,
  int? hour,
  int? minute,
  bool allowNone = false,
}) => showDialog<PickResult<TimeOfDay>>(
  context: context,
  builder: (context) => _smallDialog(
    context,
    title: title,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TimeWheel(
          hour: hour,
          minute: minute,
          allowNone: allowNone,
          onChanged: (time) => Navigator.pop(context, time == null ? const PickResult<TimeOfDay>.cleared() : PickResult.value(time)),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(key: const ValueKey('dialog-cancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ),
      ],
    ),
  ),
);

/// Duración: «No lo sé» o definirla con la rueda.
Future<PickResult<int>?> showDurationDialog(BuildContext context, {int? minutes}) => showDialog<PickResult<int>>(
  context: context,
  builder: (context) => _smallDialog(
    context,
    title: 'Duración',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DurationWheel(
          minutes: minutes,
          onChanged: (value) => Navigator.pop(context, value == null ? const PickResult<int>.cleared() : PickResult.value(value)),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(key: const ValueKey('dialog-cancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ),
      ],
    ),
  ),
);

/// Lista corta de opciones con icono.
Future<T?> showOptionsDialog<T>(BuildContext context, {required String title, required List<(Key, T, String, IconData, Color)> options}) =>
    showDialog<T>(
      context: context,
      builder: (context) => _smallDialog(
        context,
        title: title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (key, value, label, icon, color) in options)
              ListTile(
                key: key,
                dense: true,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: Icon(icon, color: color, size: 20),
                title: Text(label, style: AppText.body.copyWith(color: context.moody.textPrimary)),
                onTap: () => Navigator.pop(context, value),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('dialog-cancel'),
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
            ),
          ],
        ),
      ),
    );

class TimeWheel extends StatefulWidget {
  const TimeWheel({super.key, required this.hour, required this.minute, required this.allowNone, required this.onChanged});

  final int? hour;
  final int? minute;
  final bool allowNone;
  final ValueChanged<TimeOfDay?> onChanged;

  @override
  State<TimeWheel> createState() => TimeWheelState();
}

class TimeWheelState extends State<TimeWheel> {
  late int _hour = widget.hour ?? 9;
  late int _minute = ((widget.minute ?? 0) ~/ 5) * 5;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    TextStyle style() => AppText.body.copyWith(color: moody.textPrimary, fontSize: 18);
    final use24 = TimeFormat.use24Hours;
    return Column(
      children: [
        SizedBox(
          height: 96,
          child: Row(
            children: [
              Expanded(
                child: use24
                    ? CupertinoPicker(
                        itemExtent: 32,
                        scrollController: FixedExtentScrollController(initialItem: _hour),
                        onSelectedItemChanged: (value) => _hour = value,
                        children: [for (var h = 0; h < 24; h++) Center(child: Text(h.toString().padLeft(2, '0'), style: style()))],
                      )
                    : CupertinoPicker(
                        key: const ValueKey('wheel-hour-12'),
                        itemExtent: 32,
                        scrollController: FixedExtentScrollController(initialItem: TimeFormat.hour12(_hour) - 1),
                        onSelectedItemChanged: (value) => _hour = TimeFormat.to24(value + 1, pm: TimeFormat.isPm(_hour)),
                        children: [for (var h = 1; h <= 12; h++) Center(child: Text('$h', style: style()))],
                      ),
              ),
              Text(':', style: style()),
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 32,
                  scrollController: FixedExtentScrollController(initialItem: _minute ~/ 5),
                  onSelectedItemChanged: (value) => _minute = value * 5,
                  children: [for (var m = 0; m < 60; m += 5) Center(child: Text(m.toString().padLeft(2, '0'), style: style()))],
                ),
              ),
              if (!use24)
                Expanded(
                  child: CupertinoPicker(
                    key: const ValueKey('wheel-ampm'),
                    itemExtent: 32,
                    scrollController: FixedExtentScrollController(initialItem: TimeFormat.isPm(_hour) ? 1 : 0),
                    onSelectedItemChanged: (value) => _hour = TimeFormat.to24(TimeFormat.hour12(_hour), pm: value == 1),
                    children: [
                      Center(child: Text('a. m.', style: style())),
                      Center(child: Text('p. m.', style: style())),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            if (widget.allowNone)
              TextButton(key: const ValueKey('time-none'), onPressed: () => widget.onChanged(null), child: const Text('Sin hora')),
            FilledButton.tonal(
              key: const ValueKey('time-apply'),
              onPressed: () => widget.onChanged(TimeOfDay(hour: _hour, minute: _minute)),
              child: const Text('Usar esta hora'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Rueda de duración (horas y minutos) con entrada manual en minutos. Nunca
/// asigna una duración por sí sola: hay que confirmarla o elegir "No lo sé".
class DurationWheel extends StatefulWidget {
  const DurationWheel({super.key, required this.minutes, required this.onChanged});

  final int? minutes;
  final ValueChanged<int?> onChanged;

  @override
  State<DurationWheel> createState() => _DurationWheelState();
}

class _DurationWheelState extends State<DurationWheel> {
  late int _hours = (widget.minutes ?? 0) ~/ 60;
  late int _minutes = (((widget.minutes ?? 0) % 60) ~/ 5) * 5;
  final _manual = TextEditingController();
  bool _typing = false;
  String? _error;

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  void _apply() {
    final typed = _manual.text.trim();
    if (_typing && typed.isNotEmpty) {
      final value = int.tryParse(typed);
      if (value == null || value <= 0 || value > 24 * 60) {
        setState(() => _error = 'Escribe minutos entre 1 y 1440.');
        return;
      }
      widget.onChanged(value);
      return;
    }
    final total = _hours * 60 + _minutes;
    if (total == 0) {
      setState(() => _error = 'Elige una duración o marca «No lo sé».');
      return;
    }
    widget.onChanged(total);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    TextStyle style() => AppText.body.copyWith(color: moody.textPrimary, fontSize: 17);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_typing)
          TextField(
            key: const ValueKey('duration-manual'),
            controller: _manual,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(isDense: true, labelText: 'Minutos'),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _apply(),
          )
        else
          SizedBox(
            height: 84,
            child: Row(
              children: [
                Expanded(
                  child: CupertinoPicker(
                    key: const ValueKey('duration-hours'),
                    itemExtent: 28,
                    scrollController: FixedExtentScrollController(initialItem: _hours.clamp(0, 12)),
                    onSelectedItemChanged: (value) => setState(() {
                      _hours = value;
                      _error = null;
                    }),
                    children: [for (var h = 0; h <= 12; h++) Center(child: Text('$h h', style: style()))],
                  ),
                ),
                Expanded(
                  child: CupertinoPicker(
                    key: const ValueKey('duration-minutes'),
                    itemExtent: 28,
                    scrollController: FixedExtentScrollController(initialItem: _minutes ~/ 5),
                    onSelectedItemChanged: (value) => setState(() {
                      _minutes = value * 5;
                      _error = null;
                    }),
                    children: [for (var m = 0; m < 60; m += 5) Center(child: Text('$m min', style: style()))],
                  ),
                ),
              ],
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: AppColors.red),
            ),
          ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 2,
          children: [
            TextButton(key: const ValueKey('duration-unknown'), onPressed: () => widget.onChanged(null), child: const Text('No lo sé')),
            TextButton(
              key: const ValueKey('duration-type'),
              onPressed: () => setState(() {
                _typing = !_typing;
                _error = null;
              }),
              child: Text(_typing ? 'Usar rueda' : 'Escribir'),
            ),
            FilledButton.tonal(key: const ValueKey('duration-apply'), onPressed: _apply, child: const Text('Listo')),
          ],
        ),
      ],
    );
  }
}
