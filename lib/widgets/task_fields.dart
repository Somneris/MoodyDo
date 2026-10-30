import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Campos editables de una tarea o evento.
enum TaskField { category, date, time, duration, priority, difficulty, satisfaction, flexibility, deadline }

/// Satisfacción esperada con etiquetas breves. Cada nivel guarda la
/// satisfacción esperada (1–5, usada por el puntaje con peso 0,12) y el
/// ánimo asociado (usado por el costo energético).
enum SatisfactionLevel {
  happy('Alegre', 5, Mood.happy, Icons.sentiment_very_satisfied_rounded),
  neutral('Regular', 3, Mood.neutral, Icons.sentiment_neutral_rounded),
  tired('Cansado', 2, Mood.tired, Icons.sentiment_dissatisfied_rounded),
  annoyed('Molesto', 1, Mood.stressed, Icons.sentiment_very_dissatisfied_rounded);

  const SatisfactionLevel(this.label, this.score, this.mood, this.icon);

  final String label;
  final int score;
  final Mood mood;
  final IconData icon;

  static SatisfactionLevel? of(Task task) {
    final score = task.satisfaction;
    if (score != null) {
      return score >= 4
          ? happy
          : score == 3
          ? neutral
          : score == 2
          ? tired
          : annoyed;
    }
    return switch (task.mood) {
      Mood.happy || Mood.fun => happy,
      Mood.neutral => neutral,
      Mood.tired => tired,
      Mood.stressed => annoyed,
      null => null,
    };
  }
}

const _difficultyLabels = ['Muy fácil', 'Fácil', 'Media', 'Difícil', 'Muy difícil'];
const _categories = ['Personal', 'Estudio', 'Trabajo', 'Casa'];

/// Copia un campo de [source] a [target], incluido el caso de "sin valor".
Task applyTaskField(Task target, Task source, TaskField field) => switch (field) {
  TaskField.category => source.category == null
      ? target.copyWith(clearCategory: true)
      : target.copyWith(category: source.category),
  TaskField.date => source.scheduledDate == null
      ? target.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)
      : target.copyWith(scheduledDate: source.scheduledDate),
  TaskField.time => source.scheduledHour == null
      ? target.copyWith(clearScheduledHour: true, clearScheduledMinute: true)
      : target.copyWith(
          scheduledHour: source.scheduledHour,
          scheduledMinute: source.scheduledMinute ?? 0,
          scheduledDate: target.scheduledDate ?? source.scheduledDate,
        ),
  TaskField.duration => source.durationMinutes == null
      ? target.copyWith(clearDurationMinutes: true)
      : target.copyWith(durationMinutes: source.durationMinutes),
  TaskField.priority => Task.fromJson({...target.toJson(), 'importance': source.importance}),
  TaskField.difficulty => Task.fromJson({...target.toJson(), 'complexity': source.complexity}),
  TaskField.satisfaction => Task.fromJson({
    ...target.toJson(),
    'satisfaction': source.satisfaction,
    'mood': source.mood?.name,
  }),
  TaskField.flexibility => target.copyWith(schedulingFlexibility: source.schedulingFlexibility),
  TaskField.deadline => source.deadline == null
      ? target.copyWith(clearDeadline: true)
      : target.copyWith(deadline: source.deadline),
};

/// Fila de campos con su editor desplegable.
///
/// Se usa dentro de la barra de creación (sin quitar el foco del texto: el
/// teclado sigue abierto) y en el panel de detalles. Los campos opcionales
/// sin valor se muestran en gris.
class TaskFieldsEditor extends StatefulWidget {
  const TaskFieldsEditor({
    super.key,
    required this.task,
    required this.onChanged,
    this.now,
  });

  final Task task;
  final void Function(TaskField field, Task updated) onChanged;
  final DateTime? now;

  @override
  State<TaskFieldsEditor> createState() => _TaskFieldsEditorState();
}

class _TaskFieldsEditorState extends State<TaskFieldsEditor> {
  TaskField? _open;

  Task get task => widget.task;

  void _set(TaskField field, Task updated) => widget.onChanged(field, updated);

