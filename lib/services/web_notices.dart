// Qué hace: Los avisos de la versión web: su estado, activarlos y programarlos.
// Usado por: pantallas/s10_cuenta/notificaciones.dart,
//   services/notification_service.dart, services/web_notices_stub.dart,
//   services/web_notices_web.dart
// Depende de: services/notification_service.dart, services/web_notices_stub.dart,
//   services/web_notices_web.dart
// Notas: El servidor está en netlify/; se publica con tool/publicar_web.ps1.
import 'notification_service.dart';
import 'web_notices_stub.dart' if (dart.library.js_interop) 'web_notices_web.dart' as platform;

/// Cómo están los avisos en este navegador.
enum WebNoticeState {
  /// iPhone: primero hay que agregar la app a inicio.
  install,

  /// El navegador no tiene avisos.
  unavailable,

  /// La persona los bloqueó en el navegador.
  blocked,

  /// La web se publicó sin el servidor de avisos.
  noServer,
  off,
  on,
}

WebNoticeState webNoticeState(String? value) => switch (value) {
  'instalar' => WebNoticeState.install,
  'bloqueado' => WebNoticeState.blocked,
  'sin-servidor' => WebNoticeState.noServer,
  'apagado' => WebNoticeState.off,
  'activo' => WebNoticeState.on,
  _ => WebNoticeState.unavailable,
};

/// Los avisos de la versión web.
abstract final class WebNotices {
  static Future<NotificationScheduler?> scheduler() => platform.scheduler();
  static Future<WebNoticeState> state() => platform.state();

  /// Pide el permiso: se llama directo desde el toque del botón.
  static Future<WebNoticeState> activate() => platform.activate();
  static Future<WebNoticeState> deactivate() => platform.deactivate();
}
