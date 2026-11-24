// Qué hace: 0 · Los emojis de Windows (Fluent, licencia MIT) que reemplazan a los
//   iconos de caritas, racha, logros y semana.
// Usado por: comun/componentes/encabezado.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   pantallas/agenda/componentes/datos_de_actividad.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/crear/componentes/opciones_y_circulos.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/moody/componentes/caritas_como_dormiste.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/icono_brillante.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
import 'package:flutter/material.dart';

/// Los emojis de Windows (Fluent, de Microsoft; licencia MIT en
/// assets/emoji/LICENSE.txt). Van incluidos en la app: se ven igual en todos
/// los teléfonos.
final _emoji = <IconData, String>{
  Icons.mood_rounded: 'estrellas',
  Icons.sentiment_very_satisfied_rounded: 'feliz',
  Icons.sentiment_satisfied_rounded: 'sonrisa',
  Icons.sentiment_satisfied_alt_rounded: 'sonrisa',
  Icons.sentiment_neutral_rounded: 'neutral',
  Icons.sentiment_dissatisfied_rounded: 'confuso',
  Icons.sick_rounded: 'molesta',
  Icons.mood_bad_rounded: 'triste',
  Icons.sentiment_very_dissatisfied_rounded: 'agobio',
  Icons.local_fire_department_rounded: 'fuego',
  Icons.calendar_month_rounded: 'calendario',
  Icons.emoji_events_rounded: 'trofeo',
  Icons.workspace_premium_rounded: 'medalla',
  Icons.lock_outline_rounded: 'candado',
  Icons.bedtime_rounded: 'sueno',
  Icons.spa_rounded: 'brote',
};

/// Lee los emojis una vez, al abrir: después aparecen sin parpadear.
void warmUpEmojis(BuildContext context) {
  for (final name in _emoji.values.toSet()) {
    precacheImage(AssetImage('assets/emoji/$name.png'), context);
  }
}

/// El emoji de ese icono; si no tiene, el icono de siempre. Con [dim] se ve
/// gris (algo apagado o sin conseguir).
class MoodyEmoji extends StatelessWidget {
  const MoodyEmoji(this.icon, {super.key, required this.size, this.color, this.dim = false});

  final IconData icon;
  final double size;
  final Color? color;
  final bool dim;

  static const _gray = ColorFilter.matrix(<double>[
    .2126, .7152, .0722, 0, 0, //
    .2126, .7152, .0722, 0, 0, //
    .2126, .7152, .0722, 0, 0, //
    0, 0, 0, .75, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final name = _emoji[icon];
    if (name == null) return Icon(icon, size: size, color: color);
    final image = Image.asset('assets/emoji/$name.png', width: size, height: size, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
    return dim ? ColorFiltered(colorFilter: _gray, child: image) : image;
  }
}
