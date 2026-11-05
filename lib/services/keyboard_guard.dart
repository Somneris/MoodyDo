// Qué hace: Cierra el teclado y evita que el foco vuelva a un campo al cerrar
//   paneles o cambiar de pantalla.
// Usado por: main.dart, screens/calendar_screen.dart, screens/shell_screen.dart,
//   widgets/sheets.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: El teclado solo aparece con intención de escribir.
import 'package:flutter/widgets.dart';

/// Cierra el teclado y evita que vuelva solo: suelta el foco y borra el recuerdo
/// que tiene la pantalla del campo enfocado.
///
/// Flutter devuelve el foco al campo anterior al cerrar un panel. Si ese campo
/// era la barra de creación, el teclado se abría sin que el usuario lo pidiera.
void dismissKeyboard() {
  FocusManager.instance.primaryFocus?.unfocus(disposition: UnfocusDisposition.scope);
}

/// Cubre las rutas y diálogos que no pasan por `showMoodyDialog`: al cerrarse,
/// nada debe recuperar el foco por su cuenta.
class KeyboardGuardObserver extends NavigatorObserver {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    WidgetsBinding.instance.addPostFrameCallback((_) => dismissKeyboard());
  }
}
