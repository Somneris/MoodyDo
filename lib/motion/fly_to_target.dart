// Qué hace: Anima una tarea recién guardada hacia su destino real: calendario, hoy
//   o pendientes.
// Usado por: screens/flows.dart, screens/shell_screen.dart
// Depende de: models/task.dart, theme/app_theme.dart
// Notas: Solo se lanza tras un guardado exitoso.

import 'package:flutter/material.dart';

import '../models/task.dart';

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
