// Qué hace: La barra de estado en el navegador: negra, y cuánto tapa.
// Usado por: servicios/barra_del_navegador.dart
// Depende de: paquete web
import 'package:web/web.dart' as web;

/// Las barras del teléfono van en negro, en claro y en oscuro: el iPhone toma
/// el color del fondo de la página y no siempre lo actualiza.
void paintBrowserBar() {
  for (final target in [web.document.body, web.document.documentElement as web.HTMLElement?]) {
    target?.style.backgroundColor = '#000000';
  }
}

/// Desde la pantalla de inicio, el iPhone desenfoca los primeros puntos de la
/// página: el encabezado empieza debajo. No se toca el tamaño de la página,
/// porque entonces los toques caen en otro sitio.
double browserTopInset() {
  final phone = RegExp('iPhone|iPod').hasMatch(web.window.navigator.userAgent);
  return phone && web.window.matchMedia('(display-mode: standalone)').matches ? 16 : 0;
}
