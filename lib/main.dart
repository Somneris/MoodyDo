// Qué hace: Punto de entrada: inicia Firebase y las notificaciones, y arma la app
//   con su tema y sus preferencias.
// Usado por: punto de entrada
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/diseno/movimiento.dart, comun/diseno/tema.dart,
//   demostracion/modo_demostracion.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart, estado/preferencias_del_dispositivo.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart,
//   servicios/almacenamiento_en_memoria.dart, servicios/cerrar_teclado.dart,
//   servicios/estilo_de_categorias.dart, servicios/formato_de_hora.dart,
//   servicios/guardar_actividades.dart, servicios/notificaciones_del_sistema.dart,
//   servicios/sonidos.dart, servicios/vibracion.dart,
//   sincronizacion/iniciar_firebase.dart, paquete provider
import 'servicios/estilo_de_categorias.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'demostracion/modo_demostracion.dart';
import 'comun/diseno/movimiento.dart';
import 'pantallas/entrada/pantallas/puerta_de_entrada.dart';
import 'servicios/vibracion.dart';
import 'servicios/cerrar_teclado.dart';
import 'servicios/almacenamiento_en_memoria.dart';
import 'servicios/notificaciones_del_sistema.dart';
import 'servicios/sonidos.dart';
import 'servicios/guardar_actividades.dart';
import 'servicios/formato_de_hora.dart';
import 'estado/controlador_de_la_app.dart';
import 'estado/preferencias_del_dispositivo.dart';
import 'estado/controlador_de_sesion.dart';
import 'sincronizacion/iniciar_firebase.dart';
import 'comun/diseno/tema.dart';
import 'comun/componentes/botones_y_tarjetas.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // De borde a borde: la app pinta también detrás de la barra del sistema, así
  // no queda una franja negra abajo.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // El tema se lee antes del primer cuadro: abre ya en claro u oscuro.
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
  final device = SharedPreferencesTaskStorage();
  final prefs = DevicePreferences(device);
  await prefs.load();
  final backend = await initFirebase();
  final notifications = await LocalNotificationScheduler.create();
  runApp(MoodyDo(
    deviceStorage: device,
    preferences: prefs,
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
    this.preferences,
  });

  /// Las preferencias ya leídas.
  final DevicePreferences? preferences;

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
        ChangeNotifierProvider(create: (_) => preferences ?? (DevicePreferences(deviceStorage)..load())),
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
                CategoryStyle.dark = dark;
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
