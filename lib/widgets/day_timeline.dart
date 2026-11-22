// Qué hace: Dibuja un día de dos formas: la línea del Home (una línea con un punto
//   por actividad, la hora dentro de la tarjeta y huecos mínimos) y la rejilla
//   compacta del Calendario.
// Usado por: screens/calendar_screen.dart, state/app_controller.dart
// Depende de: models/task.dart, services/haptics.dart, services/time_format.dart,
//   theme/app_theme.dart, widgets/home_components.dart, widgets/task_fields.dart,
//   widgets/ui_kit.dart
// Notas: Crear pide mantener presionado un espacio libre; un toque simple solo
//   abre.
import 'package:flutter/material.dart';

import '../models/task.dart';
import '../services/haptics.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'home_components.dart';
import 'task_fields.dart' show formatDuration;
import 'ui_kit.dart';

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
        onCreate: () => onCreateAt(start),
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

/// Línea vertical fina con un punto: une las filas de la línea del día.
class _Rail extends StatelessWidget {
  const _Rail({required this.child, this.dot, this.filled = false});

  final Widget child;
  final Color? dot;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(width: 1.5, color: moody.stroke),
                if (dot != null)
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled ? dot : moody.background,
                      border: Border.all(color: dot!, width: 2),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: child),
        ],
      ),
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
    return _Rail(
      dot: task.isEvent ? AppColors.electricBlue : AppColors.leafDeep,
      filled: task.isCompleted,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: TaskTile(task: task, onOpen: onOpen, onToggleComplete: onToggle),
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
    return _Rail(
      dot: moody.textMuted,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: AppSurfaces.sunken(context, radius: 10),
          child: Text(
            '${routine.name} · ${clock(routine.start)}–${clock(routine.end)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
          ),
        ),
      ),
    );
  }
}

/// Espacio libre: una línea mínima («42 min libres»). Mantener presionado crea
/// una actividad ahí.
class _FreeRow extends StatelessWidget {
  const _FreeRow({required this.start, required this.end, required this.onCreate, this.creating = false});

  final DateTime start;
  final DateTime end;
  final VoidCallback onCreate;
  final bool creating;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = creating ? AppColors.electricBlue : moody.textMuted;
    return _Rail(
      child: Tooltip(
        message: 'Mantén presionado para crear aquí',
        child: InkWell(
          key: ValueKey('free-${TaskLabels.time(start)}'),
          borderRadius: BorderRadius.circular(8),
          onLongPress: () {
            Haptics.selection();
            onCreate();
          },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 4),
            child: Text(
              creating ? 'Nueva actividad aquí' : '${formatDuration(end.difference(start).inMinutes)} libres',
              style: AppText.caption.copyWith(color: color, fontSize: 11.5, fontWeight: creating ? FontWeight.w800 : FontWeight.w600),
            ),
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
    this.focusId,
    this.showUnmarked = false,
  });

  /// Actividad resaltada en azul (llegó desde «Ver»).
  final String? focusId;

  /// Resalta en ámbar lo que ya pasó sin marcar.
  final bool showUnmarked;

  /// Hora en la que el usuario está creando una actividad.
  final DateTime? creatingAt;

  /// Abre una rutina para modificarla. Sin él, tocarla crea encima.
  final ValueChanged<RoutineBlock>? onOpenRoutine;

  /// Alto de una hora: compacto, para recorrer el día con poco desplazamiento.
  static const hourHeight = 42.0;
  static double get _labelWidth => TimeFormat.use24Hours ? 44.0 : 50.0;
  static const _minimumBlock = 22.0;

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
            // Crear pide mantener presionado: un toque simple no crea nada.
            onLongPressStart: (details) {
              Haptics.selection();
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
                      child: _GridBlock(
                        task: task,
                        onTap: () => onOpen(task),
                        emphasis: task.id != null && task.id == focusId
                            ? AppColors.electricBlue
                            : showUnmarked && task.isActive && !task.scheduledStart!.add(Duration(minutes: minutes)).isAfter(now)
                            ? AppColors.amber
                            : null,
                      ),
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
  const _GridBlock({required this.task, required this.onTap, this.emphasis});

  final Task task;
  final VoidCallback onTap;

  /// Borde y brillo para lo que se señala.
  final Color? emphasis;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = TaskLabels.categoryColor(task.category);
    final done = task.isCompleted;
    final block = Material(
      key: ValueKey('block-${task.id}'),
      color: color.withValues(alpha: done ? 0.07 : 0.15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: emphasis == null ? BorderSide.none : BorderSide(color: emphasis!, width: 2),
      ),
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
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (task.scheduledStart != null)
                        TextSpan(
                          text: '${TimeFormat.clock(task.scheduledStart!)}  ',
                          style: TextStyle(color: moody.textSecondary, fontWeight: FontWeight.w700, fontSize: 11),
                        ),
                      TextSpan(text: task.title),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(
                    color: done ? moody.textMuted : moody.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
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
    if (emphasis == null) return block;
    return DecoratedBox(
      key: ValueKey('emphasis-${task.id}'),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), boxShadow: [BoxShadow(color: emphasis!.withValues(alpha: .55), blurRadius: 16, spreadRadius: -2)]),
      child: block,
    );
  }
}
