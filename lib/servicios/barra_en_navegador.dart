// Qué hace: La barra de estado en el navegador: color, borde de arriba y cuánto
//   tapa.
// Usado por: servicios/barra_del_navegador.dart
// Depende de: paquete web
import 'dart:async';
import 'dart:ui';

import 'package:web/web.dart' as web;

String? _painted;

String hexOf(Color color) {
  String part(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${part(color.r)}${part(color.g)}${part(color.b)}';
}

/// Hay una barra del teléfono que toma el color de la página.
bool hasBrowserBar() => RegExp('iPhone|iPod|iPad').hasMatch(web.window.navigator.userAgent);

bool get _standalone => web.window.matchMedia('(display-mode: standalone)').matches;

/// Una línea fija en el borde: de ella lee el iPhone el color de su barra.
/// [renew] la pone de nuevo para que la vuelva a leer.
void _strip(String id, String edge, int height, String color, {required bool renew}) {
  var strip = web.document.getElementById(id) as web.HTMLElement?;
  if (strip == null) {
    strip = (web.document.createElement('div') as web.HTMLElement)..id = id;
    strip.style.cssText = 'position:fixed;left:0;right:0;$edge:0;height:${height}px;z-index:2147483646;pointer-events:none';
    web.document.body?.append(strip);
  } else if (renew) {
    strip.remove();
    web.document.body?.append(strip);
  }
  strip.style.backgroundColor = color;
}

Timer? _settle;

void _apply(String top, String bottom, {required bool renew}) {
  for (final target in [web.document.body, web.document.documentElement as web.HTMLElement?]) {
    target?.style.backgroundColor = top;
  }
  // Los navegadores que sí leen el color declarado: uno solo.
  web.document.querySelector('#flutterweb-theme')?.remove();
  var meta = web.document.querySelector('meta[name="theme-color"]');
  if (meta != null && renew) {
    meta.remove();
    meta = null;
  }
  if (meta == null) {
    meta = web.document.createElement('meta')..setAttribute('name', 'theme-color');
    web.document.head?.append(meta);
  }
  meta.setAttribute('content', top);
  if (!hasBrowserBar()) return;
  _strip('moody-top', 'top', 5, top, renew: renew);
  // Abajo solo hay barra dentro de Safari.
  if (!_standalone) _strip('moody-bottom', 'bottom', 4, bottom, renew: renew);
}

/// Las barras del teléfono toman el color de lo que hay en cada borde.
void paintBrowserBar(Color color, Color below) {
  final top = hexOf(color), bottom = hexOf(below);
  if (_painted == '$top$bottom') return;
  _painted = '$top$bottom';
  _apply(top, bottom, renew: false);
  // Al terminar el cambio, se pide que lo lean otra vez.
  _settle?.cancel();
  _settle = Timer(const Duration(milliseconds: 180), () => _apply(top, bottom, renew: true));
}

/// Desde la pantalla de inicio, el iPhone desenfoca los primeros puntos de la
/// página: el encabezado empieza debajo. No se toca el tamaño de la página,
/// porque entonces los toques caen en otro sitio.
double browserTopInset() {
  final phone = RegExp('iPhone|iPod').hasMatch(web.window.navigator.userAgent);
  return phone && _standalone ? 16 : 0;
}
