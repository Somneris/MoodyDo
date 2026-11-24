// Qué hace: La barra de estado en el navegador: color, borde de arriba y cuánto
//   tapa.
// Usado por: servicios/barra_del_navegador.dart
// Depende de: paquete web
import 'dart:ui';

import 'package:web/web.dart' as web;

String? _painted;

String hexOf(Color color) {
  String part(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${part(color.r)}${part(color.g)}${part(color.b)}';
}

/// La barra de estado toma el color de lo que hay arriba de la página.
void paintBrowserBar(Color color, Color below) {
  final value = hexOf(color);
  var meta = web.document.querySelector('meta[name="theme-color"]');
  if (_painted == '$value${hexOf(below)}' && meta?.getAttribute('content') == value) return;
  _painted = '$value${hexOf(below)}';
  if (meta == null) {
    meta = web.document.createElement('meta')..setAttribute('name', 'theme-color');
    web.document.head?.append(meta);
  }
  meta.setAttribute('content', value);
  // El color es lo que el iPhone usa arriba; la imagen, lo que se vería abajo.
  final style = web.document.body?.style;
  if (style == null) return;
  style.backgroundColor = value;
  style.backgroundImage = 'linear-gradient(to bottom, $value 50%, ${hexOf(below)} 50%)';
}

/// Desde la pantalla de inicio, el iPhone desenfoca los primeros puntos de la
/// página: el encabezado empieza debajo. No se toca el tamaño de la página,
/// porque entonces los toques caen en otro sitio.
double browserTopInset() {
  final phone = RegExp('iPhone|iPod').hasMatch(web.window.navigator.userAgent);
  return phone && web.window.matchMedia('(display-mode: standalone)').matches ? 16 : 0;
}
