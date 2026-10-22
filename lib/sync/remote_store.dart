/// Contrato de la persistencia remota. La implementación real usa Cloud
/// Firestore; las pruebas usan una versión en memoria que puede fallar a
/// voluntad para simular desconexiones.
///
/// Estructura (ver README):
/// - `users/{uid}`: `{profile, profileUpdatedAtMs, schemaVersion}`
/// - `users/{uid}/tasks/{taskId}`: JSON de `Task` + `updatedAtMs` y
///   `deletedAtMs` (lápida; `null` si la tarea existe).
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

/// Identidad remota del usuario.
abstract interface class IdentityService {
  /// `uid` actual o `null` si no hay sesión.
  String? get uid;

  bool get isAnonymous;

  String? get email;

  /// Garantiza una identidad (anónima si no hay sesión).
  Future<String> ensureSignedIn();

  /// Convierte la cuenta anónima en permanente sin cambiar el `uid`.
  Future<void> linkEmail(String email, String password);

  /// Entra a una cuenta existente (cambia el `uid`).
  Future<String> signInWithEmail(String email, String password);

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
