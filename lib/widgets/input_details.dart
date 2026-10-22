import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

enum _ManualField { none, category, date, priority, mood, duration, flexibility }

enum _DateEditor { quick, calendar, timeOptions, timePicker }

class InputDetails extends StatefulWidget {
  const InputDetails({
    super.key,
    required this.date,
    required this.hour,
    required this.minute,
    required this.category,
    required this.priority,
    required this.mood,
    required this.durationMinutes,
    required this.flexibility,
    required this.onDateSelected,
    required this.onTimeSelected,
    required this.onDateRemoved,
    required this.onTimeRemoved,
    required this.onCategorySelected,
    required this.onPrioritySelected,
    required this.onMoodSelected,
    required this.onDurationSelected,
    required this.onDurationRemoved,
    required this.onFlexibilitySelected,
  });

  final DateTime? date;
  final int? hour;
  final int? minute;
  final String? category;
  final int? priority;
  final Mood? mood;
  final int? durationMinutes;
  final TaskSchedulingFlexibility? flexibility;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<TimeOfDay> onTimeSelected;
  final VoidCallback onDateRemoved;
  final VoidCallback onTimeRemoved;
  final ValueChanged<String> onCategorySelected;
  final ValueChanged<int> onPrioritySelected;
  final ValueChanged<Mood> onMoodSelected;
  final ValueChanged<int> onDurationSelected;
  final VoidCallback onDurationRemoved;
  final ValueChanged<TaskSchedulingFlexibility> onFlexibilitySelected;

  @override
  State<InputDetails> createState() => _InputDetailsState();
}

class _InputDetailsState extends State<InputDetails> {
  final _hourController = FixedExtentScrollController();
  final _minuteController = FixedExtentScrollController();
  final _periodController = FixedExtentScrollController();
  _ManualField _activeField = _ManualField.none;
  _DateEditor _dateEditor = _DateEditor.quick;
  DateTime _calendarDate = DateTime.now();
  int _hour = 9;
  int _minute = 0;
  int _period = 0;

  void _openDateEditor() {
    setState(() {
      _activeField = _ManualField.date;
      _dateEditor = _DateEditor.quick;
      _calendarDate = _calendarInitialDate(widget.date);
    });
  }

  DateTime _calendarInitialDate(DateTime? date) {
    final now = DateTime.now();
    final firstDate = DateTime(now.year, now.month, now.day);
    final lastDate = DateTime(now.year + 5, 12, 31);
    final candidate = date ?? firstDate;
    if (candidate.isBefore(firstDate)) return firstDate;
    if (candidate.isAfter(lastDate)) return lastDate;
    return DateTime(candidate.year, candidate.month, candidate.day);
  }

  void _chooseDate(DateTime date) {
    widget.onDateSelected(DateTime(date.year, date.month, date.day));
    setState(() => _dateEditor = _DateEditor.timeOptions);
  }

