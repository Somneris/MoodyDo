// Qué hace: 0 · Las proporciones del artifact: cada medida en px del teléfono del
//   artifact (256 × 554) se multiplica por la escala de la pantalla real.
// Usado por: pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/anillo_energia.dart,
//   pantallas/s00_lenguaje_visual/aviso_breve.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/encabezado.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s00_lenguaje_visual/navegacion.dart,
//   pantallas/s00_lenguaje_visual/ruedas.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart, pantallas/s01_reposo/reposo.dart,
//   pantallas/s02_escribir/barra.dart, pantallas/s02_escribir/variables.dart,
//   pantallas/s03_planificar/conversacion.dart,
//   pantallas/s03_planificar/por_que.dart, pantallas/s06_marcar/atrasadas.dart,
//   pantallas/s06_marcar/completar.dart, pantallas/s06_marcar/energia.dart,
//   pantallas/s06_marcar/pagina_energia.dart, pantallas/s07_agenda/agenda.dart,
//   pantallas/s07_agenda/detalle.dart, pantallas/s07_agenda/dia.dart,
//   pantallas/s07_agenda/fila_actividad.dart, pantallas/s07_agenda/mes.dart,
//   pantallas/s07_agenda/tarjeta_detalle.dart, pantallas/s08_listas/categoria.dart,
//   pantallas/s08_listas/categoria_lista.dart,
//   pantallas/s08_listas/hoja_lista.dart, pantallas/s08_listas/lista_rapida.dart,
//   pantallas/s08_listas/listas.dart, pantallas/s08_listas/notas.dart,
//   pantallas/s08_listas/piezas.dart, pantallas/s09_progreso/indicadores.dart,
//   pantallas/s09_progreso/logro.dart, pantallas/s09_progreso/modulos.dart,
//   pantallas/s09_progreso/partes.dart, pantallas/s09_progreso/progreso.dart,
//   pantallas/s09_progreso/racha.dart, pantallas/s09_progreso/racha_del_dia.dart,
//   pantallas/s10_cuenta/bienvenida.dart, pantallas/s10_cuenta/categorias.dart,
//   pantallas/s10_cuenta/como_funciona_moody.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/cuenta.dart, pantallas/s10_cuenta/editores.dart,
//   pantallas/s10_cuenta/eliminar_cuenta.dart,
//   pantallas/s10_cuenta/notificaciones.dart,
//   pantallas/s10_cuenta/preferencias.dart, pantallas/s10_cuenta/rutinas.dart,
//   pantallas/s10_cuenta/tutorial.dart, pantallas/s11_notificaciones/panel.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: Con context.px(n). En teléfonos bajos manda el alto, así nada se amontona.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Las proporciones del artifact.
///
/// En el artifact, cada teléfono es una pantalla de 256 × 554 px y todas las
/// medidas (letras, márgenes, alturas) se escriben en esos px. Aquí se
/// multiplican por la escala de la pantalla real:
///
/// - en un teléfono de 390 × 844 la escala es 1,52: todo queda como en el
///   artifact, solo que más grande;
/// - en un teléfono pequeño o bajo, manda el alto y todo se achica un poco,
///   para que no se amontone;
/// - en una tableta no pasa de 1,8, para que nada se vea gigante.
///
/// Uso: `context.px(19)` es el tamaño de letra de una pregunta (`.q h4`).
extension Escala on BuildContext {
  /// Ancho y alto de la pantalla del artifact.
  static const Size artifact = Size(256, 554);

  double get escala {
    final size = MediaQuery.sizeOf(this);
    if (size.isEmpty) return 1.5;
    final byWidth = math.min(size.width, 560) / artifact.width;
    final byHeight = size.height / artifact.height;
    return math.min(byWidth, byHeight).clamp(1.1, 1.8);
  }

  /// Una medida del artifact, en la pantalla real.
  double px(double artifactPx) => artifactPx * escala;

  /// Márgenes del artifact, en la pantalla real.
  EdgeInsets pad(double left, double top, double right, double bottom) => EdgeInsets.fromLTRB(px(left), px(top), px(right), px(bottom));
}

/// Medidas que se repiten en el artifact, en px del artifact.
abstract final class Medidas {
  /// La franja de color de cada pantalla, como fracción del alto (`--bh`).
  /// Alto de la luz de la Agenda en px del artifact: plena en el título y se
  /// desvanece poco a poco detrás de los controles.
  static const altoLuzAgenda = 144.0;
  static const franjaSesion = .46;
  static const franjaReposo = .58;
  static const franjaAgenda = .30;
  static const franjaListas = .30;
  static const franjaProgreso = .52;
  static const franjaCuenta = .22;

  /// Textos.
  static const pregunta = 19.0; // .q h4
  static const preguntaContexto = 9.5; // .q small
  static const preguntaDetalle = 11.0; // .q p
  static const titularReposo = 21.0; // .headline
  static const opcion = 12.0; // .choices > div
  static const opcionDetalle = 10.5; // .choices span
  static const boton = 11.5; // .primary
  static const cuerpo = 12.0;
  static const pequeno = 10.0;

  /// Bordes y espacios.
  static const radioOpcion = 14.0;
  static const radioTarjeta = 18.0;
  static const margenLateral = 13.0; // .body
  static const separacionOpciones = 6.0;
}
