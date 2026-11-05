// Qué hace: Controles rápidos de una tarea o evento: categoría con búsqueda y
//   cuatro iconos (Tiempo, Energía, Prioridad, Satisfacción).
// Usado por: widgets/day_timeline.dart, widgets/input_bar.dart,
//   widgets/recommendation_panel.dart, widgets/task_sheets.dart
// Depende de: models/task.dart, theme/app_theme.dart, widgets/ui_kit.dart
// Notas: Viven en la región del campo de texto: tocarlos no cierra el teclado.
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

/// Pestañas del grupo Tiempo.
enum TimeTab { date, start, end, duration, deadline }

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
  TaskField.duration || TaskField.endTime => source.durationMinutes == null
      ? target.copyWith(clearDurationMinutes: true)
      : target.copyWith(durationMinutes: source.durationMinutes),
  TaskField.allDay => source.allDay
      ? target.copyWith(allDay: true, clearScheduledHour: true, clearScheduledMinute: true, clearDurationMinutes: true)
      : target.copyWith(allDay: false),
  TaskField.priority => Task.fromJson({...target.toJson(), 'importance': source.importance}),
  TaskField.energy => Task.fromJson({...target.toJson(), 'complexity': source.complexity}),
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

String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// Resumen breve de lo reconocido, para la previsualización.
String fieldsSummary(Task task, DateTime? now) {
  final date = task.scheduledDate;
  return [
    if (date != null) TaskLabels.day(date, today: now),
    if (task.allDay)
      'Todo el día'
    else if (task.scheduledStart != null)
      task.hasKnownDuration && task.isEvent ? TaskLabels.range(task) : TaskLabels.time(task.scheduledStart!),
    if (task.hasKnownDuration) formatDuration(task.durationMinutes!),
    if (task.deadline != null) 'Límite ${TaskLabels.day(task.deadline!, today: now)}',
    if (task.importance != null) 'Prioridad ${TaskLabels.priority(task.importance).toLowerCase()}',
    if (EnergyDemand.of(task) != null) 'Energía ${EnergyDemand.of(task)!.label.toLowerCase()}',
    if (SatisfactionLevel.of(task) != null) SatisfactionLevel.of(task)!.label,
    task.isFixed ? 'Fija' : 'Reprogramable',
  ].join(' · ');
}

class TaskFieldsEditor extends StatefulWidget {
  const TaskFieldsEditor({
    super.key,
    required this.task,
    required this.onChanged,
    required this.categories,
    this.now,
    this.suggestedCategory,
    this.suggestedDuration,
    this.openGroup,
    this.openTab,
    this.openRequest = 0,
    this.onCategoryPicked,
  });

  final Task task;
  final void Function(TaskField field, Task updated) onChanged;

  /// Categorías activas que se pueden elegir.
  final List<String> categories;
  final DateTime? now;

  /// Categoría que el texto parece indicar. Nunca se asigna sola.
  final String? suggestedCategory;

  /// Duración sugerida por el historial, que el usuario confirma.
  final int? suggestedDuration;

  /// Grupo que se debe abrir, por ejemplo el del dato que falta. Se aplica
  /// cuando cambia [openRequest].
  final FieldGroup? openGroup;
  final TimeTab? openTab;
  final int openRequest;

  /// Tras elegir categoría, para devolver el foco al texto principal.
  final VoidCallback? onCategoryPicked;

  @override
  State<TaskFieldsEditor> createState() => _TaskFieldsEditorState();
}

class _TaskFieldsEditorState extends State<TaskFieldsEditor> {
  FieldGroup? _open;
  TimeTab _tab = TimeTab.date;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  Task get task => widget.task;

  @override
  void initState() {
    super.initState();
    _applyRequest();
  }

  @override
  void didUpdateWidget(TaskFieldsEditor old) {
    super.didUpdateWidget(old);
    if (old.openRequest != widget.openRequest) _applyRequest();
    if (task.isEvent != old.task.isEvent) _tab = TimeTab.date;
  }

