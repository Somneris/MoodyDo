// Qué hace: Dibuja un día de dos formas: la línea de tiempo de Home y la rejilla de
//   24 horas del Calendario.
// Usado por: screens/calendar_screen.dart, screens/home_screen.dart,
//   state/app_controller.dart
// Depende de: models/task.dart, services/time_format.dart, theme/app_theme.dart,
//   widgets/home_components.dart, widgets/task_fields.dart, widgets/ui_kit.dart
// Notas: Solo presenta; crear, abrir y completar llegan como funciones.
import 'package:flutter/material.dart';

import '../models/task.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'home_components.dart';
import 'task_fields.dart' show formatDuration;
import 'ui_kit.dart';

/// Ancho de la columna de horas; "10:30 p. m." ocupa más que "22:30".
double get _timeColumn => TimeFormat.use24Hours ? 50 : 70;

/// Bloque de una rutina fija de ese día, en minutos desde medianoche.
class RoutineBlock {
  const RoutineBlock(this.name, this.start, this.end, {this.index});

  final String name;
  final int start;
  final int end;

  /// Posición en las rutinas del perfil, para poder editarla.
  final int? index;
}

/// Fin real de una actividad: sin duración conocida no se le asume ocupación.
DateTime _endOf(Task task) => task.hasKnownDuration ? task.scheduledEnd! : task.scheduledStart!;

/// Línea de tiempo vertical de Home: ordena lo agendado y muestra los espacios
/// libres entre actividades.
class DayTimeline extends StatelessWidget {
  const DayTimeline({
    super.key,
    required this.day,
    required this.tasks,
    required this.availableFrom,
    required this.availableUntil,
    required this.now,
    required this.onOpen,
    required this.onToggle,
    this.routines = const [],
    this.creatingAt,
    required this.onCreateAt,
  });

  final DateTime day;
  final List<Task> tasks;

  /// Disponibilidad del día, en minutos desde medianoche. `null` si no hay.
  final int? availableFrom;
  final int? availableUntil;
  final DateTime now;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onToggle;
  final ValueChanged<DateTime> onCreateAt;

  /// Hora en la que el usuario está creando una actividad.
  final DateTime? creatingAt;

  /// Rutinas fijas: ocupan tiempo, así que no cuentan como espacio libre.
  final List<RoutineBlock> routines;

  /// Espacio mínimo que vale la pena mostrar como libre.
  static const _minimumGap = Duration(minutes: 15);

  DateTime _at(int minutes) => DateTime(day.year, day.month, day.day).add(Duration(minutes: minutes));

  @override
  Widget build(BuildContext context) {
    final untimed = tasks.where((task) => task.scheduledStart == null).toList();
    final timed = tasks.where((task) => task.scheduledStart != null).toList()
      ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));

    final rows = <Widget>[];
    final from = availableFrom == null ? null : _at(availableFrom!);
    final until = availableUntil == null ? null : _at(availableUntil!);
    var cursor = from;
    final sameDay = day.year == now.year && day.month == now.month && day.day == now.day;
    if (cursor != null && sameDay && now.isAfter(cursor)) cursor = now;

    void addGap(DateTime? start, DateTime? end) {
      if (start == null || end == null || end.difference(start) < _minimumGap) return;
      rows.add(_FreeRow(
        start: start,
        end: end,
        creating: creatingAt != null && !creatingAt!.isBefore(start) && creatingAt!.isBefore(end),
        onTap: () => onCreateAt(start),
      ));
    }

    // Actividades y rutinas en orden; una rutina nunca se presenta como libre.
    final items = <(DateTime, DateTime, Widget)>[
      for (final task in timed)
        (
          task.scheduledStart!,
          _endOf(task),
          _TimedRow(task: task, onOpen: () => onOpen(task), onToggle: () => onToggle(task)),
        ),
      for (final routine in routines)
        (_at(routine.start), _at(routine.end), _RoutineRow(routine: routine)),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    for (final (start, end, row) in items) {
      addGap(cursor, start);
      rows.add(row);
      if (cursor == null || end.isAfter(cursor)) cursor = end;
    }
    addGap(cursor, until);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final task in untimed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TaskTile(task: task, onOpen: () => onOpen(task), onToggleComplete: () => onToggle(task)),
          ),
        ...rows,
      ],
    );
  }
}

