// Qué hace: 7 · Lo que comparten las páginas que se abren dentro de la Agenda: la
//   luz, el desplazamiento y el «+».
// Usado por: comun/componentes/pagina_de_lista.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: comun/diseno/tema.dart
import 'package:flutter/material.dart';

import '../diseno/tema.dart';

/// La luz que pide lo que está abierto en la Agenda: el color (el de una
/// categoría) y hasta dónde hay texto blanco, bajo el encabezado.
@immutable
class AgendaLight {
  const AgendaLight({this.color, this.cover, this.pinned = 0});

  final Color? color;
  final double? cover;
  final double pinned;

  @override
  bool operator ==(Object other) => other is AgendaLight && other.color == color && other.cover == cover && other.pinned == pinned;

  @override
  int get hashCode => Object.hash(color, cover, pinned);
}

/// Las listas viven dentro de la Agenda: si se cambia de sección y se vuelve,
/// siguen donde estaban.
class InsideAgenda extends InheritedWidget {
  const InsideAgenda({super.key, required this.light, required this.scroll, required this.onAdd, required super.child});

  final ValueNotifier<AgendaLight> light;
  final ValueNotifier<double> scroll;

  /// Abre la barra para crear; desde una categoría, ya viene elegida.
  final void Function({String? category, bool note, DateTime? day}) onAdd;

  static InsideAgenda? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<InsideAgenda>();

  @override
  bool updateShouldNotify(InsideAgenda old) => false;
}

/// Abre una página: dentro de la Agenda, con un paso corto y sin tapar el
/// encabezado; en lo demás, como una página normal.
Route<T> pageRoute<T>(BuildContext context, WidgetBuilder builder) {
  if (context.getInheritedWidgetOfExactType<InsideAgenda>() == null) return MaterialPageRoute<T>(builder: builder);
  return PageRouteBuilder<T>(
    opaque: false,
    transitionDuration: AppMotion.duration(context, const Duration(milliseconds: 260)),
    reverseTransitionDuration: AppMotion.duration(context, const Duration(milliseconds: 200)),
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (_, animation, secondary, child) => LeavesQuickly(
      animation: secondary,
      child: FadeTransition(
        opacity: animation.drive(CurveTween(curve: const Interval(.3, 1))),
        child: SlideTransition(position: animation.drive(Tween(begin: const Offset(.06, 0), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic))), child: child),
      ),
    ),
  );
}

/// Lo que queda debajo se apaga enseguida y vuelve enseguida.
class LeavesQuickly extends StatelessWidget {
  const LeavesQuickly({super.key, required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, child) => Offstage(
      offstage: animation.value > .98,
      child: IgnorePointer(
        ignoring: animation.value > .5,
        child: Opacity(opacity: (1 - animation.value * 2.6).clamp(0.0, 1.0), child: child),
      ),
    ),
    child: child,
  );
}
