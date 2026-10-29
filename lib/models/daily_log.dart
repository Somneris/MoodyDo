/// Registro de inicio del día: energía declarada y, opcionalmente, ánimo.
///
/// Hay como máximo un registro por día local (`dateKey`, `yyyy-MM-dd`), que
/// también es su identificador al sincronizar: así no se duplican registros
/// aunque la app se reinicie o se use en varios dispositivos.
///
/// El ánimo es un dato complementario autodeclarado: se guarda para el
/// historial y los reportes, pero NO modifica la puntuación de horarios, y
/// nunca se usa para hacer diagnósticos.
enum DailyMood { great, good, neutral, low, stressed }

class DailyLog {
  DailyLog({
    required this.dateKey,
    this.energy,
    this.mood,
    this.skipped = false,
    required this.updatedAt,
  }) : assert(energy == null || (energy >= 0 && energy <= 100));

  final String dateKey;

  /// Energía 0–100; `null` si el usuario omitió el registro.
  final double? energy;
  final DailyMood? mood;

  /// El usuario decidió omitir el registro de hoy (no se vuelve a preguntar).
  final bool skipped;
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
    DateTime? updatedAt,
    bool clearMood = false,
  }) => DailyLog(
    dateKey: dateKey,
    energy: energy ?? this.energy,
    mood: clearMood ? null : mood ?? this.mood,
    skipped: skipped ?? this.skipped,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    'dateKey': dateKey,
    'energy': energy,
    'mood': mood?.name,
    'skipped': skipped,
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
      updatedAt: updatedAt.toLocal(),
    );
  }
}
