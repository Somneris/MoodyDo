// Qué hace: Preferencias del dispositivo, comunes a todas las sesiones: tema,
//   vibración y sonidos.
// Usado por: main.dart, pantallas/s01_reposo/reposo.dart,
//   pantallas/s10_cuenta/cuenta.dart
// Depende de: services/task_repository.dart, services/time_format.dart
import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/task_repository.dart';
import '../services/time_format.dart';

/// Preferencias del dispositivo, comunes a todas las sesiones: tema y
/// vibración. Se aplican también en la pantalla de bienvenida, antes de
/// elegir invitado o cuenta.
class DevicePreferences extends ChangeNotifier {
  DevicePreferences(this._storage);

  static const storageKey = 'moodydo.device.v1';

  final TaskStorage _storage;
  ThemeMode _themeMode = ThemeMode.light;
  bool _hapticsEnabled = true;
  bool _soundsEnabled = true;
  bool _use24Hours = true;

  bool get use24Hours => _use24Hours;
  ThemeMode get themeMode => _themeMode;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get soundsEnabled => _soundsEnabled;

  Future<void> load() async {
    try {
      final encoded = await _storage.read(storageKey);
      if (encoded == null) return;
      final json = jsonDecode(encoded) as Map<String, dynamic>;
      _themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == json['themeMode'],
        orElse: () => ThemeMode.light,
      );
      _hapticsEnabled = json['hapticsEnabled'] as bool? ?? true;
      _soundsEnabled = json['soundsEnabled'] as bool? ?? true;
      _use24Hours = json['use24Hours'] as bool? ?? true;
      notifyListeners();
    } catch (error) {
      debugPrint('Preferencias del dispositivo ilegibles: $error');
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _save();
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _hapticsEnabled = enabled;
    notifyListeners();
    await _save();
  }

  Future<void> setUse24Hours(bool value) async {
    _use24Hours = value;
    TimeFormat.use24Hours = value;
    notifyListeners();
    await _save();
  }

  Future<void> setSoundsEnabled(bool enabled) async {
    _soundsEnabled = enabled;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      await _storage.write(
        storageKey,
        jsonEncode({
          'themeMode': _themeMode.name,
          'hapticsEnabled': _hapticsEnabled,
          'soundsEnabled': _soundsEnabled,
          'use24Hours': _use24Hours,
        }),
      );
    } catch (error) {
      debugPrint('No se pudieron guardar las preferencias: $error');
    }
  }
}
