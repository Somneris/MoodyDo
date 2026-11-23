// Qué hace: Punto de entrada: inicia Firebase y las notificaciones, y arma la app
//   con su tema y sus preferencias.
// Usado por: punto de entrada
// Depende de: demo/demo_mode.dart, pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/movimiento.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s10_cuenta/entrada.dart,
//   pantallas/s12_identidad/sonidos.dart, services/haptics.dart,
//   services/keyboard_guard.dart, services/memory_storage.dart,
//   services/notification_service.dart, services/task_repository.dart,
//   services/time_format.dart, state/app_controller.dart,
//   state/device_preferences.dart, state/session_controller.dart,
//   sync/firebase_bootstrap.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'demo/demo_mode.dart';
import 'pantallas/s00_lenguaje_visual/movimiento.dart';
import 'pantallas/s10_cuenta/entrada.dart';
import 'services/haptics.dart';
import 'services/keyboard_guard.dart';
import 'services/memory_storage.dart';
import 'services/notification_service.dart';
import 'pantallas/s12_identidad/sonidos.dart';
import 'services/task_repository.dart';
import 'services/time_format.dart';
import 'state/app_controller.dart';
import 'state/device_preferences.dart';
import 'state/session_controller.dart';
import 'sync/firebase_bootstrap.dart';
import 'pantallas/s00_lenguaje_visual/tema.dart';
import 'pantallas/s00_lenguaje_visual/componentes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // De borde a borde: la app pinta también detrás de la barra del sistema, así
  // no queda una franja negra abajo.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  if (kWeekDemo) {
    final clock = testClock()!;
    runApp(MoodyDo(
      deviceStorage: MemoryKeyValueStorage(),
      clock: clock,
      controller: createWeekDemoController(clock),
    ));
    return;
  }
  if (kDemoMode) {
    // El modo demo nunca toca Firebase ni el almacenamiento real.
    runApp(MoodyDo(
      deviceStorage: MemoryKeyValueStorage(),
      controller: createDemoController(),
    ));
    return;
  }
  final backend = await initFirebase();
  final notifications = await LocalNotificationScheduler.create();
  runApp(MoodyDo(
    deviceStorage: SharedPreferencesTaskStorage(),
    backend: backend,
    notificationScheduler: notifications,
    clock: testClock(),
  ));
}

final _navigatorKey = GlobalKey<NavigatorState>();
final _keyboardGuard = KeyboardGuardObserver();

class MoodyDo extends StatelessWidget {
  const MoodyDo({
    super.key,
    required this.deviceStorage,
    this.backend,
    this.clock,
    this.controller,
    this.notificationScheduler,
    this.ambientMotion = true,
  });

  /// Almacenamiento del dispositivo; cada sesión usa un prefijo propio.
  final TaskStorage deviceStorage;

  /// Firebase (null si no está configurado: solo modo invitado/local).
  final FirebaseBackend? backend;
  final DateTime Function()? clock;

  /// Controlador ya construido: omite la sesión (modo demostración).
  final AppController? controller;

  /// Notificaciones locales (null: desactivadas, p. ej. en pruebas).
  final NotificationScheduler? notificationScheduler;

  /// Desactiva la esfera y el fondo animados (pruebas automatizadas).
  final bool ambientMotion;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DevicePreferences(deviceStorage)..load()),
        ChangeNotifierProvider(
          create: (_) => SessionController(
            device: deviceStorage,
            backend: backend,
            notificationScheduler: notificationScheduler,
            clock: clock,
          )
            ..init(),
        ),
      ],
      child: MotionScope(
        ambient: ambientMotion,
        child: Consumer2<DevicePreferences, SessionController>(
          builder: (context, prefs, session, _) {
            Haptics.enabled = prefs.hapticsEnabled;
            Sounds.enabled = prefs.soundsEnabled;
            TimeFormat.use24Hours = prefs.use24Hours;
            TaskLabels.clock = clock ?? DateTime.now;
            // El controlador se inserta sobre el Navigator (por encima de las
            // rutas y diálogos) y se recrea al cambiar de ámbito, así los
            // datos nunca se mezclan. La GlobalKey conserva el Navigator.
            return MaterialApp(
              title: 'MoodyDo',
              debugShowCheckedModeBanner: false,
              navigatorKey: _navigatorKey,
              navigatorObservers: [_keyboardGuard],
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: prefs.themeMode,
              home: SessionGate(demo: controller != null),
              builder: (context, child) {
                // Los selectores de hora del sistema siguen la misma preferencia.
                final dark = Theme.of(context).brightness == Brightness.dark;
                final navigator = AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.light,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarDividerColor: Colors.transparent,
                    systemNavigationBarContrastEnforced: false,
                    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                  ),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: prefs.use24Hours),
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
                final demo = controller;
                if (demo != null) {
                  return ChangeNotifierProvider<AppController>.value(value: demo, child: navigator);
                }
                // Al volver a la bienvenida se conserva el último controlador
                // (lo leen las páginas que se cierran); cada sesión nueva crea
                // otro, así los datos nunca se mezclan.
                final key = session.controllerKey;
                if (key == null) return navigator;
                return ChangeNotifierProvider<AppController>(
                  key: ValueKey(key),
                  create: (_) => session.buildController()..load(),
                  child: navigator,
                );
              },
            );
          },
        ),
      ),
    );
  }
}