class _TimedRow extends StatelessWidget {
  const _TimedRow({required this.task, required this.onOpen, required this.onToggle});

  final Task task;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: _timeColumn,
            child: Text(
              TaskLabels.time(task.scheduledStart!),
              style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: TaskTile(task: task, onOpen: onOpen, onToggleComplete: onToggle, hideTime: true),
          ),
        ],
      ),
    );
  }
}

class _RoutineRow extends StatelessWidget {
  const _RoutineRow({required this.routine});

  final RoutineBlock routine;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    String clock(int minutes) => TimeFormat.clockMinutes(minutes);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: _timeColumn,
            child: Text(clock(routine.start), style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 12)),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: AppSurfaces.sunken(context, radius: 10),
              child: Text(
                '${routine.name} · hasta ${clock(routine.end)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Espacio libre: visible y tocable, pero sin el peso de una actividad.
class _FreeRow extends StatelessWidget {
  const _FreeRow({required this.start, required this.end, required this.onTap, this.creating = false});

  final DateTime start;
  final DateTime end;
  final VoidCallback onTap;
  final bool creating;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = creating ? AppColors.electricBlue : moody.textMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        key: ValueKey('free-${TaskLabels.time(start)}'),
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          height: 26,
          child: Row(
            children: [
              SizedBox(
                width: _timeColumn,
                child: Text(TaskLabels.time(start), style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 12)),
              ),
              Icon(Icons.add_rounded, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                creating ? 'Nueva actividad aquí' : 'Libre · ${formatDuration(end.difference(start).inMinutes)}',
                style: AppText.caption.copyWith(
                  color: color,
                  fontSize: 12,
                  fontWeight: creating ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: Container(height: 1, color: creating ? AppColors.electricBlue : moody.stroke)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rejilla de 24 horas del Calendario. Cada actividad ocupa su tamaño real y un
/// toque en un espacio vacío crea una actividad en esa media hora.
class DayGrid extends StatelessWidget {
  const DayGrid({
    super.key,
    required this.day,
    required this.tasks,
    required this.now,
    required this.onOpen,
    required this.onCreateAt,
    this.routines = const [],
    this.creatingAt,
    this.onOpenRoutine,
  });

  /// Hora en la que el usuario está creando una actividad.
  final DateTime? creatingAt;

  /// Abre una rutina para modificarla. Sin él, tocarla crea encima.
  final ValueChanged<RoutineBlock>? onOpenRoutine;

  static const hourHeight = 60.0;
  static double get _labelWidth => TimeFormat.use24Hours ? 44.0 : 50.0;
  static const _minimumBlock = 28.0;

  final DateTime day;
  final List<Task> tasks;
  final DateTime now;
  final ValueChanged<Task> onOpen;
  final ValueChanged<DateTime> onCreateAt;
  final List<RoutineBlock> routines;

  double _top(DateTime value, DateTime midnight) =>
      value.difference(midnight).inMinutes / 60 * hourHeight;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final midnight = DateTime(day.year, day.month, day.day);
    final timed = tasks.where((task) => task.scheduledStart != null).toList()
      ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    final sameDay = day.year == now.year && day.month == now.month && day.day == now.day;
    final columns = _assignColumns(timed);

    return SizedBox(
      key: const ValueKey('day-grid'),
      height: 24 * hourHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final area = constraints.maxWidth - _labelWidth;
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (details) {
              final minutes = (details.localPosition.dy / hourHeight * 60).floor();
              final snapped = (minutes ~/ 30 * 30).clamp(0, 23 * 60 + 30);
              onCreateAt(midnight.add(Duration(minutes: snapped)));
            },
            child: Stack(
              children: [
                for (var hour = 0; hour < 24; hour++) ...[
                  Positioned(
                    top: hour * hourHeight - 8,
                    left: 0,
                    width: _labelWidth - 6,
                    child: hour == 0
                        ? const SizedBox.shrink()
                        : Text(
                            TimeFormat.hour(hour),
                            textAlign: TextAlign.right,
                            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5),
                          ),
                  ),
                  Positioned(
                    top: hour * hourHeight,
                    left: _labelWidth,
                    right: 0,
                    child: Container(height: 1, color: moody.stroke),
                  ),
                ],
                for (final routine in routines)
                  Positioned(
                    top: routine.start / 60 * hourHeight + 1,
                    left: _labelWidth + 2,
                    right: 2,
                    height: (routine.end - routine.start) / 60 * hourHeight - 2,
                    child: IgnorePointer(
                      ignoring: onOpenRoutine == null,
                      child: GestureDetector(
                        key: ValueKey('routine-block-${routine.name}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onOpenRoutine?.call(routine),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: AppSurfaces.sunken(context, radius: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.repeat_rounded, size: 13, color: moody.textMuted),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Rutina · ${routine.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(color: moody.textMuted),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final task in timed)
                  () {
                    final slot = columns[task]!;
                    final width = area / slot.total;
                    final top = _top(task.scheduledStart!, midnight);
                    final minutes = task.hasKnownDuration ? task.durationMinutes! : 30;
                    final height = (minutes / 60 * hourHeight).clamp(_minimumBlock, double.infinity);
                    return Positioned(
                      top: top + 1,
                      left: _labelWidth + slot.index * width + 2,
                      width: width - 4,
                      height: height - 2,
                      child: _GridBlock(task: task, onTap: () => onOpen(task)),
                    );
                  }(),
                if (creatingAt != null &&
                    creatingAt!.year == day.year &&
                    creatingAt!.month == day.month &&
                    creatingAt!.day == day.day)
                  Positioned(
                    top: _top(creatingAt!, midnight) + 1,
                    left: _labelWidth + 2,
                    right: 2,
                    height: hourHeight / 2 - 2,
                    child: const IgnorePointer(child: _CreatingBlock()),
                  ),
                if (sameDay)
                  Positioned(
                    top: _top(now, midnight),
                    left: _labelWidth - 4,
                    right: 0,
                    child: IgnorePointer(
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(color: AppColors.red, shape: BoxShape.circle),
                          ),
                          Expanded(child: Container(height: 2, color: AppColors.red)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Reparte en columnas las actividades que se solapan para que todas se vean.
  static Map<Task, ({int index, int total})> _assignColumns(List<Task> timed) {
    final result = <Task, ({int index, int total})>{};
    var cluster = <Task>[];
    final ends = <DateTime>[];
    DateTime? clusterEnd;

    void flush() {
      for (final task in cluster) {
        result[task] = (index: result[task]!.index, total: ends.length);
      }
      cluster = [];
      ends.clear();
      clusterEnd = null;
    }

    for (final task in timed) {
      final start = task.scheduledStart!;
      final end = task.hasKnownDuration ? task.scheduledEnd! : start.add(const Duration(minutes: 30));
      if (clusterEnd != null && !start.isBefore(clusterEnd!)) flush();
      var column = ends.indexWhere((value) => !value.isAfter(start));
      if (column == -1) {
        column = ends.length;
        ends.add(end);
      } else {
        ends[column] = end;
      }
      result[task] = (index: column, total: 1);
      cluster.add(task);
      if (clusterEnd == null || end.isAfter(clusterEnd!)) clusterEnd = end;
    }
    flush();
    return result;
  }
}

/// Señala en la rejilla dónde se está creando la actividad.
class _CreatingBlock extends StatelessWidget {
  const _CreatingBlock();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: const ValueKey('creating-block'),
      tween: Tween(begin: 0.6, end: 1),
      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Transform.scale(scale: value.clamp(0.6, 1.05), child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: AppColors.electricBlue.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.electricBlue, width: 1.4),
        ),
        child: Text(
          'Nueva actividad',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.caption.copyWith(color: AppColors.electricBlue, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _GridBlock extends StatelessWidget {
  const _GridBlock({required this.task, required this.onTap});

  final Task task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = TaskLabels.categoryColor(task.category);
    final done = task.isCompleted;
    return Material(
      key: ValueKey('block-${task.id}'),
      color: color.withValues(alpha: done ? 0.07 : 0.15),
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 3))),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(
                    color: done ? moody.textMuted : moody.textPrimary,
                    fontWeight: FontWeight.w800,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              if (task.isFixed)
                Tooltip(
                  message: 'Fija',
                  child: Icon(Icons.lock_rounded, size: 12, color: moody.textMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
