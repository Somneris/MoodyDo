// Qué hace: En la web, las barras del teléfono van en negro.
// Usado por: main.dart
// Depende de: servicios/barra_en_navegador.dart
// Notas: Elige la versión del navegador o una vacía.
export 'barra_sin_navegador.dart' if (dart.library.js_interop) 'barra_en_navegador.dart';