  void _applyRequest() {
    if (widget.openGroup != null) _open = widget.openGroup;
    if (widget.openTab != null) _tab = widget.openTab!;
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _set(TaskField field, Task updated) => widget.onChanged(field, updated);

  void _toggle(FieldGroup group) => setState(() {
    _open = _open == group ? null : group;
    _search.clear();
  });

  void _pickCategory(String name) {
    final wasTyping = _searchFocus.hasFocus;
    _set(TaskField.category, task.copyWith(category: name));
    _search.clear();
    setState(() => _open = null);
    // Si escribía en la búsqueda, sigue escribiendo en el texto principal. Si solo
    // tocó una opción, el teclado queda como estaba.
    if (wasTyping) widget.onCategoryPicked?.call();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final priority = task.importance;
    final energy = EnergyDemand.of(task);
    final satisfaction = SatisfactionLevel.of(task);
    final hasTime = task.scheduledDate != null || task.hasKnownDuration || task.deadline != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // La categoría tiene su propia fila: los iconos no cambian de sitio.
        Center(
          child: _CategoryPill(
            key: const ValueKey('field-category'),
            category: task.category,
            open: _open == FieldGroup.category,
            onTap: () => _toggle(FieldGroup.category),
            onClear: () => _set(TaskField.category, task.copyWith(clearCategory: true)),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            _GroupIcon(
              key: const ValueKey('field-time'),
              tooltip: 'Tiempo',
              icon: Icons.schedule_rounded,
              color: hasTime ? AppColors.electricBlue : null,
              open: _open == FieldGroup.time,
              onTap: () => _toggle(FieldGroup.time),
            ),
            _GroupIcon(
              key: const ValueKey('field-energy'),
              tooltip: 'Energía',
              icon: Icons.bolt_rounded,
              color: energy == null ? null : AppColors.amber,
              open: _open == FieldGroup.energy,
              onTap: () => _toggle(FieldGroup.energy),
            ),
            _GroupIcon(
              key: const ValueKey('field-priority'),
              tooltip: 'Prioridad',
              icon: priority == null ? Icons.outlined_flag_rounded : Icons.flag_rounded,
              color: priority == null ? null : AppColors.priority(priority),
              open: _open == FieldGroup.priority,
              onTap: () => _toggle(FieldGroup.priority),
            ),
            _GroupIcon(
              key: const ValueKey('field-satisfaction'),
              tooltip: 'Satisfacción',
              icon: satisfaction?.icon ?? Icons.sentiment_satisfied_rounded,
              color: satisfaction?.color,
              open: _open == FieldGroup.satisfaction,
              onTap: () => _toggle(FieldGroup.satisfaction),
            ),
          ],
        ),
        if (widget.suggestedCategory != null && task.category == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Center(
              child: TextButton.icon(
                key: const ValueKey('category-suggestion'),
                onPressed: () => _pickCategory(widget.suggestedCategory!),
                icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                label: Text('¿${widget.suggestedCategory}?'),
              ),
            ),
          ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: AppSurfaces.sunken(context, radius: 16),
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: SingleChildScrollView(child: _selector(context, moody)),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _selector(BuildContext context, MoodyColors moody) => switch (_open!) {
    FieldGroup.category => _categorySelector(context, moody),
    FieldGroup.time => _timeSelector(context, moody),
    FieldGroup.energy => _options<EnergyDemand>(
      title: '¿Cuánta energía te pedirá?',
      values: EnergyDemand.values,
      label: (value) => value.label,
      selected: EnergyDemand.of(task),
      icon: (_) => Icons.bolt_rounded,
      onSelect: (value) => _set(TaskField.energy, task.copyWith(complexity: value.complexity)),
      onClear: () => _set(TaskField.energy, Task.fromJson({...task.toJson(), 'complexity': null})),
    ),
    FieldGroup.priority => _options<int>(
      title: 'Prioridad',
      values: const [3, 2, 1],
      label: TaskLabels.priority,
      selected: task.importance,
      icon: (_) => Icons.flag_rounded,
      iconColor: AppColors.priority,
      onSelect: (value) => _set(TaskField.priority, task.copyWith(importance: value)),
    ),
    FieldGroup.satisfaction => _options<SatisfactionLevel>(
      title: '¿Cómo te hace sentir?',
      values: SatisfactionLevel.values,
      label: (value) => value.label,
      selected: SatisfactionLevel.of(task),
      icon: (value) => value.icon,
      iconColor: (value) => value.color,
      onSelect: (value) => _set(
        TaskField.satisfaction,
        task.copyWith(satisfaction: value.score, mood: value.mood),
      ),
    ),
  };

  Widget _options<T>({
    required String title,
    required List<T> values,
    required String Function(T) label,
    required T? selected,
    required IconData Function(T) icon,
    required ValueChanged<T> onSelect,
    Color Function(T)? iconColor,
    VoidCallback? onClear,
  }) => Column(
    children: [
      Text(title, style: AppText.caption.copyWith(color: context.moody.textSecondary)),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final value in values)
            ChoiceChip(
              key: ValueKey('option-${label(value)}'),
              avatar: Icon(icon(value), size: 17, color: iconColor?.call(value)),
              showCheckmark: false,
              label: Text(label(value)),
              selected: selected == value,
              onSelected: (_) => onSelect(value),
            ),
          if (onClear != null && selected != null)
            ActionChip(
              key: const ValueKey('option-clear'),
              avatar: const Icon(Icons.close_rounded, size: 16),
              label: const Text('Quitar'),
              onPressed: onClear,
            ),
        ],
      ),
    ],
  );

