// Qué hace: Sesión actual: bienvenida, invitado o cuenta; crea un controlador por
//   ámbito para que los datos nunca se mezclen.
// Usado por: main.dart, pantallas/cuenta/componentes/cargar_demostracion.dart,
//   pantallas/cuenta/componentes/estado_de_sincronizacion.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/confirmar_correo.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: estado/controlador_de_la_app.dart,
//   servicios/almacenamiento_por_cuenta.dart, servicios/guardar_actividades.dart,
//   servicios/guardar_ajustes.dart, servicios/guardar_perfil.dart,
//   servicios/guardar_registros_diarios.dart,
//   servicios/notificaciones_del_sistema.dart,
//   sincronizacion/contrato_de_la_nube.dart, sincronizacion/iniciar_firebase.dart,
//   sincronizacion/sincronizar.dart, sincronizacion/traer_datos_de_invitado.dart
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../servicios/guardar_ajustes.dart';
import '../servicios/guardar_registros_diarios.dart';
import '../servicios/notificaciones_del_sistema.dart';
import '../servicios/almacenamiento_por_cuenta.dart';
import '../servicios/guardar_actividades.dart';
import '../servicios/guardar_perfil.dart';
import '../sincronizacion/iniciar_firebase.dart';
import '../sincronizacion/traer_datos_de_invitado.dart';
import '../sincronizacion/contrato_de_la_nube.dart';
import '../sincronizacion/sincronizar.dart';
import 'controlador_de_la_app.dart';

enum SessionPhase { loading, welcome, verify, active }

