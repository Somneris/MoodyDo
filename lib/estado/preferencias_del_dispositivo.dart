// Qué hace: Preferencias del dispositivo, comunes a todas las sesiones: tema,
//   vibración y sonidos.
// Usado por: main.dart, pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart
// Depende de: servicios/formato_de_hora.dart, servicios/guardar_actividades.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../servicios/guardar_actividades.dart';
import '../servicios/formato_de_hora.dart';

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
  bool _use24Hours = false;

  /// Se cambió una preferencia: se guarda también en la cuenta.
  ValueChanged<Map<String, String>>? onChanged;

  Map<String, String> get asMap => {
    'themeMode': _themeMode.name,
    'use24Hours': '$_use24Hours',
    'sounds': '$_soundsEnabled',
    'haptics': '$_hapticsEnabled',
  };

  /// Las de la cuenta mandan sobre las de este teléfono.
  Future<void> applyFromAccount(Map<String, String> saved) async {
    if (saved.isEmpty || mapEquals(saved, asMap)) return;
    _themeMode = ThemeMode.values.where((mode) => mode.name == saved['themeMode']).firstOrNull ?? _themeMode;
    _use24Hours = switch (saved['use24Hours']) { 'true' => true, 'false' => false, _ => _use24Hours };
    _soundsEnabled = saved['sounds'] == null ? _soundsEnabled : saved['sounds'] == 'true';
    _hapticsEnabled = saved['haptics'] == null ? _hapticsEnabled : saved['haptics'] == 'true';
    TimeFormat.use24Hours = _use24Hours;
    notifyListeners();
    unawaited(_tellSystem());
    await _store();
  }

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
      // 12 horas, salvo que se haya elegido 24.
      _use24Hours = json['hoursChosen'] == true && json['use24Hours'] == true;
      notifyListeners();
      unawaited(_tellSystem());
    } catch (error) {
      debugPrint('Preferencias del dispositivo ilegibles: $error');
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    unawaited(_tellSystem());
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

  /// Android recuerda el tema para abrir la app ya en claro u oscuro.
  Future<void> _tellSystem() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await const MethodChannel('moodydo/theme').invokeMethod<void>('setNight', _themeMode.name);
    } catch (_) {
      // Sin el canal (pruebas), no pasa nada.
    }
  }

  Future<void> _save() async {
    await _store();
    onChanged?.call(asMap);
  }

  Future<void> _store() async {
    try {
      await _storage.write(
        storageKey,
        jsonEncode({
          'themeMode': _themeMode.name,
          'hapticsEnabled': _hapticsEnabled,
          'soundsEnabled': _soundsEnabled,
          'use24Hours': _use24Hours,
          'hoursChosen': true,
        }),
      );
    } catch (error) {
      debugPrint('No se pudieron guardar las preferencias: $error');
    }
  }
}
