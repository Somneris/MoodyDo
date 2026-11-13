// Qué hace: Anima una tarea recién guardada hacia su destino real: calendario, hoy
//   o pendientes.
// Usado por: screens/flows.dart, screens/shell_screen.dart
// Depende de: models/task.dart, theme/app_theme.dart
// Notas: Solo se lanza tras un guardado exitoso.
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

/// Destinos visuales a los que "vuela" una tarea recién guardada.
///
/// Se registran en el shell: el icono de Calendario de la navegación, la
/// sección "Tareas de hoy" y la sección de pendientes sin fecha del inicio.
class FlyTargets extends InheritedWidget {
  const FlyTargets({
    super.key,
    required super.child,
    required this.onNavigate,
    required this.calendarNav,
    required this.homeNav,
    required this.todayList,
    required this.pendingList,
    required this.inputBar,
    this.energyRing,
  });

  /// Anillo de energía del encabezado (destino del gasto al completar).
  final GlobalKey? energyRing;

  final GlobalKey calendarNav;
  final GlobalKey homeNav;
  final GlobalKey todayList;
  final GlobalKey pendingList;

  /// Origen de las tareas guardadas desde la barra de entrada.
  final GlobalKey inputBar;

  /// Muestra la sección que contiene el destino (p. ej. Inicio).
  final void Function(int index) onNavigate;

  static FlyTargets? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlyTargets>();

  @override
  bool updateShouldNotify(FlyTargets oldWidget) => false;

  /// Destino real de una tarea según su programación:
  /// - fecha futura → icono de Calendario;
  /// - hoy → lista de tareas de hoy;
  /// - sin fecha → pendientes sin fecha (nunca el calendario).
  GlobalKey targetFor(Task task, DateTime now) {
    final date = task.scheduledDate;
    if (date == null) return pendingList.currentContext != null ? pendingList : homeNav;
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return todayList.currentContext != null ? todayList : homeNav;
    return calendarNav;
  }
}

Rect? rectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Anima una ficha de la tarea desde [from] hasta [target] en la capa
/// superior. Termina (y se retira) aunque el destino haya desaparecido; con
/// "reducir movimiento" no anima.
Future<void> flyTaskTo(
  BuildContext context, {
  required Task task,
  required Rect from,
  required GlobalKey target,
}) async {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final to = rectOf(target);
  if (overlay == null || to == null) return;
  final done = Completer<void>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _FlyingChip(
      task: task,
      from: from,
      to: to,
      onDone: () {
        entry.remove();
        done.complete();
      },
    ),
  );
  overlay.insert(entry);
  await done.future;
}

class _FlyingChip extends StatefulWidget {
  const _FlyingChip({required this.task, required this.from, required this.to, required this.onDone});

  final Task task;
  final Rect from;
  final Rect to;
  final VoidCallback onDone;

  @override
  State<_FlyingChip> createState() => _FlyingChipState();
}

class _FlyingChipState extends State<_FlyingChip> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  )..forward().whenCompleteOrCancel(widget.onDone);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOutCubic.transform(_controller.value);
          final start = widget.from.center;
          final end = widget.to.center;
          // Trayectoria curva: un arco por encima de la línea recta.
          final control = Offset((start.dx + end.dx) / 2, start.dy - 120);
          final p = Offset(
            (1 - t) * (1 - t) * start.dx + 2 * (1 - t) * t * control.dx + t * t * end.dx,
            (1 - t) * (1 - t) * start.dy + 2 * (1 - t) * t * control.dy + t * t * end.dy,
          );
          final scale = 1 - 0.55 * t;
          final opacity = t < 0.85 ? 1.0 : (1 - (t - 0.85) / 0.15).clamp(0.0, 1.0);
          return Stack(
            children: [
              Positioned(
                left: p.dx - 110 * scale,
                top: p.dy - 22 * scale,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topLeft,
                    child: Material(
                      color: moody.surfaceRaised,
                      elevation: 0,
                      shape: StadiumBorder(side: BorderSide(color: AppColors.cyan.withValues(alpha: 0.6))),
                      child: SizedBox(
                        width: 220,
                        height: 44,
                        child: Row(
                          children: [
                            const SizedBox(width: 12),
                            const Icon(Icons.event_available_rounded, color: AppColors.leaf, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.task.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.pill.copyWith(color: moody.textPrimary),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Destello al llegar.
              if (t > 0.8)
                Positioned.fromRect(
                  rect: widget.to.inflate(6 + 10 * (t - 0.8) / 0.2),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.cyan.withValues(alpha: (1 - (t - 0.8) / 0.2) * 0.8),
                        width: 2,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
