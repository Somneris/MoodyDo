import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_profile.dart';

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

class UserProfileRepository {
  UserProfileRepository({UserProfileStorage? storage})
    : _storage = storage ?? SharedPreferencesUserProfileStorage();

  static const String storageKey = 'moodydo.user_profile.v1';

  final UserProfileStorage _storage;
  UserProfile? _cache;
  bool _hasLoaded = false;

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

  Future<void> saveProfile(UserProfile profile) async {
    _cache = profile;
    _hasLoaded = true;
    await _storage.write(storageKey, jsonEncode(profile.toJson()));
  }
}
