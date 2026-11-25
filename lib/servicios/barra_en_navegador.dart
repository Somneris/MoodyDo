// Qué hace: La barra de estado en el navegador: negra, y cuánto tapa.
// Usado por: servicios/barra_del_navegador.dart
// Depende de: paquete web
import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Las barras del teléfono van en negro, en claro y en oscuro: el iPhone toma
/// el color del fondo de la página y no siempre lo actualiza.
void paintBrowserBar() {
  for (final target in [web.document.body, web.document.documentElement as web.HTMLElement?]) {
    target?.style.backgroundColor = '#000000';
  }
}

/// El navegador no escribe el texto de ayuda encima del de la app, y la página
/// no se queda corrida al abrir el teclado.
void prepareBrowserPage() {
  final style = web.document.createElement('style')..textContent = '::placeholder{color:transparent!important;opacity:0!important}';
  web.document.head?.append(style);
  final view = web.window.visualViewport;
  if (view == null) return;
  void settle(web.Event _) {
    if (browserPan() > 0) web.window.scrollTo(0.toJS, 0);
    for (final listener in _panListeners) {
      listener();
    }
  }

  view.addEventListener('scroll', settle.toJS);
  view.addEventListener('resize', settle.toJS);
}

final _panListeners = <void Function()>[];

void addBrowserPanListener(void Function() listener) => _panListeners.add(listener);

void removeBrowserPanListener(void Function() listener) => _panListeners.remove(listener);

/// Cuánto subió el navegador la página para que se vea lo que se escribe: eso
/// ya no hay que volver a apartarlo del teclado.
double browserPan() => (web.window.visualViewport?.offsetTop ?? 0) + web.window.scrollY;

/// Desde la pantalla de inicio, el iPhone desenfoca los primeros puntos de la
/// página: el encabezado empieza debajo. No se toca el tamaño de la página,
/// porque entonces los toques caen en otro sitio.
double browserTopInset() {
  final phone = RegExp('iPhone|iPod').hasMatch(web.window.navigator.userAgent);
  return phone && web.window.matchMedia('(display-mode: standalone)').matches ? 16 : 0;
}
