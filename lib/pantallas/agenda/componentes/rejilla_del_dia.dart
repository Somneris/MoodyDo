// Qué hace: 7 · El día en una rejilla de 24 horas (AG3–AG5), con la actividad
//   resaltada o lo sin marcar.
// Usado por: estado/controlador_de_la_app.dart,
//   pantallas/agenda/componentes/tarjeta_de_agenda.dart,
//   pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, modelos/actividad.dart,
//   pantallas/agenda/componentes/tarjeta_de_agenda.dart,
//   servicios/formato_de_hora.dart, servicios/vibracion.dart
import 'tarjeta_de_agenda.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';

import '../../../modelos/actividad.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';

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
                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: routine.end - routine.start < 45 ? 0 : 3),
                          decoration: BoxDecoration(color: routineColors(context).$1, borderRadius: BorderRadius.circular(10)),
                          child: _BlockRow(
                            start: TimeFormat.clockMinutes(routine.start),
                            end: TimeFormat.clockMinutes(routine.end),
                            timeColor: routineColors(context).$2,
                            title: routine.name,
                            style: AppText.caption.copyWith(color: routineColors(context).$2, fontWeight: FontWeight.w800, fontSize: context.px(8.2)),
                            trailing: Icon(Icons.repeat_rounded, size: 12, color: routineColors(context).$2),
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
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 3))),
          padding: EdgeInsets.symmetric(horizontal: 7, vertical: (task.hasKnownDuration ? task.durationMinutes! : 30) < 45 ? 0 : 3),
          child: _BlockRow(
            start: task.scheduledStart == null ? null : TimeFormat.clock(task.scheduledStart!),
            end: task.hasKnownDuration && task.scheduledEnd != null ? TimeFormat.clock(task.scheduledEnd!) : null,
            timeColor: moody.textSecondary,
            title: task.title,
            style: AppText.caption.copyWith(
              color: done ? moody.textMuted : moody.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: context.px(8.8),
              decoration: done ? TextDecoration.lineThrough : null,
            ),
            trailing: task.isFixed
                ? Tooltip(
                    message: 'Fija',
                    child: Icon(Icons.lock_rounded, size: 12, color: moody.textMuted),
                  )
                : null,
          ),
        ),
      ),
    );
    if (emphasis == null) return block;
    // El brillo dice «es esta» y se apaga solo.
    return TweenAnimationBuilder<double>(
      key: ValueKey('emphasis-${task.id}'),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 2800),
      curve: const Interval(.55, 1, curve: Curves.easeOut),
      builder: (context, t, child) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), boxShadow: [BoxShadow(color: emphasis!.withValues(alpha: .55 * t), blurRadius: 16, spreadRadius: -2)]),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: emphasis!.withValues(alpha: t), width: 2)),
          child: child,
        ),
      ),
      child: block,
    );
  }
}

/// Una fila de la rejilla: la hora a la izquierda (inicio y, debajo, fin) y el
/// título, que es lo que manda. Si el bloque es bajo o angosto, la hora se
/// reduce antes de quitarle sitio al título.
class _BlockRow extends StatelessWidget {
  const _BlockRow({required this.title, required this.style, required this.timeColor, this.start, this.end, this.trailing});

  final String? start;
  final String? end;
  final String title;
  final TextStyle style;
  final Color timeColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final time = AppText.caption.copyWith(color: timeColor, fontWeight: FontWeight.w700, fontSize: context.px(7), height: 1.15);
      final tall = box.maxHeight >= context.px(7) * 1.15 * 2 + 2;
      final narrow = box.maxWidth < context.px(84);
      // Si el bloque es bajo, la letra se ajusta y va centrada: nunca se corta.
      final size = math.min(style.fontSize!, box.maxHeight / 1.25);
      final lines = math.max(1, (box.maxHeight / (size * 1.35)).floor());
      return Row(
        crossAxisAlignment: lines == 1 ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          if (start != null && !narrow) ...[
            SizedBox(
              width: context.px(TimeFormat.use24Hours ? 23 : 34),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: lines == 1 ? Alignment.centerLeft : Alignment.topLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(start!, maxLines: 1, style: time),
                    if (end != null && tall) Text(end!, maxLines: 1, style: time.copyWith(color: timeColor.withValues(alpha: .7))),
                  ],
                ),
              ),
            ),
            SizedBox(width: context.px(4)),
          ],
          Expanded(
            child: Text(title, maxLines: math.min(lines, 3), overflow: TextOverflow.ellipsis, style: style.copyWith(fontSize: size, height: 1.2)),
          ),
          ?trailing,
        ],
      );
    },
  );
}
