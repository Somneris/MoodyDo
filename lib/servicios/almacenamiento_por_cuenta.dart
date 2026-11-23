// Qué hace: Separa los datos por ámbito (invitado o cuenta) con un prefijo en el
//   almacenamiento.
// Usado por: estado/controlador_de_la_app.dart, estado/controlador_de_sesion.dart,
//   sincronizacion/traer_datos_de_invitado.dart
// Depende de: servicios/guardar_actividades.dart, servicios/guardar_perfil.dart
import 'guardar_actividades.dart';
import 'guardar_perfil.dart';

/// Ámbito de los datos locales.
///
/// Cada sesión (invitado o cada cuenta) guarda sus datos bajo un prefijo
/// propio, de modo que los datos de un invitado nunca se mezclan con los de
/// una cuenta, ni los de una cuenta con los de otra que haya usado antes el
/// mismo dispositivo.
class DataScope {
  const DataScope._(this.id, this.uid);

  const DataScope.guest() : this._('guest', null);

  DataScope.user(String uid) : this._('user/$uid', uid);

  final String id;
  final String? uid;

  bool get isGuest => uid == null;

  @override
  bool operator ==(Object other) => other is DataScope && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}

/// Almacenamiento con prefijo de ámbito sobre un almacenamiento del
/// dispositivo.
class ScopedStorage implements TaskStorage, UserProfileStorage {
  ScopedStorage(this.inner, this.scope);

  final TaskStorage inner;
  final DataScope scope;

  String _key(String key) => '${scope.id}/$key';

  @override
  Future<String?> read(String key) => inner.read(_key(key));

  @override
  Future<void> write(String key, String value) => inner.write(_key(key), value);

  /// Borra todo lo de este ámbito en el dispositivo (al eliminar la cuenta).
  /// Devuelve `false` si el almacenamiento no permite borrar.
  Future<bool> wipe() async {
    final store = inner;
    if (store is! RemovableStorage) return false;
    final prefix = '${scope.id}/';
    await (store as RemovableStorage).removeWhere((key) => key.startsWith(prefix));
    return true;
  }
}

/// Copia los datos guardados antes de que existieran los ámbitos (claves sin
/// prefijo) al ámbito del invitado, una sola vez y sin borrarlos.
class LegacyDataMigration {
  LegacyDataMigration(this.device);

  final TaskStorage device;

  static const doneKey = 'moodydo.legacy_migrated.v1';
  static const legacyKeys = [
    TaskRepository.storageKey,
    TaskRepository.tombstonesKey,
    UserProfileRepository.storageKey,
    UserProfileRepository.updatedAtKey,
    'moodydo.settings.v1',
  ];

  /// Devuelve cuántas claves se copiaron.
  Future<int> run() async {
    if (await device.read(doneKey) == 'true') return 0;
    final guest = ScopedStorage(device, const DataScope.guest());
    var copied = 0;
    for (final key in legacyKeys) {
      final legacy = await device.read(key);
      if (legacy == null || legacy.isEmpty) continue;
      if (await guest.read(key) != null) continue; // nunca sobrescribe
      await guest.write(key, legacy);
      copied++;
    }
    await device.write(doneKey, 'true');
    return copied;
  }
}
