// Qué hace: Punto de entrada: inicia Firebase y las notificaciones, y arma la app
//   con su tema y sus preferencias.
// Usado por: punto de entrada
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/diseno/movimiento.dart, comun/diseno/tema.dart,
//   demostracion/modo_demostracion.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart, estado/preferencias_del_dispositivo.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart,
//   servicios/almacenamiento_en_memoria.dart, servicios/barra_del_navegador.dart,
//   servicios/cerrar_teclado.dart, servicios/estilo_de_categorias.dart,
//   servicios/formato_de_hora.dart, servicios/guardar_actividades.dart,
//   servicios/notificaciones_del_sistema.dart, servicios/sonidos.dart,
//   servicios/vibracion.dart, sincronizacion/iniciar_firebase.dart, paquete
//   connectivity_plus, paquete provider
import 'dart:async';
import 'servicios/barra_del_navegador.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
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
  if (kIsWeb) {
    prepareBrowserPage();
    WidgetsBinding.instance.addPostFrameCallback((_) => paintBrowserBar());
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
    online: _online,
    clock: testClock(),
  ));
}

/// Si el teléfono tiene red, y cada vez que cambia.
Stream<bool> _online() async* {
  bool connected(List<ConnectivityResult> results) => results.any((r) => r != ConnectivityResult.none);
  final connectivity = Connectivity();
  yield connected(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(connected);
}

/// El alto de la franja de botones (atrás, inicio y recientes); 0 con gestos,
/// donde la app llega hasta abajo.
double _buttonBar(BuildContext context) {
  final bottom = MediaQuery.viewPaddingOf(context).bottom;
  return defaultTargetPlatform == TargetPlatform.android && bottom >= 40 ? bottom : 0;
}

/// Con botones de navegación, la app termina encima de ellos y la franja queda
/// negra.
class _AboveButtons extends StatelessWidget {
  const _AboveButtons({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bar = _buttonBar(context);
    final media = MediaQuery.of(context);
    double less(double value) => value > bar ? value - bar : 0;
    // Siempre la misma forma: si cambia la franja, no se pierde el estado.
    return ColoredBox(
      color: Colors.black,
      child: Padding(
        padding: EdgeInsets.only(bottom: bar),
        child: MediaQuery(
          data: bar == 0
              ? media
              : media.copyWith(
                  size: Size(media.size.width, media.size.height - bar),
                  padding: media.padding.copyWith(bottom: less(media.padding.bottom)),
                  viewPadding: media.viewPadding.copyWith(bottom: less(media.viewPadding.bottom)),
                  viewInsets: media.viewInsets.copyWith(bottom: less(media.viewInsets.bottom)),
                ),
          child: child,
        ),
      ),
    );
  }
}

/// La apariencia y el formato de hora van con la cuenta: al cargarla se aplican
/// y, al cambiarlos, se guardan en ella.
class _AccountPreferences extends StatefulWidget {
  const _AccountPreferences({required this.child});

  final Widget child;

  @override
  State<_AccountPreferences> createState() => _AccountPreferencesState();
}

class _AccountPreferencesState extends State<_AccountPreferences> {
  late final AppController _controller = context.read<AppController>();
  late final DevicePreferences _prefs = context.read<DevicePreferences>();
  void _save(Map<String, String> saved) => unawaited(_controller.savePreferences(saved));
  Map<String, String>? _applied;

  @override
  void initState() {
    super.initState();
    _prefs.onChanged = _save;
    _controller.addListener(_apply);
    _apply();
  }

  void _apply() {
    final saved = _controller.profileLoaded ? _controller.profile.preferences : null;
    if (saved == null || saved.isEmpty || mapEquals(saved, _applied)) return;
    _applied = saved;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_prefs.applyFromAccount(saved));
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_apply);
    if (_prefs.onChanged == _save) _prefs.onChanged = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// En la web, Flutter no sabe cuánto tapa la barra de estado del iPhone.
class _BelowStatusBar extends StatefulWidget {
  const _BelowStatusBar({required this.child});

  final Widget child;

  @override
  State<_BelowStatusBar> createState() => _BelowStatusBarState();
}

class _BelowStatusBarState extends State<_BelowStatusBar> {
  @override
  void initState() {
    super.initState();
    if (kIsWeb) addBrowserPanListener(_moved);
  }

  @override
  void dispose() {
    if (kIsWeb) removeBrowserPanListener(_moved);
    super.dispose();
  }

  void _moved() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return widget.child;
    final media = MediaQuery.of(context);
    final inset = browserTopInset();
    final top = inset > media.padding.top ? inset : media.padding.top;
    // Si el navegador ya subió la página, el teclado tapa menos.
    final keyboard = media.viewInsets.bottom;
    final left = keyboard == 0 ? 0.0 : (keyboard - browserPan()).clamp(0.0, keyboard);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(top: top),
        viewPadding: media.viewPadding.copyWith(top: top),
        viewInsets: media.viewInsets.copyWith(bottom: left),
      ),
      child: widget.child,
    );
  }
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
    this.online,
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

  /// Avisa si hay red (null en pruebas).
  final Stream<bool> Function()? online;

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
            online: online,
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
                    // En la web, la barra va en negro (barra_del_navegador.dart).
                    statusBarColor: kIsWeb ? null : Colors.transparent,
                    statusBarIconBrightness: Brightness.light,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarDividerColor: Colors.transparent,
                    systemNavigationBarContrastEnforced: false,
                    // Con botones van sobre una franja negra.
                    systemNavigationBarIconBrightness: dark || _buttonBar(context) > 0 ? Brightness.light : Brightness.dark,
                  ),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: prefs.use24Hours),
                    child: _BelowStatusBar(child: _AboveButtons(child: child ?? const SizedBox.shrink())),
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
                  child: _AccountPreferences(child: navigator),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
