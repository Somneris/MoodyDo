// Qué hace: 0 · El cambio de texto que rueda hacia arriba (titulares, meses,
//   preguntas).
// Usado por: comun/componentes/sesion_con_moody.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/moody/componentes/titular.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart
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
TextSpan boldSpan(String text, TextStyle style, {Color color = Colors.white, bool underline = false}) {
  final parts = text.split('**');
  return TextSpan(
    style: style,
    children: [for (final (i, part) in parts.indexed) TextSpan(text: part, style: i.isOdd ? TextStyle(fontWeight: FontWeight.w900, color: color, decoration: underline ? TextDecoration.underline : null, decorationColor: color.withValues(alpha: .6), decorationThickness: 1.4) : null)],
  );
}
