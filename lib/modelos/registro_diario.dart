// Qué hace: Registro diario de energía y ánimo, con la fecha local como clave.
// Usado por: demostracion/escenario_de_dos_meses.dart,
//   demostracion/escenario_de_un_mes.dart,
//   demostracion/escenario_de_una_semana.dart, demostracion/modo_demostracion.dart,
//   estado/controlador_de_la_app.dart,
//   pantallas/moody/componentes/caritas_como_dormiste.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   servicios/guardar_registros_diarios.dart,
//   servicios/limpieza_de_lo_antiguo.dart, sincronizacion/sincronizar.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
enum DailyMood { great, good, neutral, low, stressed, tired }

class DailyLog {
  DailyLog({
    required this.dateKey,
    this.energy,
    this.mood,
    this.skipped = false,
    this.restMinutes = 0,
    required this.updatedAt,
  }) : assert(energy == null || (energy >= 0 && energy <= 100));

  final String dateKey;

  /// Energía 0–100; `null` si el usuario omitió el registro.
  final double? energy;
  final DailyMood? mood;

  /// El usuario decidió omitir el registro de hoy (no se vuelve a preguntar).
  final bool skipped;

  /// Minutos de descanso registrados ese día.
  final int restMinutes;
  final DateTime updatedAt;

  /// Clave del día local. Se calcula con la fecha local del dispositivo, de
  /// modo que reinicios o cambios de pantalla no generan otro registro.
  static String keyFor(DateTime localDate) =>
      '${localDate.year.toString().padLeft(4, '0')}-'
      '${localDate.month.toString().padLeft(2, '0')}-'
      '${localDate.day.toString().padLeft(2, '0')}';

  DateTime get date {
    final parts = dateKey.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  DailyLog copyWith({
    double? energy,
    DailyMood? mood,
    bool? skipped,
    int? restMinutes,
    DateTime? updatedAt,
    bool clearMood = false,
  }) => DailyLog(
    dateKey: dateKey,
    energy: energy ?? this.energy,
    mood: clearMood ? null : mood ?? this.mood,
    skipped: skipped ?? this.skipped,
    restMinutes: restMinutes ?? this.restMinutes,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    'dateKey': dateKey,
    'energy': energy,
    'mood': mood?.name,
    'skipped': skipped,
    'restMinutes': restMinutes,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  static DailyLog? fromJson(Object? json) {
    if (json is! Map) return null;
    final key = json['dateKey'];
    final updatedAt = DateTime.tryParse('${json['updatedAt']}');
    if (key is! String || updatedAt == null) return null;
    DailyMood? mood;
    for (final value in DailyMood.values) {
      if (value.name == json['mood']) mood = value;
    }
    return DailyLog(
      dateKey: key,
      energy: (json['energy'] as num?)?.toDouble(),
      mood: mood,
      skipped: json['skipped'] == true,
      restMinutes: (json['restMinutes'] as num?)?.toInt() ?? 0,
      updatedAt: updatedAt.toLocal(),
    );
  }
}
