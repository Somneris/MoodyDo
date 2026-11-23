// Qué hace: 0 · Duraciones y curvas de las animaciones; respeta «reducir
//   movimiento».
// Usado por: comun/componentes/encabezado.dart,
//   comun/componentes/esfera_moody.dart, comun/componentes/hoja_moody.dart,
//   comun/diseno/fondo_animado.dart, comun/navegacion/flujos.dart, main.dart,
//   pantallas/como_funciona/componentes/demostraciones_del_recorrido.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/moody/componentes/avisos.dart,
//   pantallas/progreso/componentes/icono_brillante.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Configuración global de la animación ambiental.
///
/// [ambient] desactiva la hoja y el fondo animados (por ejemplo, en
/// pruebas automatizadas). Además se respeta "reducir movimiento" del
/// sistema mediante [MediaQuery.disableAnimationsOf].
class MotionScope extends InheritedWidget {
  const MotionScope({super.key, required this.ambient, required super.child});

  final bool ambient;

  static bool ambientOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MotionScope>();
    return (scope?.ambient ?? true) && !MediaQuery.disableAnimationsOf(context);
  }

  @override
  bool updateShouldNotify(MotionScope oldWidget) => ambient != oldWidget.ambient;
}

/// Espera a que pase [duration] contando cuadros (así se detiene con la app).
Future<void> waitFrames(BuildContext context, Duration duration) {
  if (MediaQuery.disableAnimationsOf(context)) return Future.value();
  final done = Completer<void>();
  Duration? start;
  void tick(Duration now) {
    start ??= now;
    if (now - start! >= duration) {
      done.complete();
    } else {
      SchedulerBinding.instance.scheduleFrameCallback(tick);
    }
  }

  SchedulerBinding.instance.scheduleFrameCallback(tick);
  return done.future;
}

/// Reloj continuo para animaciones ambientales.
///
/// Avanza con un [Ticker] (que Flutter pausa automáticamente con
/// [TickerMode] cuando el widget no es visible) y se detiene cuando la app
/// pasa a segundo plano. [frameInterval] permite repintar a menos de 60 fps
/// efectos lentos como el fondo. El tiempo nunca se reinicia: al reanudar
/// continúa desde donde quedó.
class AmbientClock extends ChangeNotifier with WidgetsBindingObserver {
  AmbientClock(TickerProvider vsync, {this.frameInterval = Duration.zero}) {
    _ticker = vsync.createTicker(_onTick);
    WidgetsBinding.instance.addObserver(this);
  }

  final Duration frameInterval;
  late final Ticker _ticker;
  Duration _offset = Duration.zero;
  Duration _lastElapsed = Duration.zero;
  Duration _lastNotified = Duration.zero;
  bool _wanted = false;
  bool _foreground = true;

  /// Segundos transcurridos de animación.
  double get seconds =>
      (_offset + _lastElapsed).inMicroseconds / Duration.microsecondsPerSecond;

  void setRunning(bool running) {
    _wanted = running;
    _sync();
  }

  void _sync() {
    final shouldRun = _wanted && _foreground;
    if (shouldRun && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _offset += _lastElapsed;
      _lastElapsed = Duration.zero;
      _lastNotified = Duration.zero;
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    _lastElapsed = elapsed;
    if (elapsed - _lastNotified >= frameInterval) {
      _lastNotified = elapsed;
      notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }
}
