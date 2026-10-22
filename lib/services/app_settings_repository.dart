import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;

import '../models/energy_state.dart';
import 'task_repository.dart';

/// Preferencias del dispositivo: tema, háptica, nombre visible y último nivel
/// de energía informado. Son datos locales; no se sincronizan.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.hapticsEnabled = true,
    this.displayName,
    this.energyState,
  });

  final ThemeMode themeMode;
  final bool hapticsEnabled;
  final String? displayName;
  final EnergyState? energyState;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? hapticsEnabled,
    String? displayName,
    EnergyState? energyState,
    bool clearDisplayName = false,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    displayName: clearDisplayName ? null : displayName ?? this.displayName,
    energyState: energyState ?? this.energyState,
  );

  Map<String, Object?> toJson() => {
    'themeMode': themeMode.name,
    'hapticsEnabled': hapticsEnabled,
    'displayName': displayName,
    'energyState': energyState?.toJson(),
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode: ThemeMode.values.firstWhere(
      (mode) => mode.name == json['themeMode'],
      orElse: () => ThemeMode.dark,
    ),
    hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
    displayName: json['displayName'] as String?,
    energyState: EnergyState.fromJson(json['energyState']),
  );
}

class AppSettingsRepository {
  AppSettingsRepository({TaskStorage? storage})
    : _storage = storage ?? SharedPreferencesTaskStorage();

  static const String storageKey = 'moodydo.settings.v1';

  final TaskStorage _storage;

  Future<AppSettings> load() async {
    final encoded = await _storage.read(storageKey);
    if (encoded == null || encoded.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(encoded) as Map<String, dynamic>);
    } on FormatException {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) =>
      _storage.write(storageKey, jsonEncode(settings.toJson()));
}
