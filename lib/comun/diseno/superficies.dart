// Qué hace: 0 · Las superficies: fondo, tarjetas y relleno marcado; en claro las
//   tarjetas son blancas y flotan.
// Usado por: comun/componentes/pagina_de_lista.dart,
//   comun/componentes/ruedas_de_hora.dart, comun/componentes/sesion_con_moody.dart,
//   comun/componentes/sin_conexion.dart,
//   pantallas/agenda/componentes/controles_de_agenda.dart,
//   pantallas/agenda/componentes/fila_de_actividad.dart,
//   pantallas/agenda/componentes/vista_semana.dart,
//   pantallas/como_funciona/componentes/dibujos_animados.dart,
//   pantallas/como_funciona/componentes/tabla_de_pilares.dart,
//   pantallas/como_funciona/pantallas/como_funciona_moody.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/burbuja_de_fecha_y_hora.dart,
//   pantallas/crear/componentes/selector_de_tipo.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/componentes/filas_de_ajustes.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/ajustes_de_notificaciones.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/listas/componentes/como_vas_en_categoria.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/moody/componentes/avisos.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart,
//   pantallas/progreso/componentes/resumen_de_calidad.dart,
//   pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: comun/diseno/tema.dart
import 'package:flutter/material.dart';

import 'tema.dart';

/// Las superficies de la propuesta de diseño (`--p-s1`, `--p-s2`) en las dos versiones.
///
/// En oscuro son grises casi negros, como en la propuesta de diseño. En claro, las
/// tarjetas son blancas y flotan con una sombra suave: el gris de la propuesta de diseño se
/// cambió por blanco para que todo se vea limpio.
abstract final class MoodySurface {
  /// El fondo de la pantalla (`--p-bg`).
  static Color background(BuildContext context) => context.moody.isDark ? const Color(0xFF030508) : const Color(0xFFF7F8FA);

  /// Tarjetas, opciones y grupos (`--p-s1`).
  static Color card(BuildContext context) => context.moody.isDark ? const Color(0xFF10141C) : Colors.white;

  /// Un relleno un poco más marcado dentro de una tarjeta (`--p-s2`).
  static Color raised(BuildContext context) => context.moody.isDark ? const Color(0xFF1A1F2A) : const Color(0xFFEDF0F5);

  /// La sombra que hace flotar una tarjeta en claro; en oscuro no hace falta.
  static List<BoxShadow>? shadow(BuildContext context, {Color? color}) => context.moody.isDark
      ? null
      : [
          BoxShadow(color: (color ?? const Color(0xFF10141C)).withValues(alpha: color == null ? .10 : .28), blurRadius: 22, spreadRadius: -6, offset: const Offset(0, 8)),
          BoxShadow(color: const Color(0xFF10141C).withValues(alpha: .05), blurRadius: 4, offset: const Offset(0, 1)),
        ];
}