/// Sesión actual: bienvenida, invitado (solo local) o cuenta autenticada.
///
/// Construye un [AppController] por ámbito de datos: al cambiar de sesión se
/// crean repositorios nuevos sobre otro prefijo de almacenamiento, de modo
/// que los datos nunca se mezclan entre invitado y cuentas.
class SessionController extends ChangeNotifier {
  SessionController({
    required this.device,
    this.backend,
    this.notificationScheduler,
    this.online,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  /// Avisa si hay red.
  final Stream<bool> Function()? online;

  /// Los correos que entraron con Google en este teléfono.
  static const googleKey = 'moodydo.google.v1';

  static const sessionKey = 'moodydo.session.v1';

  final TaskStorage device;
  final FirebaseBackend? backend;

  /// Notificaciones del sistema (null en pruebas o plataformas sin soporte).
  final NotificationScheduler? notificationScheduler;
  final DateTime Function() clock;

  SessionPhase _phase = SessionPhase.loading;
  DataScope _scope = const DataScope.guest();
  String? _email;
  bool _pendingMigration = false;
  String? _pendingName;

  /// La cuenta se acaba de crear: no hay nada que descargar y toca configurarla.
  bool _justRegistered = false;

  SessionPhase get phase => _phase;
  DataScope get scope => _scope;
  bool get isGuest => _scope.isGuest;
  String? get email => _email;
  String? get uid => _scope.uid;
  bool get firebaseConfigured => backend != null;
  IdentityService? get identity => backend?.identity;

  /// Hay datos del invitado que se pueden migrar a la cuenta recién abierta.
  bool get pendingMigration => _pendingMigration;

  Future<void> init() async {
    try {
      await LegacyDataMigration(device).run();
    } catch (error) {
      debugPrint('No se pudieron copiar los datos anteriores: $error');
    }
    final user = backend?.identity.currentUser;
    if (user != null) {
      await _enter(user);
      return;
    }
    final saved = await _readMode();
    if (saved == 'guest') {
      _activate(const DataScope.guest());
    } else {
      _phase = SessionPhase.welcome;
      notifyListeners();
    }
  }

  Future<String?> _readMode() async {
    try {
      final encoded = await device.read(sessionKey);
      if (encoded == null) return null;
      return (jsonDecode(encoded) as Map<String, dynamic>)['mode'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveMode(String mode) => device.write(sessionKey, jsonEncode({'mode': mode}));

  /// Clave del controlador de datos. Cambia en cada activación (así nunca se
  /// reutilizan datos de otra sesión) y se conserva al volver a la
  /// bienvenida, para que las páginas que se cierran animadas aún lo lean.
  String? get controllerKey => _controllerKey;
  String? _controllerKey;
  int _generation = 0;

  void _activate(DataScope scope, {String? email}) {
    _controllerKey = 'scope-${scope.id}-${++_generation}';
    _scope = scope;
    _email = email;
    _phase = SessionPhase.active;
    notifyListeners();
  }

  Future<void> _activateUser(AuthUser user) async {
    await _saveMode('user');
    _pendingMigration = await GuestMigration.hasPendingGuestData(device, user.uid);
    _activate(DataScope.user(user.uid), email: user.email);
  }

  Future<void> continueAsGuest() async {
    await _saveMode('guest');
    _activate(const DataScope.guest());
  }

  /// Acaba de entrar: se dice que su información está llegando.
  bool _justSignedIn = false;

  Future<void> signIn(String email, String password) async {
    final user = await _requireIdentity().signIn(email, password);
    _justSignedIn = true;
    _justRegistered = false;
    await _forgetGoogle(user.email);
    await _enter(user);
  }

  /// Entra con Google. Si no había cuenta, la crea cuando [confirmNew] dice que
  /// sí. `true` si la creó, `false` si ya existía y `null` si no entró.
  Future<bool?> signInWithGoogle({Future<bool> Function(String? email)? confirmNew}) async {
    final user = await _requireIdentity().signInWithGoogle();
    if (user == null) return null;
    // Firebase solo dice que es nueva al entrar: si no la quiere, se quita.
    if (user.isNew && confirmNew != null && !await confirmNew(user.email)) {
      try {
        await _requireIdentity().deleteUser();
      } catch (error) {
        debugPrint('No se pudo quitar la cuenta que no se quiso crear: $error');
      }
      await backend?.identity.signOut();
      return null;
    }
    _justRegistered = user.isNew;
    _justSignedIn = !user.isNew;
    if (user.isNew) _pendingName = user.name?.trim();
    // Con contraseña propia sí se puede restablecer aquí.
    if (user.email case final email?) await (user.google ? _rememberGoogle(email) : _forgetGoogle(email));
    await _activateUser(user);
    return user.isNew;
  }

  /// La sesión abierta entró con Google: aquí no tiene contraseña.
  bool get usesGoogle => backend?.identity.currentUser?.google ?? false;

  /// Ya puede entrar con Google.
  bool get googleLinked => backend?.identity.currentUser?.googleLinked ?? false;

  /// Añade Google a esta cuenta; la contraseña sigue sirviendo.
  Future<bool> linkGoogle() async {
    final done = await _requireIdentity().linkGoogle();
    if (done) notifyListeners();
    return done;
  }

  Future<Set<String>> _googleEmails() async {
    try {
      final saved = await device.read(googleKey);
      return saved == null ? {} : {...(jsonDecode(saved) as List).cast<String>()};
    } catch (_) {
      return {};
    }
  }

  Future<void> _rememberGoogle(String email) async => device.write(googleKey, jsonEncode([...{...await _googleEmails(), email.toLowerCase()}]));

  /// Ya no entra solo con Google (se borró o ahora tiene contraseña).
  Future<void> _forgetGoogle(String? email) async {
    final saved = await _googleEmails();
    if (email != null && saved.remove(email.trim().toLowerCase())) await device.write(googleKey, jsonEncode([...saved]));
  }

  /// Ese correo entró con Google en este teléfono: su contraseña es la de
  /// Google.
  Future<bool> isGoogleEmail(String email) async => (await _googleEmails()).contains(email.trim().toLowerCase());

  /// Con el correo sin confirmar no se entra todavía.
  Future<void> _enter(AuthUser user) async {
    if (!user.needsVerification) return _activateUser(user);
    _email = user.email;
    _phase = SessionPhase.verify;
    notifyListeners();
  }

  /// ¿Ya tocó el enlace? Si sí, entra.
  Future<bool> checkVerified() async {
    final user = await _requireIdentity().reload();
    if (user == null || user.needsVerification || _phase != SessionPhase.verify) return false;
    // Recién creada en este momento, no hay nada que descargar. Si no, puede
    // tener datos de antes: primero se traen y después se decide.
    _justSignedIn = !_justRegistered;
    _pendingName ??= user.name?.trim();
    await _activateUser(user);
    return true;
  }

  Future<void> resendVerification() => _requireIdentity().sendVerification();

  /// «Usar otro correo»: la cuenta sin confirmar no se queda.
  Future<void> cancelVerification() async {
    try {
      await backend?.identity.deleteUser();
    } catch (error) {
      debugPrint('No se pudo quitar la cuenta sin confirmar: $error');
    }
    _pendingName = null;
    _justRegistered = false;
    await signOut();
  }

  /// Crea la cuenta; [name] se guarda en el perfil sincronizado.
  Future<void> register(String email, String password, {String? name}) async {
    final user = await _requireIdentity().register(email, password, name: name);
    _pendingName = name?.trim();
    _justRegistered = true;
    await _forgetGoogle(user.email);
    await _enter(user);
  }

  Future<void> sendPasswordReset(String email) => _requireIdentity().sendPasswordReset(email);

  /// Cierra la sesión de la cuenta. Sus datos locales quedan en su ámbito
  /// (se recuperan al volver a entrar); los del invitado no se tocan.
  Future<void> signOut() async {
    await backend?.identity.signOut();
    // Los avisos de la cuenta no deben seguir llegando tras cerrar sesión.
    await notificationScheduler?.cancelAll();
    await _saveMode('none');
    _pendingMigration = false;
    _scope = const DataScope.guest();
    _email = null;
    _phase = SessionPhase.welcome;
    notifyListeners();
  }

  /// Elimina la cuenta para siempre: confirma la contraseña, borra sus datos
  /// en la nube y en este dispositivo y, al final, el usuario de Firebase.
  /// Sin cuenta (invitado), borra los datos de este dispositivo.
  ///
  /// Lanza [IdentityException] con un mensaje para la persona; si falla la
  /// contraseña no se toca nada; si falla después, la cuenta sigue activa, pero
  /// parte de la nube puede haberse borrado ya.
  ///
  /// [beforeLeaving] se llama justo antes de volver a la bienvenida (para
  /// cerrar las páginas abiertas que dependen de la sesión).
  Future<void> deleteAccount({String? password, SyncService? sync, VoidCallback? beforeLeaving}) async {
    final uid = _scope.uid;
    if (uid != null) {
      final identity = _requireIdentity();
      final remote = backend?.remote;
      if (remote == null) throw const IdentityException('Firebase no está configurado en esta compilación.');
      // Primero la contraseña: si no es correcta, no se toca nada.
      await identity.confirmPassword(password ?? '');
      await sync?.pause();
      try {
        await remote.deleteAllUserData(uid);
      } catch (error) {
        sync?.resume();
        debugPrint('No se pudieron borrar los datos: $error');
        throw const IdentityException(
          'No pude borrar todo: una parte de la nube puede haberse borrado ya. Revisa tu conexión e inténtalo otra vez; tu cuenta sigue activa.',
          code: 'delete-failed',
        );
      }
      try {
        await identity.deleteUser();
      } catch (error) {
        sync?.resume();
        debugPrint('No se pudo eliminar el usuario: $error');
        throw const IdentityException(
          'Tus datos de la nube ya se borraron, pero falta cerrar la cuenta. Inténtalo otra vez.',
          code: 'delete-failed',
        );
      }
    }
    // Lo de este dispositivo: sus actividades, ajustes, avisos y la cola.
    await _forgetGoogle(_email);
    await ScopedStorage(device, _scope).wipe();
    await notificationScheduler?.cancelAll();
    await _saveMode('none');
    beforeLeaving?.call();
    _pendingMigration = false;
    _scope = const DataScope.guest();
    _email = null;
    _phase = SessionPhase.welcome;
    notifyListeners();
  }

  /// Desde el modo invitado, vuelve a la bienvenida para iniciar sesión o
  /// registrarse. Los datos del invitado se conservan.
  Future<void> leaveGuest() async {
    await _saveMode('none');
    _phase = SessionPhase.welcome;
    notifyListeners();
  }

  void dismissMigration() {
    _pendingMigration = false;
    notifyListeners();
  }

  IdentityService _requireIdentity() {
    final identity = backend?.identity;
    if (identity == null) {
      throw const IdentityException(
        'Firebase no está configurado en esta compilación. Puedes continuar como invitado.',
      );
    }
    return identity;
  }

  /// Controlador del ámbito actual con repositorios propios y, si es una
  /// cuenta, su sincronización con Firestore.
  AppController buildController() {
    final storage = ScopedStorage(device, _scope);
    final tasks = TaskRepository(storage: storage, clock: clock);
    final profiles = UserProfileRepository(storage: storage, clock: clock);
    final logs = DailyLogRepository(storage: storage, clock: clock);
    final remote = backend?.remote;
    final uid = _scope.uid;
    return AppController(
      taskRepository: tasks,
      profileRepository: profiles,
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: logs,
      scope: _scope,
      initialDisplayName: _takePendingName(),
      isNewAccount: _takeJustRegistered(),
      justSignedIn: _takeJustSignedIn(),
      notifications: notificationScheduler == null
          ? null
          : NotificationService(scheduler: notificationScheduler!, storage: storage, clock: clock),
      clock: clock,
      sync: uid == null || remote == null
          ? null
          : SyncService(
              uid: uid,
              tasks: tasks,
              profiles: profiles,
              dailyLogs: logs,
              storage: storage,
              remote: remote,
              online: online,
              clock: clock,
            ),
    );
  }

  bool _takeJustRegistered() {
    final value = _justRegistered;
    _justRegistered = false;
    return value;
  }

  bool _takeJustSignedIn() {
    final value = _justSignedIn;
    _justSignedIn = false;
    return value;
  }

  String? _takePendingName() {
    final name = _pendingName;
    _pendingName = null;
    return name;
  }

  /// Migra los datos del invitado a la cuenta activa.
  Future<GuestMigrationReport> migrateGuest(
    AppController target, {
    ProfileMergeChoice profileChoice = ProfileMergeChoice.keepAccount,
  }) async {
    final uid = _scope.uid;
    if (uid == null) throw StateError('No hay una cuenta activa.');
    final report = await GuestMigration(
      device: device,
      targetTasks: target.taskRepository,
      targetProfiles: target.profileRepository,
      targetLogs: target.dailyLogRepository,
      sync: target.sync,
    ).run(uid: uid, profileChoice: profileChoice);
    await target.reloadFromRepositories();
    _pendingMigration = false;
    notifyListeners();
    return report;
  }

  Future<bool> accountHasProfile(AppController target) async =>
      (await target.profileRepository.loadProfile())?.hasCompletedOnboarding ?? false;
}