  void _toggle(TaskField field) => setState(() => _open = _open == field ? null : field);

  @override
  Widget build(BuildContext context) {
    final fields = <(TaskField, IconData, String, bool)>[
      (TaskField.category, Icons.label_rounded, task.category ?? 'Categoría', task.category != null),
      (TaskField.date, Icons.event_rounded, task.scheduledDate == null ? 'Sin fecha' : TaskLabels.day(task.scheduledDate!, today: widget.now), task.scheduledDate != null),
      (TaskField.time, Icons.schedule_rounded, task.scheduledHour == null ? 'Sin hora' : _time(task.scheduledHour!, task.scheduledMinute ?? 0), task.scheduledHour != null),
      (TaskField.duration, Icons.timelapse_rounded, task.hasKnownDuration ? _duration(task.durationMinutes!) : 'Sin duración', task.hasKnownDuration),
      (TaskField.priority, Icons.flag_rounded, task.importance == null ? 'Prioridad' : TaskLabels.priority(task.importance), task.importance != null),
      (TaskField.difficulty, Icons.bolt_rounded, task.complexity == null ? 'Dificultad' : _difficultyLabels[(task.complexity!.clamp(1, 5)) - 1], task.complexity != null),
      (TaskField.satisfaction, SatisfactionLevel.of(task)?.icon ?? Icons.sentiment_satisfied_rounded, SatisfactionLevel.of(task)?.label ?? 'Satisfacción', SatisfactionLevel.of(task) != null),
      (TaskField.flexibility, task.isFixed ? Icons.lock_rounded : Icons.lock_open_rounded, task.isFixed ? 'Fija' : 'Reprogramable', true),
      if (!task.isEvent)
        (TaskField.deadline, Icons.hourglass_bottom_rounded, task.deadline == null ? 'Sin fecha límite' : 'Límite ${TaskLabels.day(task.deadline!, today: widget.now)}', task.deadline != null),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (field, icon, label, hasValue) in fields)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _FieldChip(
                    key: ValueKey('field-${field.name}'),
                    icon: icon,
                    label: label,
                    hasValue: hasValue,
                    open: _open == field,
                    onTap: () => _toggle(field),
                  ),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: SingleChildScrollView(child: _editor(context, _open!)),
                  ),
                ),
        ),
      ],
    );
  }

  static String _time(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  static String _duration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m min';
    return m == 0 ? '$h h' : '$h h $m min';
  }

  Widget _choices<T>(List<(T, String)> options, T? selected, ValueChanged<T?> onSelect, {bool allowNone = false, String noneLabel = 'Ninguna'}) =>
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (value, label) in options)
            ChoiceChip(
              label: Text(label),
              selected: selected == value,
              onSelected: (_) => onSelect(value),
            ),
          if (allowNone)
            ActionChip(label: Text(noneLabel), onPressed: () => onSelect(null)),
        ],
      );

  Widget _editor(BuildContext context, TaskField field) {
    final moody = context.moody;
    final today = widget.now ?? DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    switch (field) {
      case TaskField.category:
        return _choices<String>(
          [for (final c in _categories) (c, c)],
          task.category,
          (value) => _set(field, value == null ? task.copyWith(clearCategory: true) : task.copyWith(category: value)),
          allowNone: true,
          noneLabel: 'Sin categoría',
        );
      case TaskField.date:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                ActionChip(label: const Text('Hoy'), onPressed: () => _set(field, task.copyWith(scheduledDate: day))),
                ActionChip(label: const Text('Mañana'), onPressed: () => _set(field, task.copyWith(scheduledDate: day.add(const Duration(days: 1))))),
                if (!task.isEvent)
                  ActionChip(
                    label: const Text('Sin fecha'),
                    onPressed: () => _set(field, task.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)),
                  ),
              ],
            ),
            CalendarDatePicker(
              initialDate: task.scheduledDate != null && !task.scheduledDate!.isBefore(day) ? task.scheduledDate! : day,
              firstDate: day.subtract(const Duration(days: 365)),
              lastDate: DateTime(day.year + 3, 12, 31),
              onDateChanged: (value) => _set(field, task.copyWith(scheduledDate: value)),
            ),
          ],
        );
      case TaskField.time:
        return _TimeWheel(
          hour: task.scheduledHour,
          minute: task.scheduledMinute,
          allowNone: !task.isEvent,
          onChanged: (time) => _set(
            field,
            time == null
                ? task.copyWith(clearScheduledHour: true, clearScheduledMinute: true)
                : task.copyWith(
                    scheduledHour: time.hour,
                    scheduledMinute: time.minute,
                    scheduledDate: task.scheduledDate ?? day,
                  ),
          ),
        );
      case TaskField.duration:
        return DurationWheel(
          minutes: task.durationMinutes,
          onChanged: (minutes) => _set(
            field,
            minutes == null ? task.copyWith(clearDurationMinutes: true) : task.copyWith(durationMinutes: minutes),
          ),
        );
      case TaskField.priority:
        return _choices<int>(
          const [(1, 'Baja'), (2, 'Media'), (3, 'Alta')],
          task.importance,
          (value) => _set(field, Task.fromJson({...task.toJson(), 'importance': value})),
          allowNone: true,
          noneLabel: 'Sin prioridad',
        );
      case TaskField.difficulty:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Cuánto esfuerzo exige (estima su costo de energía).', style: AppText.caption.copyWith(color: moody.textSecondary)),
            const SizedBox(height: 6),
            _choices<int>(
              [for (var i = 1; i <= 5; i++) (i, _difficultyLabels[i - 1])],
              task.complexity,
              (value) => _set(field, Task.fromJson({...task.toJson(), 'complexity': value})),
              allowNone: true,
              noneLabel: 'Sin indicar',
            ),
          ],
        );
      case TaskField.satisfaction:
        final current = SatisfactionLevel.of(task);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('¿Cómo esperas sentirte al hacerla?', style: AppText.caption.copyWith(color: moody.textSecondary)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final level in SatisfactionLevel.values)
                  ChoiceChip(
                    avatar: Icon(level.icon, size: 18),
                    label: Text(level.label),
                    selected: current == level,
                    onSelected: (_) => _set(
                      field,
                      Task.fromJson({...task.toJson(), 'satisfaction': level.score, 'mood': level.mood.name}),
                    ),
                  ),
                ActionChip(
                  label: const Text('Sin indicar'),
                  onPressed: () => _set(field, Task.fromJson({...task.toJson(), 'satisfaction': null, 'mood': null})),
                ),
              ],
            ),
          ],
        );
      case TaskField.flexibility:
        return SwitchListTile(
          key: const ValueKey('flexibility-switch'),
          contentPadding: EdgeInsets.zero,
          value: !task.isFixed,
          title: Text('Reprogramable', style: AppText.body.copyWith(color: moody.textPrimary)),
          subtitle: Text(
            task.isFixed
                ? 'Fija: nunca se moverá sin tu autorización.'
                : 'MoodyDo puede proponerte moverla si hace falta.',
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
          onChanged: (value) => _set(
            field,
            task.copyWith(
              schedulingFlexibility: value ? TaskSchedulingFlexibility.reprogrammable : TaskSchedulingFlexibility.fixed,
            ),
          ),
        );
      case TaskField.deadline:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'La fecha límite no programa la tarea: indica hasta cuándo debe estar lista.',
              style: AppText.caption.copyWith(color: moody.textSecondary),
            ),
            if (task.deadline != null)
              ActionChip(label: const Text('Quitar fecha límite'), onPressed: () => _set(field, task.copyWith(clearDeadline: true))),
            CalendarDatePicker(
              initialDate: task.deadline != null && !task.deadline!.isBefore(day) ? task.deadline! : day,
              firstDate: day.subtract(const Duration(days: 365)),
              lastDate: DateTime(day.year + 3, 12, 31),
              onDateChanged: (value) => _set(field, task.copyWith(deadline: DateTime(value.year, value.month, value.day, 23, 59))),
            ),
          ],
        );
    }
  }
}