  Widget _categorySelector(BuildContext context, MoodyColors moody) {
    final query = _search.text.trim().toLowerCase();
    final matches = widget.categories
        .where((name) => query.isEmpty || name.toLowerCase().split(' ').any((word) => word.startsWith(query)))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('category-search'),
          controller: _search,
          focusNode: _searchFocus,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (matches.isNotEmpty) _pickCategory(matches.first);
          },
          style: AppText.body.copyWith(color: moody.textPrimary),
          decoration: const InputDecoration(
            isDense: true,
            hintText: 'Busca una categoría',
            prefixIcon: Icon(Icons.search_rounded, size: 18),
          ),
        ),
        if (matches.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final name in matches)
                ChoiceChip(
                  key: ValueKey('category-$name'),
                  showCheckmark: false,
                  label: Text(name),
                  selected: task.category == name,
                  onSelected: (_) => _pickCategory(name),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _timeSelector(BuildContext context, MoodyColors moody) {
    final tabs = task.isEvent
        ? [TimeTab.date, if (!task.allDay) ...[TimeTab.start, TimeTab.end]]
        : [TimeTab.date, TimeTab.start, TimeTab.duration, TimeTab.deadline];
    final tab = tabs.contains(_tab) ? _tab : tabs.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final value in tabs)
              ChoiceChip(
                key: ValueKey('time-tab-${value.name}'),
                showCheckmark: false,
                label: Text(_tabLabel(value)),
                selected: tab == value,
                onSelected: (_) => setState(() => _tab = value),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _timeBody(tab, moody),
        if (task.isEvent)
          _SwitchRow(
            key: const ValueKey('all-day-switch'),
            label: 'Todo el día',
            value: task.allDay,
            onChanged: (value) => _set(TaskField.allDay, task.copyWith(allDay: value)),
          ),
        _SwitchRow(
          key: const ValueKey('flexibility-switch'),
          label: 'Se puede mover',
          value: !task.isFixed,
          onChanged: (value) => _set(
            TaskField.flexibility,
            task.copyWith(
              schedulingFlexibility: value ? TaskSchedulingFlexibility.reprogrammable : TaskSchedulingFlexibility.fixed,
            ),
          ),
        ),
      ],
    );
  }

  String _tabLabel(TimeTab tab) => switch (tab) {
    TimeTab.date => task.scheduledDate == null ? 'Fecha' : TaskLabels.day(task.scheduledDate!, today: widget.now),
    TimeTab.start => task.scheduledHour == null
        ? (task.isEvent ? 'Inicio' : 'Hora')
        : TaskLabels.time(DateTime(2000, 1, 1, task.scheduledHour!, task.scheduledMinute ?? 0)),
    TimeTab.end => task.isEvent && task.scheduledEnd != null && task.hasKnownDuration
        ? 'Fin ${TaskLabels.time(task.scheduledEnd!)}'
        : 'Fin',
    TimeTab.duration => task.hasKnownDuration ? formatDuration(task.durationMinutes!) : 'Duración',
    TimeTab.deadline => task.deadline == null ? 'Límite' : 'Límite ${TaskLabels.day(task.deadline!, today: widget.now)}',
  };

  Widget _timeBody(TimeTab tab, MoodyColors moody) {
    final today = widget.now ?? DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    switch (tab) {
      case TimeTab.date:
        return Column(
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                ActionChip(label: const Text('Hoy'), onPressed: () => _set(TaskField.date, task.copyWith(scheduledDate: day))),
                ActionChip(
                  label: const Text('Mañana'),
                  onPressed: () => _set(TaskField.date, task.copyWith(scheduledDate: DateTime(day.year, day.month, day.day + 1))),
                ),
                if (!task.isEvent && task.scheduledDate != null)
                  ActionChip(
                    avatar: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('Sin fecha'),
                    onPressed: () => _set(TaskField.date, task.copyWith(clearScheduledDate: true)),
                  ),
              ],
            ),
            CalendarDatePicker(
              key: ValueKey('date-${task.scheduledDate}'),
              initialDate: task.scheduledDate != null && !task.scheduledDate!.isBefore(day) ? task.scheduledDate! : day,
              firstDate: day,
              lastDate: DateTime(day.year + 3, 12, 31),
              onDateChanged: (value) => _set(TaskField.date, task.copyWith(scheduledDate: value)),
            ),
          ],
        );
      case TimeTab.start:
        return _TimeWheel(
          key: const ValueKey('wheel-start'),
          hour: task.scheduledHour,
          minute: task.scheduledMinute,
          allowNone: !task.isEvent,
          onChanged: (time) => _set(
            TaskField.time,
            time == null
                ? task.copyWith(clearScheduledHour: true, clearScheduledMinute: true)
                : task.copyWith(
                    scheduledHour: time.hour,
                    scheduledMinute: time.minute,
                    scheduledDate: task.scheduledDate ?? day,
                  ),
          ),
        );
      case TimeTab.end:
        final start = task.scheduledStart;
        if (start == null) {
          return Text(
            'Elige primero la hora de inicio.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary),
          );
        }
        final end = task.hasKnownDuration ? task.scheduledEnd! : null;
        return _TimeWheel(
          key: const ValueKey('wheel-end'),
          hour: end?.hour ?? (start.hour + 1) % 24,
          minute: end?.minute ?? start.minute,
          allowNone: false,
          onChanged: (time) {
            if (time == null) return;
            var finish = DateTime(start.year, start.month, start.day, time.hour, time.minute);
            // Un fin anterior al inicio termina al día siguiente.
            if (!finish.isAfter(start)) finish = finish.add(const Duration(days: 1));
            _set(TaskField.endTime, task.copyWith(durationMinutes: finish.difference(start).inMinutes));
          },
        );
      case TimeTab.duration:
        final suggested = widget.suggestedDuration;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (suggested != null && !task.hasKnownDuration)
              Center(
                child: ActionChip(
                  key: const ValueKey('duration-suggested'),
                  avatar: const Icon(Icons.auto_awesome_rounded, size: 15),
                  label: Text('Sueles tardar ${formatDuration(suggested)}'),
                  onPressed: () => _set(TaskField.duration, task.copyWith(durationMinutes: suggested)),
                ),
              ),
            DurationWheel(
              minutes: task.durationMinutes,
              onChanged: (minutes) => _set(
                TaskField.duration,
                minutes == null ? task.copyWith(clearDurationMinutes: true) : task.copyWith(durationMinutes: minutes),
              ),
            ),
          ],
        );
      case TimeTab.deadline:
        return Column(
          children: [
            if (task.deadline != null)
              ActionChip(
                avatar: const Icon(Icons.close_rounded, size: 16),
                label: const Text('Quitar límite'),
                onPressed: () => _set(TaskField.deadline, task.copyWith(clearDeadline: true)),
              ),
            CalendarDatePicker(
              key: ValueKey('deadline-${task.deadline}'),
              initialDate: task.deadline != null && !task.deadline!.isBefore(day) ? task.deadline! : day,
              firstDate: day,
              lastDate: DateTime(day.year + 3, 12, 31),
              onDateChanged: (value) => _set(TaskField.deadline, task.copyWith(deadline: DateTime(value.year, value.month, value.day, 23, 59))),
            ),
          ],
        );
    }
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    super.key,
    required this.category,
    required this.open,
    required this.onTap,
    required this.onClear,
  });

  final String? category;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final hasValue = category != null;
    final color = hasValue ? TaskLabels.categoryColor(category) : moody.textSecondary;
    return Material(
      color: hasValue ? color.withValues(alpha: 0.14) : moody.surfaceSunken,
      shape: StadiumBorder(side: open ? BorderSide(color: color, width: 1.4) : BorderSide.none),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 8, hasValue ? 4 : 12, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sell_rounded, size: 15, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  category ?? 'Categoría',
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: hasValue ? color : moody.textSecondary, fontWeight: FontWeight.w800),
                ),
              ),
              if (hasValue)
                InkResponse(
                  key: const ValueKey('category-clear'),
                  onTap: onClear,
                  radius: 14,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Icons.close_rounded, size: 15, color: color),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupIcon extends StatelessWidget {
  const _GroupIcon({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.open,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color? color;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final tint = color ?? moody.textSecondary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color == null ? moody.surfaceSunken : tint.withValues(alpha: 0.14),
        shape: CircleBorder(side: open ? BorderSide(color: tint, width: 1.4) : BorderSide.none),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(dimension: 38, child: Icon(icon, size: 20, color: tint)),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: AppText.body.copyWith(color: context.moody.textPrimary))),
      Switch(value: value, onChanged: onChanged),
    ],
  );
}

class _TimeWheel extends StatefulWidget {
  const _TimeWheel({super.key, required this.hour, required this.minute, required this.allowNone, required this.onChanged});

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
                        onSelectedItemChanged: (value) =>
                            _hour = TimeFormat.to24(value + 1, pm: TimeFormat.isPm(_hour)),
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
                    onSelectedItemChanged: (value) =>
                        _hour = TimeFormat.to24(TimeFormat.hour12(_hour), pm: value == 1),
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
      setState(() => _error = 'Elige una duración o marca «No lo sé».');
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
          height: 110,
          child: Row(
            children: [
              Expanded(
                child: CupertinoPicker(
                  key: const ValueKey('duration-hours'),
                  itemExtent: 34,
                  scrollController: FixedExtentScrollController(initialItem: _hours.clamp(0, 12)),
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
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            TextButton(key: const ValueKey('duration-unknown'), onPressed: () => widget.onChanged(null), child: const Text('No lo sé')),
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
