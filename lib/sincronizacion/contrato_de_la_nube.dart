// Qué hace: Contrato de la nube y de la identidad, para poder probar la
//   sincronización sin Firebase.
// Usado por: demostracion/cargar_datos_de_prueba.dart,
//   estado/controlador_de_sesion.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/confirmar_correo.dart,
//   sincronizacion/cuenta_de_firebase.dart,
//   sincronizacion/guardar_en_firestore.dart, sincronizacion/iniciar_firebase.dart,
//   sincronizacion/sincronizar.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
abstract interface class RemoteStore {
  /// Sube la tarea solo si la remota no es más reciente. Devuelve `false` si
  /// se descartó porque la copia remota ya era más nueva.
  Future<bool> upsertTaskIfNewer(String uid, Map<String, Object?> task, int updatedAtMs);

  /// Marca la tarea como eliminada (lápida) si la remota no es más reciente.
  Future<bool> deleteTaskIfNewer(String uid, String taskId, int deletedAtMs);

  /// Cambios de tareas cuyo sello del servidor es posterior a [sinceMs]. El
  /// cursor usa la hora del servidor, no la del dispositivo, para que un
  /// reloj desajustado no haga perder cambios.
  Future<List<RemoteTaskChange>> fetchTaskChanges(String uid, int sinceMs);

  Future<bool> upsertProfileIfNewer(String uid, Map<String, Object?> profile, int updatedAtMs);

  Future<RemoteProfile?> fetchProfile(String uid);

  Future<bool> upsertDailyLogIfNewer(String uid, Map<String, Object?> log, int updatedAtMs);

  Future<List<RemoteDailyLog>> fetchDailyLogs(String uid, int sinceMs);

  /// Ids de las tareas remotas existentes (para la carga de la demo).
  Future<Set<String>> existingTaskIds(String uid);

  /// Borra para siempre todo lo del usuario: sus tareas, sus registros
  /// diarios y su documento (perfil). Al eliminar la cuenta.
  Future<void> deleteAllUserData(String uid);
}

class RemoteTaskChange {
  const RemoteTaskChange({
    required this.id,
    required this.updatedAtMs,
    required this.cursorMs,
    this.data,
    this.deletedAtMs,
  });

  final String id;
  final int updatedAtMs;

  /// Sello del servidor de la última escritura (cursor de descarga).
  final int cursorMs;
  final Map<String, dynamic>? data;
  final int? deletedAtMs;

  bool get isDeleted => deletedAtMs != null;
}

class RemoteProfile {
  const RemoteProfile({required this.data, required this.updatedAtMs});

  final Map<String, dynamic> data;
  final int updatedAtMs;
}

class RemoteDailyLog {
  const RemoteDailyLog({required this.data, required this.cursorMs});

  final Map<String, dynamic> data;
  final int cursorMs;
}

/// Usuario autenticado.
class AuthUser {
  const AuthUser({required this.uid, this.email, this.name, this.google = false, this.googleLinked = false, this.isNew = false, this.needsVerification = false});

  final String uid;
  final String? email;
  final String? name;

  /// Entra solo con Google: aquí no tiene contraseña.
  final bool google;

  /// Puede entrar con Google (y quizá también con contraseña).
  final bool googleLinked;

  /// Se acaba de crear.
  final bool isNew;

  /// Falta confirmar el correo con el enlace.
  final bool needsVerification;
}

/// Identidad con correo y contraseña. Las contraseñas solo pasan por
/// Firebase Authentication: nunca se guardan en Firestore ni en el
/// dispositivo.
abstract interface class IdentityService {
  AuthUser? get currentUser;

  Future<AuthUser> signIn(String email, String password);

  /// Crea la cuenta y envía el enlace para confirmar el correo.
  Future<AuthUser> register(String email, String password, {String? name});

  /// Abre la ventana de cuentas de Google. `null` si se cierra sin elegir.
  Future<AuthUser?> signInWithGoogle();

  /// Añade Google a la sesión abierta, con el mismo correo; la contraseña sigue
  /// sirviendo. `false` si se cierra sin elegir.
  Future<bool> linkGoogle();

  /// Vuelve a enviar el enlace para confirmar el correo.
  Future<void> sendVerification();

  /// Lee otra vez el usuario (por si ya confirmó el correo).
  Future<AuthUser?> reload();

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();

  /// Confirma la contraseña de la sesión actual (Firebase pide un inicio de
  /// sesión reciente para eliminar la cuenta). Lanza [IdentityException].
  /// Con Google, vuelve a pedir la cuenta en lugar de la contraseña.
  Future<void> confirmPassword(String password);

  /// Elimina el usuario de Firebase Authentication. Lanza [IdentityException].
  Future<void> deleteUser();
}

/// Error de identidad con un mensaje apto para la interfaz.
class IdentityException implements Exception {
  const IdentityException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}
