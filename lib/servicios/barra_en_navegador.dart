// Qué hace: La barra de estado en el navegador: color, borde de arriba y cuánto
//   tapa.
// Usado por: servicios/barra_del_navegador.dart
// Depende de: paquete web
import 'dart:ui';

import 'package:web/web.dart' as web;

String? _painted;

/// La página llega hasta el borde de arriba (iPhone).
void prepareBrowserPage() {
  final head = web.document.head;
  if (head == null) return;
  var meta = web.document.querySelector('meta[name="viewport"]');
  if (meta == null) {
    meta = web.document.createElement('meta')..setAttribute('name', 'viewport');
    head.append(meta);
  }
  const content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover';
  if (meta.getAttribute('content') != content) meta.setAttribute('content', content);
}

/// La barra de estado toma el color de lo que hay arriba de la página.
void paintBrowserBar(Color color) {
  String hex(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  final value = '#${hex(color.r)}${hex(color.g)}${hex(color.b)}';
  var meta = web.document.querySelector('meta[name="theme-color"]');
  if (_painted == value && meta?.getAttribute('content') == value) return;
  _painted = value;
  if (meta == null) {
    meta = web.document.createElement('meta')..setAttribute('name', 'theme-color');
    web.document.head?.append(meta);
  }
  meta.setAttribute('content', value);
  (web.document.documentElement as web.HTMLElement?)?.style.backgroundColor = value;
  web.document.body?.style.backgroundColor = value;
}

/// Lo que tapa la barra de estado del teléfono.
double browserTopInset() {
  final body = web.document.body;
  if (body == null) return 0;
  final probe = web.document.createElement('div') as web.HTMLElement;
  probe.style.cssText = 'position:fixed;visibility:hidden;padding-top:env(safe-area-inset-top,0px)';
  body.append(probe);
  final top = double.tryParse(web.window.getComputedStyle(probe).paddingTop.replaceAll('px', '')) ?? 0;
  probe.remove();
  return top;
}
