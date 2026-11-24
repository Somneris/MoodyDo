// Qué hace: Ajustes locales de cada sesión: nombre, energía actual, último descanso
//   y qué tareas diarias ya se hicieron.
// Usado por: demostracion/cargar_datos_de_prueba.dart,
//   demostracion/modo_demostracion.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart
// Depende de: modelos/categoria.dart, modelos/estado_de_energia.dart,
//   servicios/guardar_actividades.dart
// Notas: No se sincronizan.
import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;

import '../modelos/categoria.dart';
import '../modelos/estado_de_energia.dart';
import 'guardar_actividades.dart';

/// Preferencias del dispositivo: tema, háptica, nombre visible y último nivel
/// de energía informado. Son datos locales; no se sincronizan.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.hapticsEnabled = true,
    this.displayName,
    this.energyState,
    this.lowEnergyAskedOn,
    this.pendingRest,
    this.lastRetentionOn,
    this.leads = const [],
    this.markReminderOn = false,
    this.forgotEvents = const [],
    this.sleepNoticeDismissedOn,
    this.importantNotices = true,
    this.moodyIdeas = true,
    this.markReminderOffOn,
    this.durationReminders = const {},
    this.keptTimes = const [],
    this.restedAt,
    this.restedEnergy,
    this.sleepingOn,
    this.awakeOn,
    this.adviceFollowed = false,
  });

  /// El último descanso: cuándo y con cuánta energía quedó.
  final String? restedAt;
  final double? restedEnergy;

  /// La noche en que dijo que se iba a dormir y el día en que dijo que ya se
  /// despertó (aaaa-mm-dd).
  final String? sleepingOn;
  final String? awakeOn;

  /// Siguió alguna vez un consejo de Progreso (logro).
  final bool adviceFollowed;

  /// Actividades cuya hora la persona mantuvo (id@hora): Moody no insiste.
  final List<String> keptTimes;

  /// Cuándo la persona apagó el recordatorio para marcar (RE5).
  final String? markReminderOffOn;

  /// RE6: categoría → cuánto más suele tardar (%).
  final Map<String, int> durationReminders;

  /// C&A5: avisos importantes (lo atrasado) en el teléfono.
  final bool importantNotices;

  /// C&A5: «Ideas de Moody» en el panel de notificaciones.
  final bool moodyIdeas;

  /// C&A5: avisos antes de cada actividad, en minutos (hasta dos; vacío es
  /// «Ninguno»).
  final List<int> leads;

  /// El recordatorio temporal para marcar está activo (Moody lo activa y lo
  /// apaga solo).
  final bool markReminderOn;

  /// Días (aaaa-mm-dd) en que se respondió «Lo olvidé» a un evento (EV5).
  final List<String> forgotEvents;

  /// Día en que se cerró el aviso de sueño (AV6), para no repetirlo esa semana.
  final String? sleepNoticeDismissedOn;

  /// Día en que ya se aplicó la retención, para no repetirla.
  final String? lastRetentionOn;

  /// Día en que ya se preguntó por energía baja, para no repetirlo.
  final String? lowEnergyAskedOn;

  /// Último descanso, para aprender cuánto recuperó con el siguiente reporte.
  final PendingRest? pendingRest;

  final ThemeMode themeMode;
  final bool hapticsEnabled;
  final String? displayName;
  final EnergyState? energyState;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? hapticsEnabled,
    String? displayName,
    EnergyState? energyState,
    String? lowEnergyAskedOn,
    PendingRest? pendingRest,
    String? lastRetentionOn,
    bool clearPendingRest = false,
    bool clearDisplayName = false,
    List<int>? leads,
    bool? markReminderOn,
    List<String>? forgotEvents,
    String? sleepNoticeDismissedOn,
    bool? importantNotices,
    bool? moodyIdeas,
    String? markReminderOffOn,
    Map<String, int>? durationReminders,
    List<String>? keptTimes,
    String? sleepingOn,
    String? awakeOn,
    bool? adviceFollowed,
    String? restedAt,
    double? restedEnergy,
  }) => AppSettings(
    restedAt: restedAt ?? this.restedAt,
    restedEnergy: restedEnergy ?? this.restedEnergy,
    sleepingOn: sleepingOn ?? this.sleepingOn,
    awakeOn: awakeOn ?? this.awakeOn,
    adviceFollowed: adviceFollowed ?? this.adviceFollowed,
    keptTimes: keptTimes ?? this.keptTimes,
    markReminderOffOn: markReminderOffOn ?? this.markReminderOffOn,
    durationReminders: durationReminders ?? this.durationReminders,
    importantNotices: importantNotices ?? this.importantNotices,
    moodyIdeas: moodyIdeas ?? this.moodyIdeas,
    leads: leads ?? this.leads,
    markReminderOn: markReminderOn ?? this.markReminderOn,
    forgotEvents: forgotEvents ?? this.forgotEvents,
    sleepNoticeDismissedOn: sleepNoticeDismissedOn ?? this.sleepNoticeDismissedOn,
    lowEnergyAskedOn: lowEnergyAskedOn ?? this.lowEnergyAskedOn,
    lastRetentionOn: lastRetentionOn ?? this.lastRetentionOn,
    pendingRest: clearPendingRest ? null : pendingRest ?? this.pendingRest,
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
    'lowEnergyAskedOn': lowEnergyAskedOn,
    'pendingRest': pendingRest?.toJson(),
    'lastRetentionOn': lastRetentionOn,
    'leads': leads,
    'markReminderOn': markReminderOn,
    'forgotEvents': forgotEvents,
    'sleepNoticeDismissedOn': sleepNoticeDismissedOn,
    'importantNotices': importantNotices,
    'moodyIdeas': moodyIdeas,
    'markReminderOffOn': markReminderOffOn,
    'durationReminders': durationReminders,
    'keptTimes': keptTimes,
    'sleepingOn': sleepingOn,
    'restedAt': restedAt,
    'restedEnergy': restedEnergy,
    'awakeOn': awakeOn,
    'adviceFollowed': adviceFollowed,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode: ThemeMode.values.firstWhere(
      (mode) => mode.name == json['themeMode'],
      orElse: () => ThemeMode.dark,
    ),
    hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
    displayName: json['displayName'] as String?,
    energyState: EnergyState.fromJson(json['energyState']),
    lowEnergyAskedOn: json['lowEnergyAskedOn'] as String?,
    pendingRest: PendingRest.fromJson(json['pendingRest']),
    lastRetentionOn: json['lastRetentionOn'] as String?,
    leads: [for (final v in (json['leads'] as List?) ?? const []) if (v is int) v],
    markReminderOn: json['markReminderOn'] as bool? ?? false,
    forgotEvents: [for (final v in (json['forgotEvents'] as List?) ?? const []) if (v is String) v],
    sleepNoticeDismissedOn: json['sleepNoticeDismissedOn'] as String?,
    importantNotices: json['importantNotices'] as bool? ?? true,
    moodyIdeas: json['moodyIdeas'] as bool? ?? true,
    restedAt: json['restedAt'] as String?,
    restedEnergy: (json['restedEnergy'] as num?)?.toDouble(),
    sleepingOn: json['sleepingOn'] as String?,
    awakeOn: json['awakeOn'] as String?,
    adviceFollowed: json['adviceFollowed'] as bool? ?? false,
    keptTimes: [for (final v in (json['keptTimes'] as List?) ?? const []) if (v is String) v],
    markReminderOffOn: json['markReminderOffOn'] as String?,
    durationReminders: {
      for (final MapEntry(:key, :value) in ((json['durationReminders'] as Map?) ?? const {}).entries)
        if (key is String && value is num) key: value.toInt(),
    },
  );
}

/// Descanso registrado que aún no se ha comparado con un reporte de energía.
class PendingRest {
  const PendingRest({
    required this.kind,
    required this.minutes,
    required this.energyBefore,
    required this.at,
  });

  final RestKind kind;
  final int minutes;
  final double energyBefore;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'minutes': minutes,
    'energyBefore': energyBefore,
    'at': at.toIso8601String(),
  };

  static PendingRest? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final at = DateTime.tryParse(json['at'] as String? ?? '');
    final minutes = json['minutes'];
    final before = json['energyBefore'];
    if (at == null || minutes is! num || before is! num) return null;
    for (final kind in RestKind.values) {
      if (kind.name == json['kind']) {
        return PendingRest(kind: kind, minutes: minutes.toInt(), energyBefore: before.toDouble(), at: at);
      }
    }
    return null;
  }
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
