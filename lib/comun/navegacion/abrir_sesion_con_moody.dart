// Qué hace: 0 · Abrir una sesión con Moody dentro de su pantalla: el menú pasa a
//   Moody, la esfera sube y lo demás se apaga.
// Usado por: comun/componentes/encabezado.dart,
//   comun/componentes/sesion_con_moody.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart
// Depende de: comun/diseno/tema.dart
// Notas: Al cerrar vuelve a la sección de donde salió.
import 'dart:async';

import 'package:flutter/material.dart';

import '../diseno/tema.dart';

/// Lo que el marco ofrece a las sesiones: en qué sección está y cómo moverse.
abstract interface class StageHost {
  int get section;

  /// Cuántas veces se ha tocado el menú (para no volver si la persona se fue).
  int get menuTaps;

  /// Solo están las secciones a la vista (no una lista o una página).
  bool get atSections;

  /// Donde se abren las páginas y las sesiones, con el menú encima.
  NavigatorState? get inner;

  Future<void> showSection(int index);
}

/// El marco actual; `null` si la pantalla se muestra suelta.
StageHost? stageHost;

/// Cuántas sesiones con Moody hay a la vista. El menú señala Moody si hay.
final openSessions = ValueNotifier<int>(0);

/// Lo que puede impedir salir con el menú (una sesión que pide confirmar).
final menuGuards = <bool Function()>[];

/// La etiqueta de la esfera: vuela del reposo a la sesión y vuelve.
const moodyOrbTag = 'moody-orb';

/// Mientras se completa algo: la racha y los logros esperan a que termine la
/// animación de la energía.
final holdCelebrations = ValueNotifier<bool>(false);

/// La racha del encabezado ya puede encenderse (los logros siguen esperando).
final streakReleased = ValueNotifier<bool>(false);

int _startedFrom = -1;
int _tapsAtStart = 0;

/// La sesión queda en Moody: no se vuelve a la sección de donde salió.
void stayInMoody() => _startedFrom = -1;

/// Abre una sesión con Moody **dentro** de su pantalla: primero el menú pasa a
/// Moody, la esfera sube, lo que había se apaga y la pregunta se enciende. Al
/// cerrar, vuelve a la sección de donde salió.
Future<T?> openMoodySession<T>(BuildContext context, WidgetBuilder builder) async {
  final host = stageHost;
  // Siempre dentro del marco, salvo que una página lo tape todo.
  final covered = Navigator.maybeOf(context, rootNavigator: true)?.canPop() ?? false;
  final navigator = (covered ? null : host?.inner) ?? Navigator.of(context);
  if (openSessions.value == 0 && host != null && host.atSections) {
    if (_startedFrom < 0 && host.section != 1) {
      _startedFrom = host.section;
      _tapsAtStart = host.menuTaps;
    }
    if (host.section != 1) await host.showSection(1);
    if (!navigator.mounted) return null;
  }
  openSessions.value++;
  try {
    return await navigator.push<T>(_MoodySessionRoute<T>(builder));
  } finally {
    openSessions.value--;
    if (openSessions.value == 0 && _startedFrom >= 0) {
      // Si el flujo abre otra sesión enseguida, todavía no se vuelve.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final from = _startedFrom;
        if (openSessions.value > 0 || from < 0) return;
        _startedFrom = -1;
        final host = stageHost;
        if (host != null && host.menuTaps == _tapsAtStart && host.section == 1) unawaited(host.showSection(from));
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
  }
}

class _MoodySessionRoute<T> extends PageRoute<T> {
  _MoodySessionRoute(this.builder);

  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => AppMotion.duration(navigator!.context, const Duration(milliseconds: 460));

  @override
  Duration get reverseTransitionDuration => AppMotion.duration(navigator!.context, const Duration(milliseconds: 340));

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => FadeTransition(
    opacity: animation.drive(CurveTween(curve: const Interval(.25, 1, curve: Curves.easeOut))),
    child: child,
  );
}

/// Lo de debajo se apaga en la primera mitad, antes de que se encienda la sesión.
class FadeUnderSession extends StatelessWidget {
  const FadeUnderSession({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final secondary = ModalRoute.of(context)?.secondaryAnimation;
    if (secondary == null) return child;
    // Solo con una sesión: al volver de una página normal, ya está a la vista.
    return AnimatedBuilder(
      animation: Listenable.merge([secondary, openSessions]),
      builder: (context, child) => Opacity(opacity: openSessions.value == 0 ? 1 : (1 - secondary.value * 2).clamp(0.0, 1.0), child: child),
      child: child,
    );
  }
}
