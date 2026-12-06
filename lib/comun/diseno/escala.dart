// Qué hace: 0 · Las proporciones de la propuesta de diseño: cada medida en px del
//   teléfono de la propuesta de diseño (256 × 554) se multiplica por la escala de
//   la pantalla real.
// Usado por: comun/componentes/anillo_de_energia.dart,
//   comun/componentes/aviso_breve.dart, comun/componentes/boton_con_relieve.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/calendario.dart,
//   comun/componentes/encabezado.dart, comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/hojas_y_ventanas.dart, comun/componentes/menu_inferior.dart,
//   comun/componentes/pagina_de_lista.dart, comun/componentes/ruedas_de_hora.dart,
//   comun/componentes/sesion_con_moody.dart, comun/componentes/sin_conexion.dart,
//   comun/diseno/luz_de_fondo.dart, comun/navegacion/flujo_de_rutinas.dart,
//   comun/navegacion/flujos.dart,
//   pantallas/agenda/componentes/controles_de_agenda.dart,
//   pantallas/agenda/componentes/datos_de_actividad.dart,
//   pantallas/agenda/componentes/fila_de_actividad.dart,
//   pantallas/agenda/componentes/piezas_del_detalle.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/componentes/vista_mes.dart,
//   pantallas/agenda/componentes/vista_semana.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/como_funciona/componentes/dibujos_animados.dart,
//   pantallas/como_funciona/componentes/tabla_de_pilares.dart,
//   pantallas/como_funciona/pantallas/como_funciona_moody.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/burbuja_de_fecha_y_hora.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/opciones_y_circulos.dart,
//   pantallas/crear/componentes/selector_de_tipo.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/componentes/filas_de_ajustes.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/ajustes_de_notificaciones.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/confirmar_correo.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/listas/componentes/como_vas_en_categoria.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   pantallas/moody/componentes/avisos.dart,
//   pantallas/moody/componentes/caritas_como_dormiste.dart,
//   pantallas/moody/componentes/titular.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/aviso_de_logro.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/componentes/resumen_de_calidad.dart,
//   pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: Con context.px(n). En teléfonos bajos manda el alto, así nada se amontona.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Las proporciones de la propuesta de diseño.
///
/// En la propuesta de diseño, cada teléfono es una pantalla de 256 × 554 px y todas las
/// medidas (letras, márgenes, alturas) se escriben en esos px. Aquí se
/// multiplican por la escala de la pantalla real:
///
/// - en un teléfono de 390 × 844 la escala es 1,52: todo queda como en la
///   propuesta de diseño, solo que más grande;
/// - en un teléfono pequeño o bajo, manda el alto y todo se achica un poco,
///   para que no se amontone;
/// - en una tableta no pasa de 1,8, para que nada se vea gigante.
///
/// Uso: `context.px(19)` es el tamaño de letra de una pregunta (`.q h4`).
extension DesignScale on BuildContext {
  /// Ancho y alto de la pantalla de la propuesta de diseño.
  static const Size reference = Size(256, 554);

  double get designScale {
    final size = MediaQuery.sizeOf(this);
    if (size.isEmpty) return 1.5;
    final byWidth = math.min(size.width, 560) / reference.width;
    final byHeight = size.height / reference.height;
    return math.min(byWidth, byHeight).clamp(1.1, 1.8);
  }

  /// Una medida de la propuesta de diseño, en la pantalla real.
  double px(double designPx) => designPx * designScale;

  /// En pantallas anchas, lo que se lee va en una columna al centro.
  static const double columnWidth = 720;

  /// Lo que sobra a cada lado de la columna.
  double get columnSide => math.max(0, (MediaQuery.sizeOf(this).width - columnWidth) / 2);

  /// Márgenes de la propuesta de diseño, en la pantalla real.
  EdgeInsets pad(double left, double top, double right, double bottom) => EdgeInsets.fromLTRB(px(left), px(top), px(right), px(bottom));
}

/// DesignSizes que se repiten en la propuesta de diseño, en px de la propuesta de diseño.
abstract final class DesignSizes {
  /// La franja de color de cada pantalla, como fracción del alto (`--bh`).
  /// Alto de la luz de la Agenda en px de la propuesta de diseño: plena en el título y se
  /// desvanece poco a poco detrás de los controles.
  static const agendaLightHeight = 144.0;
  static const sessionBand = .46;
  static const moodyBand = .58;
  static const agendaBand = .30;
  static const listsBand = .30;
  static const progressBand = .52;
  static const accountBand = .22;

  /// Textos.
  static const question = 19.0; // .q h4
  static const questionEyebrow = 9.5; // .q small
  static const questionDetail = 11.0; // .q p
  static const headline = 21.0; // .headline
  static const option = 12.0; // .choices > div
  static const optionDetail = 10.5; // .choices span
  static const button = 11.5; // .primary
  static const body = 12.0;
  static const small = 10.0;

  /// Bordes y espacios.
  static const optionRadius = 14.0;
  static const cardRadius = 18.0;
  static const sideMargin = 13.0; // .body
  static const optionGap = 5.0;
}
