// Qué hace: Avisos web fuera de la web: no hace nada.
// Usado por: services/web_notices.dart
// Depende de: services/notification_service.dart, services/web_notices.dart
import 'notification_service.dart';
import 'web_notices.dart';

Future<NotificationScheduler?> scheduler() async => null;
Future<WebNoticeState> state() async => WebNoticeState.unavailable;
Future<WebNoticeState> activate() async => WebNoticeState.unavailable;
Future<WebNoticeState> deactivate() async => WebNoticeState.unavailable;
