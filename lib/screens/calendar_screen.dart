// Qué hace: Calendario: semana o mes para elegir el día y rejilla de 24 horas.
//   Tocar un espacio vacío abre la creación a esa hora.
// Usado por: screens/shell_screen.dart
// Depende de: models/task.dart, screens/flows.dart, services/haptics.dart,
//   state/app_controller.dart, theme/app_theme.dart, widgets/day_timeline.dart,
//   widgets/home_components.dart, widgets/input_bar.dart, widgets/ui_kit.dart,
//   paquete provider
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../services/haptics.dart';
import '../services/keyboard_guard.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/day_timeline.dart';
import '../widgets/home_components.dart';
import '../widgets/input_bar.dart' show kFloatingBarClearance;
import '../widgets/ui_kit.dart';
import 'flows.dart';

/// Calendario: semana o mes para elegir el día y la rejilla de 24 horas de ese
/// día. Tocar un espacio vacío abre la creación a esa hora.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.onCreateAt, this.creatingAt});

  /// Hora en la que se está creando una actividad, para señalarla en la rejilla.
  final ValueListenable<DateTime?>? creatingAt;

  /// Abre la creación con esa fecha y hora.
  final ValueChanged<DateTime> onCreateAt;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime? _selected;
  bool _pendingMode = false;
  bool _monthExpanded = false;

  /// Empieza mostrando desde las 7, sin obligar a recorrer la madrugada.
  final _gridScroll = ScrollController(initialScrollOffset: 7 * DayGrid.hourHeight);

  @override
  void dispose() {
    _gridScroll.dispose();
    super.dispose();
  }

  static DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final today = _day(controller.now);
    final selected = _selected ?? today;
    final weekStart = DateTime(selected.year, selected.month, selected.day - (selected.weekday - 1));
    final days = [for (var i = 0; i < 7; i++) DateTime(weekStart.year, weekStart.month, weekStart.day + i)];
    final dayTasks = controller.tasksOn(selected);

    void select(DateTime day, {bool collapse = false}) {
      Haptics.selection();
      dismissKeyboard();
      setState(() {
        _selected = _day(day);
        if (collapse) _monthExpanded = false;
      });
    }

    // Vista mensual: semanas completas (lunes a domingo) del mes elegido.
    final monthStart = DateTime(selected.year, selected.month);
    final gridStart = DateTime(monthStart.year, monthStart.month, 1 - (monthStart.weekday - 1));
    final daysInMonth = DateTime(selected.year, selected.month + 1, 0).day;
    final weeks = ((monthStart.weekday - 1 + daysInMonth) / 7).ceil();
    String monthLabel(DateTime d) {
      final name = TaskLabels.months[d.month - 1];
      return '${name[0].toUpperCase()}${name.substring(1)} ${d.year}';
    }

    final weekCard = MoodyCard(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: _monthExpanded ? 'Mes anterior' : 'Semana anterior',
                onPressed: () => select(
                  _monthExpanded
                      ? DateTime(selected.year, selected.month - 1, 1)
                      : selected.subtract(const Duration(days: 7)),
                ),
                icon: Icon(Icons.chevron_left_rounded, color: moody.textSecondary),
              ),
              Expanded(
                child: InkWell(
                  key: const ValueKey('calendar-month-toggle'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Haptics.selection();
                    setState(() => _monthExpanded = !_monthExpanded);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            monthLabel(selected),
                            textAlign: TextAlign.center,
                            style: AppText.cardTitle.copyWith(color: moody.textPrimary),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _monthExpanded ? 0.5 : 0,
                          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                          child: Icon(Icons.expand_more_rounded, color: moody.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: _monthExpanded ? 'Mes siguiente' : 'Semana siguiente',
                onPressed: () => select(
                  _monthExpanded
                      ? DateTime(selected.year, selected.month + 1, 1)
                      : selected.add(const Duration(days: 7)),
                ),
                icon: Icon(Icons.chevron_right_rounded, color: moody.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedSize(
            duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _monthExpanded
                ? Column(
                    key: const ValueKey('calendar-month-grid'),
                    children: [
                      Row(
                        children: [
                          for (final label in TaskLabels.weekdaysShort)
                            Expanded(
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                style: AppText.caption.copyWith(color: moody.textMuted),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      for (var w = 0; w < weeks; w++)
                        Row(
                          children: [
                            for (var d = 0; d < 7; d++)
                              Expanded(
                                child: _MonthDay(
                                  day: DateTime(gridStart.year, gridStart.month, gridStart.day + w * 7 + d),
                                  month: selected.month,
                                  selected: selected,
                                  today: today,
                                  load: controller
                                      .tasksOn(DateTime(gridStart.year, gridStart.month, gridStart.day + w * 7 + d))
                                      .where((t) => t.isActive)
                                      .length,
                                  onTap: (day) => select(day, collapse: true),
                                ),
                              ),
                          ],
                        ),
                    ],
                  )
                : Row(
                    key: const ValueKey('calendar-week-strip'),
                    children: [
                      for (final day in days)
                        Expanded(
                          child: _DayCell(
                            day: day,
                            selected: day == selected,
                            isToday: day == today,
                            load: controller.tasksOn(day).where((t) => t.isActive).length,
                            onTap: () => select(day),
                          ),
                        ),
                    ],
                  ),
          ),
          if (selected != today)
            TextButton(
              onPressed: () => select(today),
              child: const Text('Volver a hoy'),
            ),
        ],
      ),
    );

    final groups = controller.pendingGroups;
    Widget group(String title, String hint, List<Task> tasks, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(width: 4, height: 18, decoration: AppSurfaces.tonal(color, radius: 2, alpha: 1)),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 17))),
            Text('${tasks.length}', style: AppText.pill.copyWith(color: color)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: Text(hint, style: AppText.caption.copyWith(color: moody.textSecondary)),
        ),
        if (tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text('Nada por aquí.', style: AppText.body.copyWith(color: moody.textMuted)),
          )
        else
          for (final task in tasks) ...[
            TaskTile(
              task: task,
              showDay: true,
              onOpen: () => AppFlows.openTask(context, task),
              onToggleComplete: () => AppFlows.toggleComplete(context, task),
            ),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 10),
      ],
    );
    final notes = controller.notes;
    final pending = <Widget>[
      group('Vencidas', 'Pasó su límite o su hora sin completarse.', groups.overdue, AppColors.red),
      group('Sin programar', 'Ábrelas para que Moody les busque un horario.', groups.unscheduled, AppColors.amber),
      group('Programadas', 'Con fecha asignada.', groups.scheduled, AppColors.electricBlue),
      if (notes.isNotEmpty) group('Notas', 'No se planifican hasta que las conviertas.', notes, AppColors.moodNeutral),
    ];
    final modeSwitch = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SegmentedButton<bool>(
        key: const ValueKey('calendar-mode'),
        showSelectedIcon: false,
        segments: [
          const ButtonSegment(value: false, label: Text('Día'), icon: Icon(Icons.today_rounded)),
          ButtonSegment(
            value: true,
            label: Text('Pendientes (${groups.overdue.length + groups.unscheduled.length + groups.scheduled.length})'),
            icon: const Icon(Icons.checklist_rounded),
          ),
        ],
        selected: {_pendingMode},
        onSelectionChanged: (value) {
          Haptics.selection();
          setState(() => _pendingMode = value.first);
        },
      ),
    );

    // Lo que no ocupa una hora concreta va sobre la rejilla.
    final untimed = dayTasks.where((task) => task.scheduledStart == null).toList();

    final Widget body;
    if (_pendingMode) {
      body = ListView(
        key: const ValueKey('calendar-pending'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, kFloatingBarClearance),
        children: pending,
      );
    } else if (_monthExpanded) {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, kFloatingBarClearance),
        children: [weekCard],
      );
    } else {
      body = Column(
        children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: weekCard),
          for (final task in untimed)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: TaskTile(
                task: task,
                onOpen: () => AppFlows.openTask(context, task),
                onToggleComplete: () => AppFlows.toggleComplete(context, task),
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              key: const ValueKey('page-title-Calendario'),
              controller: _gridScroll,
              padding: const EdgeInsets.fromLTRB(12, 8, 16, kFloatingBarClearance),
              children: [
                ValueListenableBuilder<DateTime?>(
                  valueListenable: widget.creatingAt ?? const _NoSlot(),
                  builder: (context, creatingAt, _) => DayGrid(
                    day: selected,
                    tasks: dayTasks,
                    now: controller.now,
                    routines: controller.routinesOn(selected),
                    creatingAt: creatingAt,
                    onOpen: (task) => AppFlows.openTask(context, task),
                    onCreateAt: widget.onCreateAt,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: modeSwitch),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _NoSlot extends ValueListenable<DateTime?> {
  const _NoSlot();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  DateTime? get value => null;
}

/// Día de la vista mensual (más compacto que el de la tira semanal).
class _MonthDay extends StatelessWidget {
  const _MonthDay({
    required this.day,
    required this.month,
    required this.selected,
    required this.today,
    required this.load,
    required this.onTap,
  });

  final DateTime day;
  final int month;
  final DateTime selected;
  final DateTime today;
  final int load;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final isSelected = day == selected;
    final inMonth = day.month == month;
    return Semantics(
      selected: isSelected,
      button: true,
      label: '${day.day} de ${TaskLabels.months[day.month - 1]}, $load pendientes',
      child: InkWell(
        onTap: () => onTap(day),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isSelected ? AppColors.electricBlue : null,
            border: day == today && !isSelected ? Border.all(color: AppColors.electricBlue, width: 1.4) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: AppText.body.copyWith(
                  color: isSelected ? Colors.white : (inMonth ? moody.textPrimary : moody.textMuted.withValues(alpha: 0.5)),
                  fontWeight: day == today ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: load == 0 ? Colors.transparent : (isSelected ? Colors.white : AppColors.electricBlue),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.load,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool isToday;
  final int load;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Semantics(
      selected: selected,
      button: true,
      label: '${TaskLabels.weekdaysShort[day.weekday - 1]} ${day.day}, $load pendientes',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: selected ? AppColors.electricBlue : null,
            border: isToday && !selected ? Border.all(color: AppColors.electricBlue, width: 1.4) : null,
          ),
          child: Column(
            children: [
              Text(
                TaskLabels.weekdaysShort[day.weekday - 1],
                style: AppText.caption.copyWith(color: selected ? Colors.white : moody.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                '${day.day}',
                style: AppText.cardTitle.copyWith(color: selected ? Colors.white : moody.textPrimary),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < load.clamp(0, 3); i++)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? Colors.white : AppColors.electricBlue,
                      ),
                    ),
                  if (load == 0) const SizedBox(height: 5),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