class _FieldChip extends StatelessWidget {
  const _FieldChip({
    super.key,
    required this.icon,
    required this.label,
    required this.hasValue,
    required this.open,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool hasValue;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = open ? AppColors.electricBlue : (hasValue ? moody.textPrimary : moody.textMuted);
    return Material(
      color: open ? AppColors.electricBlue.withValues(alpha: 0.12) : moody.surfaceSunken,
      shape: StadiumBorder(side: BorderSide(color: open ? AppColors.electricBlue : moody.stroke)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: AppText.caption.copyWith(
                  color: color,
                  fontStyle: hasValue ? FontStyle.normal : FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeWheel extends StatefulWidget {
  const _TimeWheel({required this.hour, required this.minute, required this.allowNone, required this.onChanged});

  final int? hour;
  final int? minute;
  final bool allowNone;
  final ValueChanged<TimeOfDay?> onChanged;

  @override
  State<_TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<_TimeWheel> {
  late int _hour = widget.hour ?? 9;
  late int _minute = ((widget.minute ?? 0) ~/ 5) * 5;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    TextStyle style() => AppText.body.copyWith(color: moody.textPrimary, fontSize: 18);
    return Column(
      children: [
        SizedBox(
          height: 120,
          child: Row(
            children: [
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 34,
                  scrollController: FixedExtentScrollController(initialItem: _hour),
                  onSelectedItemChanged: (value) => _hour = value,
                  children: [for (var h = 0; h < 24; h++) Center(child: Text(h.toString().padLeft(2, '0'), style: style()))],
                ),
              ),
              Text(':', style: style()),
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 34,
                  scrollController: FixedExtentScrollController(initialItem: _minute ~/ 5),
                  onSelectedItemChanged: (value) => _minute = value * 5,
                  children: [for (var m = 0; m < 60; m += 5) Center(child: Text(m.toString().padLeft(2, '0'), style: style()))],
                ),
              ),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 6,
          children: [
            if (widget.allowNone)
              TextButton(onPressed: () => widget.onChanged(null), child: const Text('Sin hora')),
            FilledButton.tonal(
              onPressed: () => widget.onChanged(TimeOfDay(hour: _hour, minute: _minute)),
              child: const Text('Usar esta hora'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Rueda de duración (horas y minutos) con entrada manual en minutos.
/// Nunca asigna una duración por sí sola: hay que confirmarla.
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
  String? _error;

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  void _apply() {
    final typed = _manual.text.trim();
    if (typed.isNotEmpty) {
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
      setState(() => _error = 'Elige una duración mayor que cero o marca "Sin duración".');
      return;
    }
    widget.onChanged(total);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    TextStyle style() => AppText.body.copyWith(color: moody.textPrimary, fontSize: 18);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 120,
          child: Row(
            children: [
              Expanded(
                child: CupertinoPicker(
                  key: const ValueKey('duration-hours'),
                  itemExtent: 34,
                  scrollController: FixedExtentScrollController(initialItem: _hours),
                  onSelectedItemChanged: (value) => setState(() => _hours = value),
                  children: [for (var h = 0; h <= 12; h++) Center(child: Text('$h h', style: style()))],
                ),
              ),
              Expanded(
                child: CupertinoPicker(
                  key: const ValueKey('duration-minutes'),
                  itemExtent: 34,
                  scrollController: FixedExtentScrollController(initialItem: _minutes ~/ 5),
                  onSelectedItemChanged: (value) => setState(() => _minutes = value * 5),
                  children: [for (var m = 0; m < 60; m += 5) Center(child: Text('$m min', style: style()))],
                ),
              ),
            ],
          ),
        ),
        TextField(
          key: const ValueKey('duration-manual'),
          controller: _manual,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            isDense: true,
            labelText: 'O escribe los minutos',
            errorText: _error,
          ),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _apply(),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 6,
          children: [
            TextButton(onPressed: () => widget.onChanged(null), child: const Text('Sin duración')),
            FilledButton.tonal(
              key: const ValueKey('duration-apply'),
              onPressed: _apply,
              child: const Text('Usar duración'),
            ),
          ],
        ),
      ],
    );
  }
}
