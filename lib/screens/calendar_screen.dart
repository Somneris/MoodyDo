import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/home_components.dart';
import '../widgets/ui_kit.dart';
import 'flows.dart';

/// Calendario semanal: tira de días con indicadores de carga y la agenda del
/// día elegido, más las tareas pendientes sin fecha.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.wide = false});

  final bool wide;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime? _selected;
  bool _pendingMode = false;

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
    final busyMinutes = dayTasks
        .where((task) => !task.isCompleted && task.scheduledStart != null)
        .fold<int>(0, (sum, task) => sum + (task.durationMinutes ?? 60));

    void select(DateTime day) {
      Haptics.selection();
      setState(() => _selected = _day(day));
    }

    final weekCard = MoodyCard(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Semana anterior',
                onPressed: () => select(selected.subtract(const Duration(days: 7))),
                icon: Icon(Icons.chevron_left_rounded, color: moody.textSecondary),
              ),
              Expanded(
                child: Text(
                  '${TaskLabels.months[selected.month - 1][0].toUpperCase()}${TaskLabels.months[selected.month - 1].substring(1)} ${selected.year}',
                  textAlign: TextAlign.center,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary),
                ),
              ),
              IconButton(
                tooltip: 'Semana siguiente',
                onPressed: () => select(selected.add(const Duration(days: 7))),
                icon: Icon(Icons.chevron_right_rounded, color: moody.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final day in days)
                Expanded(
                  child: _DayCell(
                    day: day,
                    selected: day == selected,
                    isToday: day == today,
                    load: controller.tasksOn(day).where((t) => !t.isCompleted).length,
                    onTap: () => select(day),
                  ),
                ),
            ],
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
    final pending = <Widget>[
      group('Vencidas', 'Pasó su fecha límite (tareas) o su hora (eventos) sin completarse.', groups.overdue, AppColors.red),
      group('Sin programar', 'Ábrelas y pulsa "Buscar horario" para recibir alternativas.', groups.unscheduled, AppColors.amber),
      group('Programadas', 'Pendientes con fecha asignada.', groups.scheduled, AppColors.cyan),
    ];
    final modeSwitch = Padding(
      padding: const EdgeInsets.only(bottom: 12),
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

    final agenda = <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(
              TaskLabels.day(selected, today: today),
              style: AppText.sectionTitle.copyWith(color: moody.textPrimary),
            ),
          ),
          if (dayTasks.isNotEmpty)
            TonalChip(
              dense: true,
              icon: Icons.timelapse_rounded,
              label: busyMinutes >= 60
                  ? '${(busyMinutes / 60).toStringAsFixed(busyMinutes % 60 == 0 ? 0 : 1)} h ocupadas'
                  : '$busyMinutes min ocupados',
              color: AppColors.cyan,
            ),
        ],
      ),
      const SizedBox(height: 10),
      if (dayTasks.isEmpty)
        const EmptyState(
          icon: Icons.event_available_rounded,
          title: 'Nada agendado este día',
          message: 'Escribe una tarea abajo y pide un horario recomendado.',
        )
      else
        for (final task in dayTasks) ...[
          TaskTile(
            task: task,
            onOpen: () => AppFlows.openTask(context, task),
            onToggleComplete: () => AppFlows.toggleComplete(context, task),
          ),
          const SizedBox(height: 10),
        ],
    ];

    if (widget.wide) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 420,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 12, 24),
                  children: [modeSwitch, if (!_pendingMode) weekCard],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 18, 24),
                  children: _pendingMode ? pending : agenda,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      key: const ValueKey('page-title-Calendario'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
      children: [
        modeSwitch,
        if (_pendingMode) ...pending else ...[weekCard, const SizedBox(height: 14), ...agenda],
      ],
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
            gradient: selected ? AppGradients.electric : null,
            border: isToday && !selected ? Border.all(color: AppColors.cyan.withValues(alpha: 0.7)) : null,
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
                        color: selected ? Colors.white : AppColors.cyan,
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