  void _openTimePicker() {
    final hour = widget.hour ?? 9;
    setState(() {
      _hour = hour % 12 == 0 ? 12 : hour % 12;
      _minute = widget.minute ?? 0;
      _period = hour >= 12 ? 1 : 0;
      _dateEditor = _DateEditor.timePicker;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _dateEditor != _DateEditor.timePicker) return;
      _hourController.jumpToItem(_hour - 1);
      _minuteController.jumpToItem(_minute);
      _periodController.jumpToItem(_period);
    });
  }

  void _confirmTime() {
    final hour24 = (_hour % 12) + (_period == 1 ? 12 : 0);
    widget.onTimeSelected(TimeOfDay(hour: hour24, minute: _minute));
    setState(() => _activeField = _ManualField.none);
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    _periodController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        decoration: AppSurfaces.sunken(context, radius: 18),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: _activeField == _ManualField.none
            ? _buildIconRow()
            : AnimatedSwitcher(
                duration: AppMotion.duration(
                  context,
                  const Duration(milliseconds: 220),
                ),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _buildEditor(),
              ),
      ),
    );
  }

  Widget _buildIconRow() {
    return Row(
      key: const ValueKey('input-detail-icons'),
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _DetailButton(
          icon: Icons.list_alt_rounded,
          label: 'Categoría',
          selected: widget.category != null,
          onTap: () => setState(() => _activeField = _ManualField.category),
        ),
        _DetailButton(
          icon: Icons.calendar_today_rounded,
          label: 'Fecha',
          selected: widget.date != null,
          onTap: _openDateEditor,
        ),
        _DetailButton(
          icon: Icons.flag_rounded,
          label: 'Prioridad',
          selected: widget.priority != null,
          onTap: () => setState(() => _activeField = _ManualField.priority),
        ),
        _DetailButton(
          icon: Icons.emoji_emotions_rounded,
          label: 'Ánimo',
          selected: widget.mood != null,
          onTap: () => setState(() => _activeField = _ManualField.mood),
        ),
        _DetailButton(
          icon: Icons.hourglass_bottom_rounded,
          label: 'Duración',
          selected: widget.durationMinutes != null,
          onTap: () => setState(() => _activeField = _ManualField.duration),
        ),
        _DetailButton(
          icon: Icons.lock_open_rounded,
          label: 'Flexibilidad',
          selected: widget.flexibility != null,
          onTap: () => setState(() => _activeField = _ManualField.flexibility),
        ),
      ],
    );
  }

  Widget _buildEditor() {
    return switch (_activeField) {
      _ManualField.category => _optionEditor(
        key: 'category-editor',
        options: const ['Personal', 'Trabajo', 'Estudio'],
        onSelect: (value) {
          widget.onCategorySelected(value);
          _closeEditor();
        },
      ),
      _ManualField.priority => _priorityEditor(),
      _ManualField.mood => _moodEditor(),
      _ManualField.duration => _durationEditor(),
      _ManualField.flexibility => _flexibilityEditor(),
      _ManualField.date =>
        _dateEditor == _DateEditor.calendar
            ? _calendarEditor()
            : _dateEditor == _DateEditor.timeOptions
            ? _timeOptionsEditor()
            : _dateEditor == _DateEditor.timePicker
            ? _timePickerEditor()
            : _quickDateEditor(),
      _ManualField.none => const SizedBox.shrink(),
    };
  }

  Widget _optionEditor({
    required String key,
    required List<String> options,
    required ValueChanged<String> onSelect,
  }) {
    return Row(
      key: ValueKey(key),
      children: [
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: options
                .map(
                  (option) => _ChoiceChip(
                    label: option,
                    selected: option == widget.category,
                    onTap: () => onSelect(option),
                  ),
                )
                .toList(),
          ),
        ),
        _closeButton(),
      ],
    );
  }

  Widget _priorityEditor() {
    const priorities = [
      (value: 1, label: 'Baja', color: AppColors.priorityLow),
      (value: 2, label: 'Media', color: AppColors.priorityOrange),
      (value: 3, label: 'Alta', color: AppColors.priorityRed),
    ];
    return Row(
      key: const ValueKey('priority-editor'),
      children: [
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: priorities
                .map(
                  (priority) => ChoiceChip(
                    selected: widget.priority == priority.value,
                    onSelected: (_) {
                      widget.onPrioritySelected(priority.value);
                      _closeEditor();
                    },
                    avatar: Icon(
                      Icons.flag_rounded,
                      size: 16,
                      color: priority.color,
                    ),
                    label: Text(priority.label),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: priority.color,
                    ),
                    backgroundColor: Color.lerp(
                      Theme.of(context).colorScheme.surface,
                      priority.color,
                      0.1,
                    ),
                    selectedColor: Color.lerp(
                      Theme.of(context).colorScheme.surface,
                      priority.color,
                      0.22,
                    ),
                    side: BorderSide.none,
                  ),
                )
                .toList(),
          ),
        ),
        _closeButton(),
      ],
    );
  }

  Widget _moodEditor() {
    return Row(
      key: const ValueKey('mood-editor'),
      children: [
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: const [Mood.happy, Mood.neutral, Mood.stressed]
                .map(
                  (mood) => IconButton(
                    tooltip: _moodLabel(mood),
                    onPressed: () {
                      widget.onMoodSelected(mood);
                      _closeEditor();
                    },
                    icon: Text(
                      _moodEmoji(mood),
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        _closeButton(),
      ],
    );
  }

  Widget _durationEditor() => Column(
    key: const ValueKey('duration-editor'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [15, 30, 45, 60, 90, 120]
                  .map(
                    (minutes) => _ChoiceChip(
                      label: '$minutes min',
                      selected: widget.durationMinutes == minutes,
                      onTap: () {
                        widget.onDurationSelected(minutes);
                        _closeEditor();
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
          _closeButton(),
        ],
      ),
      if (widget.durationMinutes != null)
        _editorActions(
          onRemove: () {
            widget.onDurationRemoved();
            _closeEditor();
          },
        ),
    ],
  );

  Widget _flexibilityEditor() {
    const options = [
      (value: TaskSchedulingFlexibility.fixed, label: 'Fija', icon: Icons.lock_rounded, color: AppColors.priorityRed),
      (value: TaskSchedulingFlexibility.reprogrammable, label: 'Reprogramable', icon: Icons.lock_open_rounded, color: AppColors.greenDeep),
    ];
    return Row(
      key: const ValueKey('flexibility-editor'),
      children: [
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: options
                .map(
                  (option) => ChoiceChip(
                    selected: widget.flexibility == option.value,
                    onSelected: (_) {
                      widget.onFlexibilitySelected(option.value);
                      _closeEditor();
                    },
                    avatar: Icon(option.icon, size: 16, color: option.color),
                    label: Text(option.label),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: option.color,
                    ),
                    backgroundColor: Color.lerp(
                      Theme.of(context).colorScheme.surface,
                      option.color,
                      0.1,
                    ),
                    selectedColor: Color.lerp(
                      Theme.of(context).colorScheme.surface,
                      option.color,
                      0.22,
                    ),
                    side: BorderSide.none,
                  ),
                )
                .toList(),
          ),
        ),
        _closeButton(),
      ],
    );
  }

  Widget _quickDateEditor() {
    final today = DateTime.now();
    final nextMondayOffset = (8 - today.weekday) % 7;
    final nextWeek = today.add(
      Duration(days: nextMondayOffset == 0 ? 7 : nextMondayOffset),
    );
    return Column(
      key: const ValueKey('date-quick-options'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 7,
                runSpacing: 6,
                children: [
                  _ChoiceChip(label: 'Hoy', onTap: () => _chooseDate(today)),
                  _ChoiceChip(
                    label: 'Mañana',
                    onTap: () =>
                        _chooseDate(today.add(const Duration(days: 1))),
                  ),
                  _ChoiceChip(
                    label: 'Siguiente semana',
                    onTap: () => _chooseDate(nextWeek),
                  ),
                  _ChoiceChip(
                    label: 'Elegir',
                    icon: Icons.calendar_month_rounded,
                    onTap: () => setState(() {
                      _calendarDate = _calendarInitialDate(widget.date);
                      _dateEditor = _DateEditor.calendar;
                    }),
                  ),
                ],
              ),
            ),
            _closeButton(),
          ],
        ),
        if (widget.date != null) ...[
          const SizedBox(height: 5),
          _editorActions(
            onRemove: () {
              widget.onDateRemoved();
              _closeEditor();
            },
          ),
        ],
      ],
    );
  }

  Widget _calendarEditor() {
    final today = DateTime.now();
    return Column(
      key: const ValueKey('date-calendar'),
      mainAxisSize: MainAxisSize.min,
      children: [
        CalendarDatePicker(
          initialDate: _calendarDate,
          firstDate: DateTime(today.year, today.month, today.day),
          lastDate: DateTime(today.year + 5, 12, 31),
          onDateChanged: (date) => setState(() => _calendarDate = date),
        ),
        _editorActions(
          onCancel: _closeEditor,
          onRemove: () {
            widget.onDateRemoved();
            _closeEditor();
          },
          onConfirm: () => _chooseDate(_calendarDate),
        ),
      ],
    );
  }

  Widget _timeOptionsEditor() {
    return Row(
      key: const ValueKey('date-time-options'),
      children: [
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              _ChoiceChip(
                label: 'Elegir hora',
                icon: Icons.schedule_rounded,
                onTap: _openTimePicker,
              ),
              _ChoiceChip(
                label: 'Sin hora',
                icon: Icons.remove_circle_outline_rounded,
                onTap: () {
                  widget.onTimeRemoved();
                  _closeEditor();
                },
              ),
            ],
          ),
        ),
        _closeButton(),
      ],
    );
  }

  Widget _timePickerEditor() {
    return Column(
      key: const ValueKey('time-wheel-picker'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 132,
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: CupertinoPicker(
                  itemExtent: 36,
                  scrollController: _hourController,
                  onSelectedItemChanged: (index) =>
                      setState(() => _hour = index + 1),
                  children: List.generate(
                    12,
                    (index) => _wheelItem('${index + 1}'),
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: CupertinoPicker(
                  itemExtent: 36,
                  scrollController: _minuteController,
                  onSelectedItemChanged: (index) =>
                      setState(() => _minute = index),
                  children: List.generate(
                    60,
                    (index) => _wheelItem(index.toString().padLeft(2, '0')),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: CupertinoPicker(
                  itemExtent: 36,
                  scrollController: _periodController,
                  onSelectedItemChanged: (index) =>
                      setState(() => _period = index),
                  children: [_wheelItem('a.m.'), _wheelItem('p.m.')],
                ),
              ),
            ],
          ),
        ),
        _editorActions(
          onCancel: () => setState(() => _dateEditor = _DateEditor.timeOptions),
          onRemove: () {
            widget.onTimeRemoved();
            _closeEditor();
          },
          onConfirm: _confirmTime,
        ),
      ],
    );
  }

  Widget _wheelItem(String value) => Center(
    child: Text(
      value,
      style: AppText.body.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _editorActions({
    VoidCallback? onCancel,
    VoidCallback? onRemove,
    VoidCallback? onConfirm,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (onRemove != null)
          TextButton.icon(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline_rounded, size: 17),
            label: const Text('Eliminar'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          )
        else
          const SizedBox(width: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onCancel != null)
              IconButton(
                tooltip: 'Cancelar',
                onPressed: onCancel,
                icon: const Icon(Icons.close_rounded),
              ),
            if (onConfirm != null)
              IconButton.filled(
                tooltip: 'Confirmar',
                onPressed: onConfirm,
                icon: const Icon(Icons.check_rounded),
              ),
          ],
        ),
      ],
    );
  }

  Widget _closeButton() => IconButton(
    tooltip: 'Cerrar',
    visualDensity: VisualDensity.compact,
    onPressed: _closeEditor,
    icon: const Icon(Icons.close_rounded, size: 19),
  );

  void _closeEditor() => setState(() => _activeField = _ManualField.none);

  String _moodEmoji(Mood mood) => switch (mood) {
    Mood.happy => '😊',
    Mood.neutral => '😐',
    Mood.stressed => '😠',
    Mood.fun => '🤩',
    Mood.tired => '😴',
  };

  String _moodLabel(Mood mood) => switch (mood) {
    Mood.happy => 'Feliz',
    Mood.neutral => 'Meh',
    Mood.stressed => 'Molesto',
    Mood.fun => 'Divertido',
    Mood.tired => 'Cansado',
  };
}

class _DetailButton extends StatelessWidget {
  const _DetailButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: selected
            ? AppColors.leaf.withValues(alpha: 0.22)
            : context.moody.surfaceSunken,
      ),
      icon: Icon(
        icon,
        size: 19,
        color: selected ? AppColors.leaf : context.moody.textSecondary,
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.onTap,
    this.icon,
    this.selected = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      avatar: icon == null ? null : Icon(icon, size: 15),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: selected ? AppColors.leaf : context.moody.textPrimary,
      ),
      backgroundColor: selected
          ? AppColors.leaf.withValues(alpha: 0.2)
          : context.moody.surfaceSunken,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
    );
  }
}
