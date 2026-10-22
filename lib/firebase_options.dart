// MARCADOR DE POSICIÓN.
//
// Este archivo lo reemplaza `flutterfire configure` con la configuración
// pública del proyecto de Firebase (ver README, "Configurar Firebase").
// Mientras no exista una configuración real, MoodyDo funciona solo con
// almacenamiento local: `DefaultFirebaseOptions.currentPlatform` lanza
// [UnsupportedError] y el arranque lo detecta.
//
// La configuración generada (apiKey, appId, projectId…) es pública y puede
// versionarse; las claves de cuentas de servicio NUNCA deben ir aquí.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase no está configurado. Ejecuta `flutterfire configure`.',
    );
  }
}
