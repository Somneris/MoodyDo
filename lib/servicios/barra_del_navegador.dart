// Qué hace: En la web, la barra de estado del teléfono toma el color de la luz de
//   arriba.
// Usado por: comun/diseno/luz_de_fondo.dart, main.dart
// Depende de: servicios/barra_en_navegador.dart
// Notas: Elige la versión del navegador o una vacía.
export 'barra_sin_navegador.dart' if (dart.library.js_interop) 'barra_en_navegador.dart';
