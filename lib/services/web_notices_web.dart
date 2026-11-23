// Qué hace: Avisos web en el navegador: conecta con netlify/web/moody_avisos.js.
// Usado por: services/web_notices.dart
// Depende de: services/notification_service.dart, services/web_notices.dart
import 'dart:js_interop';

import 'package:flutter/foundation.dart';

import 'notification_service.dart';
import 'web_notices.dart';

@JS('moodyAvisos')
external _Avisos? get _avisos;

extension type _Avisos(JSObject _) implements JSObject {
  external JSPromise<JSString> state();
  external JSPromise<JSString> activate();
  external JSPromise<JSString> deactivate();
  external void schedule(int id, String title, String body, double at, String? payload);
  external void cancel(int id);
  external JSPromise<JSAny?> cancelAll();
  external JSPromise<JSAny?> show(int id, String title, String body, String? payload);
  external void listen(JSFunction callback);
  external String? launch();
}

Future<NotificationScheduler?> scheduler() async {
  try {
    await importModule(Uri.base.resolve('moody_avisos.js').toString().toJS).toDart;
    final avisos = _avisos;
    if (avisos == null) return null;
    avisos.listen(((JSString? payload) => NotificationTaps.add(payload?.toDart)).toJS);
    final launch = avisos.launch();
    if (launch != null && launch.isNotEmpty) NotificationTaps.pendingLaunch = launch;
    return _WebScheduler(avisos);
  } catch (error) {
    // Publicada sin el archivo de avisos: la app sigue igual.
    debugPrint('Avisos web no disponibles: $error');
    return null;
  }
}

Future<WebNoticeState> _run(JSPromise<JSString> Function(_Avisos avisos) call) async {
  final avisos = _avisos;
  if (avisos == null) return WebNoticeState.noServer;
  try {
    return webNoticeState((await call(avisos).toDart).toDart);
  } catch (error) {
    debugPrint('Avisos web: $error');
    return WebNoticeState.unavailable;
  }
}

Future<WebNoticeState> state() => _run((a) => a.state());
Future<WebNoticeState> activate() => _run((a) => a.activate());
Future<WebNoticeState> deactivate() => _run((a) => a.deactivate());

class _WebScheduler implements NotificationScheduler {
  _WebScheduler(this._api);

  final _Avisos _api;

  /// Se guardan siempre; se entregan desde que la persona los activa.
  @override
  bool get supportsScheduling => true;

  @override
  Future<void> schedule({required int id, required String title, required String body, required DateTime at, String? payload}) async =>
      _api.schedule(id, title, body, at.millisecondsSinceEpoch.toDouble(), payload);

  @override
  Future<void> showNow({required int id, required String title, required String body, String? payload}) async {
    await _api.show(id, title, body, payload).toDart;
  }

  @override
  Future<void> cancel(int id) async => _api.cancel(id);

  @override
  Future<void> cancelAll() async {
    await _api.cancelAll().toDart;
  }
}
