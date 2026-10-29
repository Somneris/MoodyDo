/// Contrato de la persistencia remota. La implementación real usa Cloud
/// Firestore; las pruebas usan una versión en memoria que puede fallar a
/// voluntad para simular desconexiones.
///
/// Estructura (ver README):
/// - `users/{uid}`: `{profile, profileUpdatedAtMs, schemaVersion, syncedAt}`
/// - `users/{uid}/tasks/{taskId}`: JSON de `Task` + `updatedAtMs`,
///   `deletedAtMs` (lápida; `null` si la tarea existe) y `syncedAt`.
/// - `users/{uid}/dailyLogs/{yyyy-MM-dd}`: registro diario + `updatedAtMs` y
///   `syncedAt`.
///
/// Solo los usuarios autenticados sincronizan; el invitado nunca escribe.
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
  const AuthUser({required this.uid, this.email});

  final String uid;
  final String? email;
}

/// Identidad con correo y contraseña. Las contraseñas solo pasan por
/// Firebase Authentication: nunca se guardan en Firestore ni en el
/// dispositivo.
abstract interface class IdentityService {
  AuthUser? get currentUser;

  Future<AuthUser> signIn(String email, String password);

  Future<AuthUser> register(String email, String password);

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

/// Error de identidad con un mensaje apto para la interfaz.
class IdentityException implements Exception {
  const IdentityException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}
