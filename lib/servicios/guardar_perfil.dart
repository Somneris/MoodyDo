// Qué hace: Persistencia local del perfil y aviso de cambios para sincronizar.
// Usado por: demostracion/cargar_datos_de_prueba.dart,
//   demostracion/modo_demostracion.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart, servicios/almacenamiento_en_memoria.dart,
//   servicios/almacenamiento_por_cuenta.dart, sincronizacion/sincronizar.dart,
//   sincronizacion/traer_datos_de_invitado.dart
// Depende de: modelos/perfil.dart, paquete shared_preferences
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../modelos/perfil.dart';

abstract interface class UserProfileStorage {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

class SharedPreferencesUserProfileStorage implements UserProfileStorage {
  SharedPreferencesUserProfileStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read(String key) => _preferences.getString(key);

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString(key, value);
}

/// Persistencia local del perfil. Guarda aparte la fecha de la última
/// modificación local para resolver conflictos al sincronizar.
class UserProfileRepository {
  UserProfileRepository({UserProfileStorage? storage, DateTime Function()? clock})
    : _storage = storage ?? SharedPreferencesUserProfileStorage(),
      _clock = clock ?? DateTime.now;

  static const String storageKey = 'moodydo.user_profile.v1';
  static const String updatedAtKey = 'moodydo.user_profile.updated_at.v1';

  final UserProfileStorage _storage;
  final DateTime Function() _clock;
  UserProfile? _cache;
  bool _hasLoaded = false;

  /// Avisado tras cada guardado local (la sincronización lo encola).
  void Function(UserProfile profile, DateTime updatedAt)? onSaved;

  Future<UserProfile?> loadProfile() async {
    if (_hasLoaded) return _cache;
    final encoded = await _storage.read(storageKey);
    if (encoded == null || encoded.isEmpty) {
      _hasLoaded = true;
      return null;
    }
    _cache = UserProfile.fromJson(jsonDecode(encoded) as Map<String, dynamic>);
    _hasLoaded = true;
    return _cache;
  }

  Future<DateTime?> loadUpdatedAt() async {
    final value = await _storage.read(updatedAtKey);
    final ms = value == null ? null : int.tryParse(value);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> saveProfile(UserProfile profile) async {
    final updatedAt = DateTime.fromMillisecondsSinceEpoch(
      _clock().millisecondsSinceEpoch,
    );
    await _write(profile, updatedAt);
    onSaved?.call(profile, updatedAt);
  }

  Future<void> _write(UserProfile profile, DateTime updatedAt) async {
    await _storage.write(storageKey, jsonEncode(profile.toJson()));
    await _storage.write(updatedAtKey, '${updatedAt.millisecondsSinceEpoch}');
    _cache = profile;
    _hasLoaded = true;
  }

  /// Aplica el perfil remoto solo si es más reciente que el local.
  Future<bool> mergeRemote(UserProfile remote, DateTime remoteUpdatedAt) async {
    final local = await loadUpdatedAt();
    if (local != null && !remoteUpdatedAt.isAfter(local)) return false;
    await _write(remote, remoteUpdatedAt);
    return true;
  }
}
