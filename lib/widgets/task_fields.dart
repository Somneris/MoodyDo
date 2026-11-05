// Qué hace: Controles rápidos de una tarea o evento: categoría con búsqueda y
//   cuatro iconos (Tiempo, Energía, Prioridad, Satisfacción).
// Usado por: widgets/day_timeline.dart, widgets/input_bar.dart,
//   widgets/recommendation_panel.dart, widgets/routine_editor.dart,
//   widgets/task_sheets.dart
// Depende de: models/task.dart, services/time_format.dart, theme/app_theme.dart,
//   widgets/ui_kit.dart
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

class TaskFieldsEditor extends StatefulWidget {
  const TaskFieldsEditor({
    super.key,
    required this.task,
    required this.onChanged,
    required this.categories,
    this.now,
    this.suggestedCategories = const [],
    this.onDismissSuggestion,
    this.suggestedDuration,
    this.durationUnknown = false,
    this.onDurationUnknown,
    this.missing = const {},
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

  /// Categorías que el texto parece indicar. Nunca se asignan solas.
  final List<String> suggestedCategories;

  /// El usuario descartó una sugerencia.
  final ValueChanged<String>? onDismissSuggestion;

  /// Duración sugerida por el historial, que el usuario confirma.
  final int? suggestedDuration;

  /// Eligió "No lo sé": es distinto de no haber respondido.
  final bool durationUnknown;
  final ValueChanged<bool>? onDurationUnknown;

  /// Grupos con datos obligatorios pendientes; se resaltan.
  final Set<FieldGroup> missing;

  /// Grupo que se debe abrir, por ejemplo el del dato que falta. Se aplica
  /// cuando cambia [openRequest].
  final FieldGroup? openGroup;
  final TimeTab? openTab;
  final int openRequest;

  /// Tras elegir categoría escribiendo en su búsqueda, para seguir en el texto.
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

  /// Cambia un valor sin tocar el selector abierto.
  void _set(TaskField field, Task updated) => widget.onChanged(field, updated);

  /// Elige un valor y contrae el selector: queda solo la píldora con lo elegido.
  void _choose(TaskField field, Task updated) {
    _set(field, updated);
    setState(() => _open = null);
  }

  void _toggle(FieldGroup group) => setState(() {
    _open = _open == group ? null : group;
    _search.clear();
    if (group == FieldGroup.time) _tab = _firstEmptyTab();
  });

  void _openTab(TimeTab tab) => setState(() {
    _open = FieldGroup.time;
    _tab = tab;
  });

  /// Al abrir Tiempo se muestra lo primero que falta por responder.
  TimeTab _firstEmptyTab() {
    if (task.isEvent) {
      if (task.scheduledDate == null) return TimeTab.date;
      if (task.scheduledHour == null) return TimeTab.start;
      return task.hasKnownDuration ? TimeTab.date : TimeTab.end;
    }
    // En una tarea, la fecha y la hora son opcionales; la duración hay que decidirla.
    if (!task.hasKnownDuration && !widget.durationUnknown) return TimeTab.duration;
    return TimeTab.date;
  }

  void _pickCategory(String name) {
    final wasTyping = _searchFocus.hasFocus;
    _choose(TaskField.category, task.copyWith(category: name));
    _search.clear();
    // Si escribía en la búsqueda, sigue escribiendo en el texto principal. Si solo
    // tocó una opción, el teclado queda como estaba.
    if (wasTyping) widget.onCategoryPicked?.call();
  }

  /// Valores elegidos, cada uno con su X. Quitar uno no despliega nada ni afecta
  /// a los demás.
  List<Widget> _valueChips(MoodyColors moody) {
    final energy = EnergyDemand.of(task);
    final satisfaction = SatisfactionLevel.of(task);
    final priority = task.importance;
    final start = task.scheduledStart;
    return [
      if (task.category != null)
        _ValueChip(
          id: 'category',
          label: task.category!,
          icon: Icons.sell_rounded,
          color: TaskLabels.categoryColor(task.category),
          onTap: () => _toggle(FieldGroup.category),
          onClear: () => _set(TaskField.category, task.copyWith(clearCategory: true)),
        ),
      if (task.scheduledDate != null)
        _ValueChip(
          id: 'date',
          label: TaskLabels.day(task.scheduledDate!, today: widget.now),
          icon: Icons.event_rounded,
          onTap: () => _openTab(TimeTab.date),
          onClear: () => _set(TaskField.date, task.copyWith(clearScheduledDate: true)),
        ),
      if (task.allDay)
        _ValueChip(
          id: 'all-day',
          label: 'Todo el día',
          icon: Icons.wb_sunny_rounded,
          onTap: () => _openTab(TimeTab.date),
          onClear: () => _set(TaskField.allDay, task.copyWith(allDay: false)),
        ),
      if (start != null)
        _ValueChip(
          id: 'time',
          label: TaskLabels.time(start),
          icon: Icons.schedule_rounded,
          onTap: () => _openTab(TimeTab.start),
          onClear: () => _set(TaskField.time, task.copyWith(clearScheduledHour: true, clearScheduledMinute: true)),
        ),
      if (task.hasKnownDuration)
        _ValueChip(
          id: 'duration',
          label: task.isEvent && start != null
              ? 'Hasta ${TaskLabels.time(task.scheduledEnd!)}'
              : formatDuration(task.durationMinutes!),
          icon: Icons.timelapse_rounded,
          onTap: () => _openTab(task.isEvent ? TimeTab.end : TimeTab.duration),
          onClear: () => _set(TaskField.duration, task.copyWith(clearDurationMinutes: true)),
        )
      else if (widget.durationUnknown)
        _ValueChip(
          id: 'duration',
          label: 'Duración: no lo sé',
          icon: Icons.timelapse_rounded,
          onTap: () => _openTab(TimeTab.duration),
          onClear: () => widget.onDurationUnknown?.call(false),
        ),
      if (task.deadline != null)
        _ValueChip(
          id: 'deadline',
          label: 'Límite ${TaskLabels.day(task.deadline!, today: widget.now)}',
          icon: Icons.hourglass_bottom_rounded,
          color: AppColors.flame,
          onTap: () => _openTab(TimeTab.deadline),
          onClear: () => _set(TaskField.deadline, task.copyWith(clearDeadline: true)),
        ),
      if (priority != null)
        _ValueChip(
          id: 'priority',
          label: 'Prioridad ${TaskLabels.priority(priority).toLowerCase()}',
          icon: Icons.flag_rounded,
          color: AppColors.priority(priority),
          onTap: () => _toggle(FieldGroup.priority),
          onClear: () => _set(TaskField.priority, Task.fromJson({...task.toJson(), 'importance': null})),
        ),
      if (energy != null)
        _ValueChip(
          id: 'energy',
          label: 'Energía ${energy.label.toLowerCase()}',
          icon: Icons.bolt_rounded,
          color: AppColors.amber,
          onTap: () => _toggle(FieldGroup.energy),
          onClear: () => _set(TaskField.energy, Task.fromJson({...task.toJson(), 'complexity': null})),
        ),
      if (satisfaction != null)
        _ValueChip(
          id: 'satisfaction',
          label: satisfaction.label,
          icon: satisfaction.icon,
          color: satisfaction.color,
          onTap: () => _toggle(FieldGroup.satisfaction),
          onClear: () => _set(
            TaskField.satisfaction,
            Task.fromJson({...task.toJson(), 'satisfaction': null, 'mood': null}),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final values = _valueChips(moody);
    final suggestions = task.category == null ? widget.suggestedCategories : const <String>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in suggestions)
                  _SuggestionChip(
                    name: name,
                    onTap: () => _pickCategory(name),
                    onDismiss: () => widget.onDismissSuggestion?.call(name),
                  ),
              ],
            ),
          ),
        if (values.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: values),
          ),
        // Solo se ve lo que falta por responder. Tiempo agrupa varios datos, así
        // que siempre está disponible.
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            if (task.category == null)
              _CategoryButton(
                key: const ValueKey('field-category'),
                open: _open == FieldGroup.category,
                missing: widget.missing.contains(FieldGroup.category),
                onTap: () => _toggle(FieldGroup.category),
              ),
            _GroupIcon(
              key: const ValueKey('field-time'),
              tooltip: 'Tiempo',
              icon: Icons.schedule_rounded,
              open: _open == FieldGroup.time,
              missing: widget.missing.contains(FieldGroup.time),
              onTap: () => _toggle(FieldGroup.time),
            ),
            if (EnergyDemand.of(task) == null)
              _GroupIcon(
                key: const ValueKey('field-energy'),
                tooltip: 'Energía',
                icon: Icons.bolt_rounded,
                open: _open == FieldGroup.energy,
                onTap: () => _toggle(FieldGroup.energy),
              ),
            if (task.importance == null)
              _GroupIcon(
                key: const ValueKey('field-priority'),
                tooltip: 'Prioridad',
                icon: Icons.outlined_flag_rounded,
                open: _open == FieldGroup.priority,
                missing: widget.missing.contains(FieldGroup.priority),
                onTap: () => _toggle(FieldGroup.priority),
              ),
            if (SatisfactionLevel.of(task) == null)
              _GroupIcon(
                key: const ValueKey('field-satisfaction'),
                tooltip: 'Satisfacción',
                icon: Icons.sentiment_satisfied_rounded,
                open: _open == FieldGroup.satisfaction,
                missing: widget.missing.contains(FieldGroup.satisfaction),
                onTap: () => _toggle(FieldGroup.satisfaction),
              ),
          ],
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
      onSelect: (value) => _choose(TaskField.energy, task.copyWith(complexity: value.complexity)),
    ),
    FieldGroup.priority => _options<int>(
      title: 'Prioridad',
      values: const [3, 2, 1],
      label: TaskLabels.priority,
      selected: task.importance,
      icon: (_) => Icons.flag_rounded,
      iconColor: AppColors.priority,
      onSelect: (value) => _choose(TaskField.priority, task.copyWith(importance: value)),
    ),
    FieldGroup.satisfaction => _options<SatisfactionLevel>(
      title: '¿Cómo te hace sentir?',
      values: SatisfactionLevel.values,
      label: (value) => value.label,
      selected: SatisfactionLevel.of(task),
      icon: (value) => value.icon,
      iconColor: (value) => value.color,
      onSelect: (value) => _choose(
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
                visualDensity: VisualDensity.compact,
                label: Text(_tabLabel(value)),
                selected: tab == value,
                onSelected: (_) => setState(() => _tab = value),
              ),
          ],
        ),
        const SizedBox(height: 6),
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
    TimeTab.date => 'Fecha',
    TimeTab.start => task.isEvent ? 'Inicio' : 'Hora',
    TimeTab.end => 'Fin',
    TimeTab.duration => 'Duración',
    TimeTab.deadline => 'Límite',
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
                ActionChip(label: const Text('Hoy'), onPressed: () => _choose(TaskField.date, task.copyWith(scheduledDate: day))),
                ActionChip(
                  label: const Text('Mañana'),
                  onPressed: () => _choose(TaskField.date, task.copyWith(scheduledDate: DateTime(day.year, day.month, day.day + 1))),
                ),
              ],
            ),
            CalendarDatePicker(
              key: ValueKey('date-${task.scheduledDate}'),
              initialDate: task.scheduledDate != null && !task.scheduledDate!.isBefore(day) ? task.scheduledDate! : day,
              firstDate: day,
              lastDate: DateTime(day.year + 3, 12, 31),
              onDateChanged: (value) => _choose(TaskField.date, task.copyWith(scheduledDate: value)),
            ),
          ],
        );
      case TimeTab.start:
        return TimeWheel(
          key: const ValueKey('wheel-start'),
          hour: task.scheduledHour,
          minute: task.scheduledMinute,
          allowNone: false,
          onChanged: (time) {
            if (time == null) return;
            _choose(
              TaskField.time,
              task.copyWith(
                scheduledHour: time.hour,
                scheduledMinute: time.minute,
                scheduledDate: task.scheduledDate ?? day,
              ),
            );
          },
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
        return TimeWheel(
          key: const ValueKey('wheel-end'),
          hour: end?.hour ?? (start.hour + 1) % 24,
          minute: end?.minute ?? start.minute,
          allowNone: false,
          onChanged: (time) {
            if (time == null) return;
            var finish = DateTime(start.year, start.month, start.day, time.hour, time.minute);
            // Un fin anterior al inicio termina al día siguiente.
            if (!finish.isAfter(start)) finish = finish.add(const Duration(days: 1));
            _choose(TaskField.endTime, task.copyWith(durationMinutes: finish.difference(start).inMinutes));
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
                  onPressed: () => _choose(TaskField.duration, task.copyWith(durationMinutes: suggested)),
                ),
              ),
            DurationWheel(
              minutes: task.durationMinutes,
              onChanged: (minutes) {
                if (minutes == null) {
                  widget.onDurationUnknown?.call(true);
                  _choose(TaskField.duration, task.copyWith(clearDurationMinutes: true));
                } else {
                  widget.onDurationUnknown?.call(false);
                  _choose(TaskField.duration, task.copyWith(durationMinutes: minutes));
                }
              },
            ),
          ],
        );
      case TimeTab.deadline:
        return CalendarDatePicker(
          key: ValueKey('deadline-${task.deadline}'),
          initialDate: task.deadline != null && !task.deadline!.isBefore(day) ? task.deadline! : day,
          firstDate: day,
          lastDate: DateTime(day.year + 3, 12, 31),
          onDateChanged: (value) => _choose(TaskField.deadline, task.copyWith(deadline: DateTime(value.year, value.month, value.day, 23, 59))),
        );
    }
  }
}

