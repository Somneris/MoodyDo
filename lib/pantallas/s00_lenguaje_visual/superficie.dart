// Qué hace: 0 · Las superficies: fondo, tarjetas y relleno marcado; en claro las
//   tarjetas son blancas y flotan.
// Usado por: pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/ruedas.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart, pantallas/s01_reposo/reposo.dart,
//   pantallas/s02_escribir/barra.dart, pantallas/s03_planificar/conversacion.dart,
//   pantallas/s03_planificar/por_que.dart, pantallas/s06_marcar/atrasadas.dart,
//   pantallas/s06_marcar/completar.dart, pantallas/s06_marcar/energia.dart,
//   pantallas/s06_marcar/pagina_energia.dart, pantallas/s07_agenda/agenda.dart,
//   pantallas/s08_listas/categoria_lista.dart, pantallas/s08_listas/notas.dart,
//   pantallas/s09_progreso/modulos.dart, pantallas/s09_progreso/progreso.dart,
//   pantallas/s09_progreso/racha.dart, pantallas/s09_progreso/racha_del_dia.dart,
//   pantallas/s10_cuenta/bienvenida.dart, pantallas/s10_cuenta/categorias.dart,
//   pantallas/s10_cuenta/como_funciona_moody.dart,
//   pantallas/s10_cuenta/cuenta.dart, pantallas/s10_cuenta/editores.dart,
//   pantallas/s10_cuenta/eliminar_cuenta.dart,
//   pantallas/s10_cuenta/notificaciones.dart, pantallas/s10_cuenta/rutinas.dart
// Depende de: pantallas/s00_lenguaje_visual/tema.dart
import 'package:flutter/material.dart';

import 'tema.dart';

/// Las superficies del artifact (`--p-s1`, `--p-s2`) en las dos versiones.
///
/// En oscuro son grises casi negros, como en el artifact. En claro, las
/// tarjetas son blancas y flotan con una sombra suave: el gris del artifact se
/// cambió por blanco para que todo se vea limpio.
abstract final class Superficie {
  /// El fondo de la pantalla (`--p-bg`).
  static Color fondo(BuildContext context) => context.moody.isDark ? const Color(0xFF030508) : const Color(0xFFF7F8FA);

  /// Tarjetas, opciones y grupos (`--p-s1`).
  static Color de(BuildContext context) => context.moody.isDark ? const Color(0xFF10141C) : Colors.white;

  /// Un relleno un poco más marcado dentro de una tarjeta (`--p-s2`).
  static Color marcada(BuildContext context) => context.moody.isDark ? const Color(0xFF1A1F2A) : const Color(0xFFEDF0F5);

  /// La sombra que hace flotar una tarjeta en claro; en oscuro no hace falta.
  static List<BoxShadow>? sombra(BuildContext context, {Color? color}) => context.moody.isDark
      ? null
      : [
          BoxShadow(color: (color ?? const Color(0xFF10141C)).withValues(alpha: color == null ? .10 : .28), blurRadius: 22, spreadRadius: -6, offset: const Offset(0, 8)),
          BoxShadow(color: const Color(0xFF10141C).withValues(alpha: .05), blurRadius: 4, offset: const Offset(0, 1)),
        ];
}
