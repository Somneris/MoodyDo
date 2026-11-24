// Qué hace: 0 · El cambio de texto que rueda hacia arriba (titulares, meses,
//   preguntas).
// Usado por: comun/componentes/sesion_con_moody.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/moody/componentes/titular.dart
// Depende de: comun/diseno/tema.dart
import 'package:flutter/material.dart';

import '../diseno/tema.dart';

/// Al cambiar, lo viejo sube y sale; lo nuevo entra desde abajo. El alto pasa
/// poco a poco de uno a otro, así lo que sigue no salta. El hijo lleva clave.
class RollingSwitcher extends StatelessWidget {
  const RollingSwitcher({super.key, required this.child, this.alignment = Alignment.topCenter});

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, const Duration(milliseconds: 420));
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: alignment,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: alignment,
          children: [
            // Lo que sale no ocupa lugar.
            for (final old in previous) Positioned(left: 0, right: 0, top: 0, child: old),
            ?current,
          ],
        ),
        transitionBuilder: (incoming, animation) {
          final entering = incoming.key == child.key;
          return ClipRect(
            child: SlideTransition(
              position: Tween<Offset>(begin: Offset(0, entering ? .6 : -.6), end: Offset.zero).animate(animation),
              child: FadeTransition(opacity: animation, child: incoming),
            ),
          );
        },
        child: child,
      ),
    );
  }
}

/// «Te sugiero las **14:00**»: lo que va entre ** se ve en negrita.
TextSpan boldSpan(String text, TextStyle style) {
  final parts = text.split('**');
  return TextSpan(
    style: style,
    children: [for (final (i, part) in parts.indexed) TextSpan(text: part, style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w900, color: Colors.white) : null)],
  );
}