/// Valor elegido: tocarlo permite cambiarlo y la X lo retira.
class _ValueChip extends StatelessWidget {
  const _ValueChip({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    required this.onClear,
    this.color,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppColors.electricBlue;
    return Material(
      color: tint.withValues(alpha: 0.13),
      shape: const StadiumBorder(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              key: ValueKey('value-$id'),
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 2, 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 14, color: tint),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: context.moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkResponse(
            key: ValueKey('clear-$id'),
            onTap: onClear,
            radius: 14,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(3, 6, 8, 6),
              child: Icon(Icons.close_rounded, size: 14, color: context.moody.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Categoría sugerida por el texto. Tocarla la elige; la X la descarta.
class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.name, required this.onTap, required this.onDismiss});

  final String name;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final color = TaskLabels.categoryColor(name);
    return Material(
      shape: StadiumBorder(side: BorderSide(color: color.withValues(alpha: 0.55))),
      color: Colors.transparent,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              key: ValueKey('category-suggestion-$name'),
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 5, 2, 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome_rounded, size: 13, color: color),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: context.moody.textPrimary, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkResponse(
            key: ValueKey('suggestion-dismiss-$name'),
            onTap: onDismiss,
            radius: 14,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(3, 5, 8, 5),
              child: Icon(Icons.close_rounded, size: 13, color: context.moody.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({super.key, required this.open, required this.missing, required this.onTap});

  final bool open;
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = missing ? AppColors.amber : moody.textSecondary;
    return Material(
      color: missing ? AppColors.amber.withValues(alpha: 0.16) : moody.surfaceSunken,
      shape: StadiumBorder(side: open ? BorderSide(color: color, width: 1.4) : BorderSide.none),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sell_rounded, size: 15, color: color),
              const SizedBox(width: 5),
              Text('Categoría', style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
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
    required this.open,
    required this.onTap,
    this.missing = false,
  });

  final String tooltip;
  final IconData icon;
  final bool open;
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final tint = missing ? AppColors.amber : moody.textSecondary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: missing ? AppColors.amber.withValues(alpha: 0.16) : moody.surfaceSunken,
        shape: CircleBorder(side: open ? BorderSide(color: tint, width: 1.4) : BorderSide.none),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(dimension: 34, child: Icon(icon, size: 18, color: tint)),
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
            child: Text(_error!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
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
            FilledButton.tonal(
              key: const ValueKey('duration-apply'),
              onPressed: _apply,
              child: const Text('Listo'),
            ),
          ],
        ),
      ],
    );
  }
}
