// Qué hace: Calendario: el mes en semanas verticales y, al tocar un día, su línea
//   de tiempo con las rutinas editables.
// Usado por: screens/shell_screen.dart
// Depende de: models/task.dart, models/user_profile.dart, screens/flows.dart,
//   services/haptics.dart, services/keyboard_guard.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/day_timeline.dart, widgets/input_bar.dart,
//   widgets/month_agenda.dart, widgets/routine_editor.dart, widgets/ui_kit.dart,
//   paquete provider
// Notas: Tocar un espacio vacío crea a esa hora. Ya no hay vista de pendientes: se
//   consultan desde el Home.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../services/keyboard_guard.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/day_timeline.dart';
import '../widgets/input_bar.dart' show kFloatingBarClearance;
import '../widgets/month_agenda.dart';
import '../widgets/routine_editor.dart';
import '../widgets/ui_kit.dart';
import 'flows.dart';

const _weekdayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

/// Calendario: el mes en semanas que se desplazan en vertical y, al tocar un
/// día, su línea de tiempo completa. Tocar un espacio vacío crea a esa hora y
/// las rutinas se pueden modificar desde aquí.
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
  /// Día abierto; `null` muestra el mes.
  DateTime? _day;

  /// Último día abierto, para que el mes vuelva a mostrarlo.
  DateTime? _focus;

  /// La lista completa sin horario ocupa temporalmente el sitio de la rejilla.
  bool _untimedOpen = false;

  /// Tarjetas sin horario visibles sobre la rejilla.
  static const _untimedVisible = 2;

  static DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

  void _open(DateTime day) {
    Haptics.selection();
    dismissKeyboard();
    setState(() {
      _day = _dayOf(day);
      _focus = _day;
      _untimedOpen = false;
    });
  }

  void _backToMonth() {
    Haptics.selection();
    dismissKeyboard();
    setState(() => _day = null);
  }

  List<AgendaItem> _itemsFor(AppController controller, DateTime day) {
    final tasks = controller.tasksOn(day).where((task) => !task.isNote && task.resolution != TaskResolution.cancelled);
    final items = <(int, AgendaItem)>[
      for (final task in tasks)
        (
          task.scheduledStart == null ? 24 * 60 : task.scheduledStart!.hour * 60 + task.scheduledStart!.minute,
          AgendaItem(
            id: task.id,
            title: task.title,
            kind: task.isEvent ? AgendaKind.event : AgendaKind.task,
            start: task.allDay ? null : task.scheduledStart,
            done: task.isClosed,
          ),
        ),
      for (final routine in controller.routinesOn(day))
        (
          routine.start,
          AgendaItem(
            title: routine.name,
            kind: AgendaKind.routine,
            start: DateTime(day.year, day.month, day.day).add(Duration(minutes: routine.start)),
          ),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, item) in items) item];
  }

  Future<void> _editRoutine(AppController controller, RoutineBlock block) async {
    final index = block.index;
    if (index == null || index >= controller.profile.fixedRoutines.length) return;
    final routine = controller.profile.fixedRoutines[index];
    final result = await showRangeEditor(context, range: EditableRange.from(routine.timeRange, name: routine.name));
    if (result == null || !mounted) return;
    final range = result.range;
    final saved = await controller.updateRoutine(
      index,
      result.delete || range == null
          ? null
          : FixedRoutine(name: range.name.trim().isEmpty ? routine.name : range.name.trim(), timeRange: range.toRange()),
    );
    if (mounted) AppFlows.showResult(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final day = _day;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: AnimatedSwitcher(
          duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(animation), child: child),
          ),
          child: day == null
              ? KeyedSubtree(
                  key: const ValueKey('calendar-month'),
                  child: MonthAgenda(
                    today: controller.now,
                    focus: _focus,
                    itemsFor: (date) => _itemsFor(controller, date),
                    onOpenDay: _open,
                  ),
                )
              : KeyedSubtree(key: ValueKey('calendar-day-$day'), child: _dayView(context, controller, day)),
        ),
      ),
    );
  }

  Widget _dayView(BuildContext context, AppController controller, DateTime day) {
    final moody = context.moody;
    final today = _dayOf(controller.now);
    final dayTasks = controller.tasksOn(day);
    final untimed = dayTasks.where((task) => task.scheduledStart == null).toList()
      ..sort((a, b) => (a.isActive ? 0 : 1).compareTo(b.isActive ? 0 : 1));
    final hiddenUntimed = untimed.length - _untimedVisible;
    final month = TaskLabels.months[day.month - 1];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
          child: Row(
            children: [
              TextButton.icon(
                key: const ValueKey('calendar-back'),
                onPressed: _backToMonth,
                icon: const Icon(Icons.chevron_left_rounded),
                label: Text('${month[0].toUpperCase()}${month.substring(1)}', style: AppText.pill.copyWith(fontSize: 15)),
              ),
              Expanded(
                child: Text(
                  '${_weekdayNames[day.weekday - 1]} ${day.day}${day == today ? ' · hoy' : ''}',
                  key: const ValueKey('calendar-day-title'),
                  textAlign: TextAlign.center,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 16),
                ),
              ),
              IconButton(
                tooltip: 'Día anterior',
                visualDensity: VisualDensity.compact,
                onPressed: () => _open(day.subtract(const Duration(days: 1))),
                icon: Icon(Icons.chevron_left_rounded, color: moody.textSecondary),
              ),
              IconButton(
                tooltip: 'Día siguiente',
                visualDensity: VisualDensity.compact,
                onPressed: () => _open(DateTime(day.year, day.month, day.day + 1)),
                icon: Icon(Icons.chevron_right_rounded, color: moody.textSecondary),
              ),
            ],
          ),
        ),
        if (!_untimedOpen || hiddenUntimed <= 0) ...[
          for (final task in untimed.take(_untimedVisible))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: _UntimedTile(
                task: task,
                onOpen: () => AppFlows.openTask(context, task),
                onToggle: () => AppFlows.toggleComplete(context, task),
              ),
            ),
          if (hiddenUntimed > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ActionChip(
                key: const ValueKey('untimed-more'),
                visualDensity: VisualDensity.compact,
                labelStyle: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
                label: Text('+$hiddenUntimed ${hiddenUntimed == 1 ? 'actividad' : 'actividades'} sin horario'),
                onPressed: () {
                  Haptics.selection();
                  setState(() => _untimedOpen = true);
                },
              ),
            ),
        ],
        const SizedBox(height: 2),
        Expanded(
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
            child: _untimedOpen && hiddenUntimed > 0
                ? ListView(
                    key: const ValueKey('untimed-list'),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, kFloatingBarClearance),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('Sin horario · ${untimed.length}', style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15)),
                          ),
                          TextButton(
                            key: const ValueKey('untimed-close'),
                            onPressed: () => setState(() => _untimedOpen = false),
                            child: const Text('Cerrar'),
                          ),
                        ],
                      ),
                      for (final task in untimed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: _UntimedTile(
                            task: task,
                            onOpen: () => AppFlows.openTask(context, task),
                            onToggle: () => AppFlows.toggleComplete(context, task),
                          ),
                        ),
                    ],
                  )
                : _DayGridView(
                    key: ValueKey('page-title-Calendario-$day'),
                    day: day,
                    tasks: dayTasks,
                    creatingAt: widget.creatingAt,
                    onCreateAt: widget.onCreateAt,
                    onOpenRoutine: (block) => _editRoutine(controller, block),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Rejilla de 24 horas de un día; empieza mostrando desde las 7.
class _DayGridView extends StatefulWidget {
  const _DayGridView({
    super.key,
    required this.day,
    required this.tasks,
    required this.creatingAt,
    required this.onCreateAt,
    required this.onOpenRoutine,
  });

  final DateTime day;
  final List<Task> tasks;
  final ValueListenable<DateTime?>? creatingAt;
  final ValueChanged<DateTime> onCreateAt;
  final ValueChanged<RoutineBlock> onOpenRoutine;

  @override
  State<_DayGridView> createState() => _DayGridViewState();
}

class _DayGridViewState extends State<_DayGridView> {
  final _scroll = ScrollController(initialScrollOffset: 7 * DayGrid.hourHeight);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    return ListView(
      key: const ValueKey('page-title-Calendario'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 6, 16, kFloatingBarClearance),
      children: [
        ValueListenableBuilder<DateTime?>(
          valueListenable: widget.creatingAt ?? const _NoSlot(),
          builder: (context, creatingAt, _) => DayGrid(
            day: widget.day,
            tasks: widget.tasks,
            now: controller.now,
            routines: controller.routinesOn(widget.day),
            creatingAt: creatingAt,
            onOpen: (task) => AppFlows.openTask(context, task),
            onCreateAt: widget.onCreateAt,
            onOpenRoutine: widget.onOpenRoutine,
          ),
        ),
      ],
    );
  }
}

/// Tarjeta delgada de una actividad sin hora, para no quitarle sitio a la rejilla.
class _UntimedTile extends StatelessWidget {
  const _UntimedTile({required this.task, required this.onOpen, required this.onToggle});

  final Task task;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = task.isEvent ? AppColors.electricBlue : AppColors.leafDeep;
    return MoodyCard(
      key: ValueKey('untimed-${task.id}'),
      depth: 0,
      color: moody.surfaceSunken,
      padding: EdgeInsets.zero,
      onTap: onOpen,
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            const SizedBox(width: 10),
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(
                  color: task.isCompleted ? moody.textMuted : moody.textPrimary,
                  fontSize: 13.5,
                  decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            if (!task.isEvent)
              IconButton(
                key: ValueKey('untimed-check-${task.id}'),
                tooltip: task.isCompleted ? 'Marcar como pendiente' : 'Completar',
                visualDensity: VisualDensity.compact,
                onPressed: onToggle,
                icon: Icon(
                  task.isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: task.isCompleted ? AppColors.leafDeep : moody.textMuted,
                ),
              ),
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
