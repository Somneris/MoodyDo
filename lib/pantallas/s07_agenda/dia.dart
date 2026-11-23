// Qué hace: 7 · El día en una rejilla de 24 horas (AG3–AG5), con la actividad
//   resaltada o lo sin marcar.
// Usado por: pantallas/s07_agenda/agenda.dart, state/app_controller.dart
// Depende de: models/task.dart, pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s07_agenda/mes.dart,
//   services/haptics.dart, services/time_format.dart
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../models/task.dart';
import '../../services/haptics.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';
import 'mes.dart' show routineColors;
import '../s00_lenguaje_visual/componentes.dart';

/// Bloque de una rutina fija de ese día, en minutos desde medianoche.
class RoutineBlock {
  const RoutineBlock(this.name, this.start, this.end, {this.index});

  final String name;
  final int start;
  final int end;

  /// Posición en las rutinas del perfil, para poder editarla.
  final int? index;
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
                            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(7.6)),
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
                          decoration: BoxDecoration(color: routineColors(context).$1, borderRadius: BorderRadius.circular(10)),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.repeat_rounded, size: 13, color: routineColors(context).$2),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${TimeFormat.clockMinutes(routine.start)}–${TimeFormat.clockMinutes(routine.end)}  Rutina · ${routine.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(color: routineColors(context).$2, fontWeight: FontWeight.w700),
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
                          text: '${TimeFormat.clock(task.scheduledStart!)}${task.hasKnownDuration && task.scheduledEnd != null ? '–${TimeFormat.clock(task.scheduledEnd!)}' : ''}  ',
                          style: TextStyle(color: moody.textSecondary, fontWeight: FontWeight.w700, fontSize: context.px(7.2)),
                        ),
                      TextSpan(text: task.title),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(
                    color: done ? moody.textMuted : moody.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: context.px(8.2),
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
