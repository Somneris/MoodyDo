// Qué hace: Perfil del usuario: categorías, sueño, franjas productivas,
//   disponibilidad, rutinas, preferencias e historial de aprendizaje.
// Usado por: algoritmo/aprendizaje_por_franja.dart, algoritmo/conclusiones.dart,
//   algoritmo/curva_de_energia.dart, algoritmo/energia_estimada.dart,
//   algoritmo/espacios_libres.dart, algoritmo/explicar_recomendacion.dart,
//   algoritmo/indicadores_de_progreso.dart, algoritmo/lo_que_encontre.dart,
//   algoritmo/memoria_por_categoria.dart, algoritmo/motor_de_horarios.dart,
//   algoritmo/mover_actividades.dart, algoritmo/nota_de_un_horario.dart,
//   algoritmo/nota_por_pilares.dart, algoritmo/recomendar_al_planificar.dart,
//   algoritmo/recomendar_lugar.dart, algoritmo/reglas_por_pilares.dart,
//   comun/componentes/hoja_de_actividades.dart,
//   demostracion/cargar_datos_de_prueba.dart,
//   demostracion/escenario_de_dos_meses.dart,
//   demostracion/escenario_de_un_mes.dart,
//   demostracion/escenario_de_una_semana.dart, estado/controlador_de_la_app.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/listas/componentes/como_vas_en_categoria.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   servicios/guardar_perfil.dart, sincronizacion/sincronizar.dart,
//   sincronizacion/traer_datos_de_invitado.dart
// Depende de: modelos/categoria.dart, modelos/preferences, modelos/rutina.dart
import 'rutina.dart';
import 'categoria.dart';

enum UserContext { student, worker, studentAndWorker, other }

/// Franjas en las que el usuario suele sentirse más productivo. Es una
/// preferencia declarada y no equivale a su energía física.
enum ProductivePeriod {
  dawn(3, 6, 'De madrugada'),
  morning(6, 12, 'Durante la mañana'),
  afternoon(12, 19, 'Durante la tarde'),
  night(19, 24, 'Durante la noche'),
  lateNight(0, 3, 'Trasnochando');

  const ProductivePeriod(this.startHour, this.endHour, this.label);

  final int startHour;
  final int endHour;
  final String label;

  static ProductivePeriod ofHour(int hour) => values.firstWhere(
    (period) => hour >= period.startHour && hour < period.endHour,
    orElse: () => lateNight,
  );
}

/// Horarios habituales de descanso, como rangos en minutos del día. Sirven de
/// referencia para planificar; no son una medición ni un consejo médico.
class SleepWindow {
  const SleepWindow({
    required this.bedtimeEarliest,
    required this.bedtimeLatest,
    required this.wakeEarliest,
    required this.wakeLatest,
  });

  /// Rango en que se acuesta. Puede cruzar medianoche (23:00 a 02:00).
  final int bedtimeEarliest;
  final int bedtimeLatest;

  /// Rango en que se levanta.
  final int wakeEarliest;
  final int wakeLatest;

  static int _span(int from, int to) => (to - from) % (24 * 60);

  /// Horas de descanso posibles: de la combinación más corta a la más larga.
  double get minHours => _span(bedtimeLatest, wakeEarliest) / 60;
  double get maxHours => _span(bedtimeEarliest, wakeLatest) / 60;
  double get midHours => (minHours + maxHours) / 2;

  /// Hora habitual de levantarse: la mitad de su rango, en minutos del día.
  int get wakeMinute => (wakeEarliest + _span(wakeEarliest, wakeLatest) ~/ 2) % (24 * 60);

  /// Hora habitual de acostarse: la mitad de su rango, en minutos del día.
  int get bedMinute => (bedtimeEarliest + _span(bedtimeEarliest, bedtimeLatest) ~/ 2) % (24 * 60);

  /// El minuto del día cae en el horario habitual de sueño.
  bool sleepsAt(int minuteOfDay) {
    final bed = bedMinute;
    final wake = wakeMinute;
    final minute = minuteOfDay % (24 * 60);
    return bed <= wake ? minute >= bed && minute < wake : minute >= bed || minute < wake;
  }

  Map<String, Object?> toJson() => {
    'bedtimeEarliest': bedtimeEarliest,
    'bedtimeLatest': bedtimeLatest,
    'wakeEarliest': wakeEarliest,
    'wakeLatest': wakeLatest,
  };

  static SleepWindow? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final values = [
      json['bedtimeEarliest'],
      json['bedtimeLatest'],
      json['wakeEarliest'],
      json['wakeLatest'],
    ];
    if (values.any((value) => value is! num)) return null;
    return SleepWindow(
      bedtimeEarliest: (values[0] as num).toInt(),
      bedtimeLatest: (values[1] as num).toInt(),
      wakeEarliest: (values[2] as num).toInt(),
      wakeLatest: (values[3] as num).toInt(),
    );
  }
}

enum Weekday { monday, tuesday, wednesday, thursday, friday, saturday, sunday }

enum ProfileAdjustmentType {
  energyPattern,
  preferredTime,
  taskDuration,
  taskCompletion,
  taskDistribution,
}

class WeeklyTimeRange {
  WeeklyTimeRange({
    required Set<Weekday> weekdays,
    required this.startMinuteOfDay,
    required this.endMinuteOfDay,
  }) : weekdays = Set.unmodifiable(weekdays) {
    if (weekdays.isEmpty ||
        startMinuteOfDay < 0 ||
        startMinuteOfDay >= 1440 ||
        endMinuteOfDay <= startMinuteOfDay ||
        endMinuteOfDay > 1440) {
      throw ArgumentError('Invalid weekly time range.');
    }
  }

  final Set<Weekday> weekdays;
  final int startMinuteOfDay;
  final int endMinuteOfDay;

  Map<String, Object?> toJson() => {
    'weekdays': weekdays.map((day) => day.name).toList(),
    'startMinuteOfDay': startMinuteOfDay,
    'endMinuteOfDay': endMinuteOfDay,
  };

  factory WeeklyTimeRange.fromJson(Map<String, dynamic> json) {
    final weekdays = _enumValues(Weekday.values, json['weekdays']);
    return WeeklyTimeRange(
      weekdays: weekdays,
      startMinuteOfDay: (json['startMinuteOfDay'] as num).toInt(),
      endMinuteOfDay: (json['endMinuteOfDay'] as num).toInt(),
    );
  }
}

class FixedRoutine {
  FixedRoutine({required this.name, required this.timeRange, this.icon});

  /// El icono elegido; sin él, sale del nombre.
  final String? icon;
  final String name;
  final WeeklyTimeRange timeRange;

  Map<String, Object?> toJson() => {
    'name': name,
    'timeRange': timeRange.toJson(),
    if (icon != null) 'icon': icon,
  };

  factory FixedRoutine.fromJson(Map<String, dynamic> json) => FixedRoutine(
    name: json['name'] as String? ?? '',
    icon: json['icon'] as String?,
    timeRange: WeeklyTimeRange.fromJson(
      json['timeRange'] as Map<String, dynamic>,
    ),
  );
}

class TaskDistributionPreferences {
  const TaskDistributionPreferences({
    this.spreadTasksAcrossDay,
    this.groupSimilarTasks,
    this.alternateHighAndLowEffort,
    this.preferredBreakMinutes,
    this.maximumConsecutiveHighEffortTasks,
  }) : assert(preferredBreakMinutes == null || preferredBreakMinutes >= 0),
       assert(
         maximumConsecutiveHighEffortTasks == null ||
             maximumConsecutiveHighEffortTasks > 0,
       );

  final bool? spreadTasksAcrossDay;
  final bool? groupSimilarTasks;
  final bool? alternateHighAndLowEffort;
  final int? preferredBreakMinutes;
  final int? maximumConsecutiveHighEffortTasks;

  Map<String, Object?> toJson() => {
    'spreadTasksAcrossDay': spreadTasksAcrossDay,
    'groupSimilarTasks': groupSimilarTasks,
    'alternateHighAndLowEffort': alternateHighAndLowEffort,
    'preferredBreakMinutes': preferredBreakMinutes,
    'maximumConsecutiveHighEffortTasks': maximumConsecutiveHighEffortTasks,
  };

  factory TaskDistributionPreferences.fromJson(Map<String, dynamic> json) =>
      TaskDistributionPreferences(
        spreadTasksAcrossDay: json['spreadTasksAcrossDay'] as bool?,
        groupSimilarTasks: json['groupSimilarTasks'] as bool?,
        alternateHighAndLowEffort: json['alternateHighAndLowEffort'] as bool?,
        preferredBreakMinutes: (json['preferredBreakMinutes'] as num?)?.toInt(),
        maximumConsecutiveHighEffortTasks:
            (json['maximumConsecutiveHighEffortTasks'] as num?)?.toInt(),
      );
}

class HourlyEnergyPattern {
  const HourlyEnergyPattern({
    this.weekday,
    required this.hourOfDay,
    required this.averageEnergy,
    required this.sampleCount,
    required this.updatedAt,
  }) : assert(hourOfDay >= 0 && hourOfDay < 24),
       assert(averageEnergy >= 0 && averageEnergy <= 1),
       assert(sampleCount >= 0);

  final Weekday? weekday;
  final int hourOfDay;
  final double averageEnergy;
  final int sampleCount;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'weekday': weekday?.name,
    'hourOfDay': hourOfDay,
    'averageEnergy': averageEnergy,
    'sampleCount': sampleCount,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory HourlyEnergyPattern.fromJson(Map<String, dynamic> json) =>
      HourlyEnergyPattern(
        weekday: _enumValue(Weekday.values, json['weekday']),
        hourOfDay: (json['hourOfDay'] as num).toInt(),
        averageEnergy: (json['averageEnergy'] as num).toDouble(),
        sampleCount: (json['sampleCount'] as num).toInt(),
        updatedAt: _dateTime(json['updatedAt']),
      );
}

class TaskTimeCompatibility {
  const TaskTimeCompatibility({
    required this.taskCategory,
    required this.hourOfDay,
    required this.compatibility,
    required this.sampleCount,
    required this.updatedAt,
  }) : assert(hourOfDay >= 0 && hourOfDay < 24),
       assert(compatibility >= 0 && compatibility <= 1),
       assert(sampleCount >= 0);

  final String taskCategory;
  final int hourOfDay;
  final double compatibility;
  final int sampleCount;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'taskCategory': taskCategory,
    'hourOfDay': hourOfDay,
    'compatibility': compatibility,
    'sampleCount': sampleCount,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory TaskTimeCompatibility.fromJson(Map<String, dynamic> json) =>
      TaskTimeCompatibility(
        taskCategory: json['taskCategory'] as String? ?? '',
        hourOfDay: (json['hourOfDay'] as num).toInt(),
        compatibility: (json['compatibility'] as num).toDouble(),
        sampleCount: (json['sampleCount'] as num).toInt(),
        updatedAt: _dateTime(json['updatedAt']),
      );
}

class TaskDurationHistory {
  const TaskDurationHistory({
    required this.taskCategory,
    required this.averageEstimatedMinutes,
    required this.averageActualMinutes,
    required this.sampleCount,
    required this.updatedAt,
  }) : assert(averageEstimatedMinutes >= 0),
       assert(averageActualMinutes >= 0),
       assert(sampleCount >= 0);

  final String taskCategory;
  final double averageEstimatedMinutes;
  final double averageActualMinutes;
  final int sampleCount;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'taskCategory': taskCategory,
    'averageEstimatedMinutes': averageEstimatedMinutes,
    'averageActualMinutes': averageActualMinutes,
    'sampleCount': sampleCount,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory TaskDurationHistory.fromJson(Map<String, dynamic> json) =>
      TaskDurationHistory(
        taskCategory: json['taskCategory'] as String? ?? '',
        averageEstimatedMinutes: (json['averageEstimatedMinutes'] as num)
            .toDouble(),
        averageActualMinutes: (json['averageActualMinutes'] as num).toDouble(),
        sampleCount: (json['sampleCount'] as num).toInt(),
        updatedAt: _dateTime(json['updatedAt']),
      );
}

class CompletionBehaviorHistory {
  const CompletionBehaviorHistory({
    required this.completedTaskCount,
    required this.incompleteTaskCount,
    required this.updatedAt,
  }) : assert(completedTaskCount >= 0),
       assert(incompleteTaskCount >= 0);

  final int completedTaskCount;
  final int incompleteTaskCount;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'completedTaskCount': completedTaskCount,
    'incompleteTaskCount': incompleteTaskCount,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory CompletionBehaviorHistory.fromJson(Map<String, dynamic> json) =>
      CompletionBehaviorHistory(
        completedTaskCount: (json['completedTaskCount'] as num).toInt(),
        incompleteTaskCount: (json['incompleteTaskCount'] as num).toInt(),
        updatedAt: _dateTime(json['updatedAt']),
      );
}

class ProfileFeedbackAdjustment {
  const ProfileFeedbackAdjustment({
    required this.type,
    required this.target,
    required this.adjustment,
    required this.sampleCount,
    required this.updatedAt,
  }) : assert(sampleCount >= 0);

  final ProfileAdjustmentType type;
  final String target;
  final double adjustment;
  final int sampleCount;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
    'type': type.name,
    'target': target,
    'adjustment': adjustment,
    'sampleCount': sampleCount,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory ProfileFeedbackAdjustment.fromJson(Map<String, dynamic> json) =>
      ProfileFeedbackAdjustment(
        type:
            _enumValue(ProfileAdjustmentType.values, json['type']) ??
            ProfileAdjustmentType.taskDistribution,
        target: json['target'] as String? ?? '',
        adjustment: (json['adjustment'] as num).toDouble(),
        sampleCount: (json['sampleCount'] as num).toInt(),
        updatedAt: _dateTime(json['updatedAt']),
      );
}

/// Actividad recordada después de borrarse o de agendarse fuera de horario. Solo
/// lo necesario para mostrarla y justificar las estadísticas.
class ActivityRecord {
  const ActivityRecord({
    required this.title,
    required this.at,
    this.category,
    this.scheduledAt,
    this.isEvent = false,
    this.reason,
  });

  final String title;
  final String? category;

  /// Cuándo ocurrió: el borrado o la confirmación fuera de horario.
  final DateTime at;

  /// Horario que tenía la actividad.
  final DateTime? scheduledAt;
  final bool isEvent;

  /// `sleep` o `routine` para las agendadas fuera de horario.
  final String? reason;

  Map<String, Object?> toJson() => {
    'title': title,
    'category': category,
    'at': at.toUtc().toIso8601String(),
    'scheduledAt': scheduledAt?.toUtc().toIso8601String(),
    'isEvent': isEvent,
    'reason': reason,
  };

  static ActivityRecord? fromJson(Map<String, dynamic> json) {
    final at = DateTime.tryParse(json['at'] as String? ?? '');
    if (at == null) return null;
    final scheduled = DateTime.tryParse(json['scheduledAt'] as String? ?? '');
    return ActivityRecord(
      title: json['title'] as String? ?? '',
      category: json['category'] as String?,
      at: at.toLocal(),
      scheduledAt: scheduled?.toLocal(),
      isEvent: json['isEvent'] as bool? ?? false,
      reason: json['reason'] as String?,
    );
  }
}

class UserProfileHistory {
  /// Registros que se conservan de actividades borradas o fuera de horario.
  static const maxRecords = 60;

  UserProfileHistory({
    List<HourlyEnergyPattern> hourlyEnergyPatterns = const [],
    List<TaskTimeCompatibility> taskTimeCompatibility = const [],
    List<TaskDurationHistory> durationHistory = const [],
    this.completionBehavior,
    List<ProfileFeedbackAdjustment> feedbackAdjustments = const [],
    List<String> processedFeedbackIds = const [],
    List<CategoryStats> categoryStats = const [],
    List<RestStats> restStats = const [],
    this.preferenceChanges = 0,
    List<String> archivedActiveDays = const [],
    this.archivedCompleted = 0,
    List<ActivityRecord> deletedLog = const [],
    List<ActivityRecord> outOfHoursLog = const [],
    Map<String, String> achievementsUnlocked = const {},
  }) : archivedActiveDays = List.unmodifiable(archivedActiveDays),
       deletedLog = List.unmodifiable(deletedLog),
       outOfHoursLog = List.unmodifiable(outOfHoursLog),
       achievementsUnlocked = Map.unmodifiable(achievementsUnlocked),
       categoryStats = List.unmodifiable(categoryStats),
       restStats = List.unmodifiable(restStats),
       hourlyEnergyPatterns = List.unmodifiable(hourlyEnergyPatterns),
       taskTimeCompatibility = List.unmodifiable(taskTimeCompatibility),
       durationHistory = List.unmodifiable(durationHistory),
       feedbackAdjustments = List.unmodifiable(feedbackAdjustments),
       processedFeedbackIds = List.unmodifiable(processedFeedbackIds);

  final List<HourlyEnergyPattern> hourlyEnergyPatterns;
  final List<TaskTimeCompatibility> taskTimeCompatibility;
  final List<TaskDurationHistory> durationHistory;
  final CompletionBehaviorHistory? completionBehavior;
  final List<ProfileFeedbackAdjustment> feedbackAdjustments;
    final List<String> processedFeedbackIds;

  /// Memoria por categoría y por tipo de descanso (ver `models/category.dart`).
  final List<CategoryStats> categoryStats;
  final List<RestStats> restStats;

  /// Veces que el usuario cambió sus preferencias de planificación.
  final int preferenceChanges;

  /// Días con actividad y completadas de registros ya borrados, para que la
  /// racha no los pierda al aplicar la retención.
  final List<String> archivedActiveDays;
  final int archivedCompleted;

  /// Actividades eliminadas por el usuario (las más recientes al final).
  final List<ActivityRecord> deletedLog;

  /// Actividades que el usuario agendó en su horario de sueño o en una rutina.
  final List<ActivityRecord> outOfHoursLog;

  /// Logros desbloqueados: id y día (`AAAA-MM-DD`). No se pierden con la retención.
  final Map<String, String> achievementsUnlocked;

    UserProfileHistory copyWith({
    List<HourlyEnergyPattern>? hourlyEnergyPatterns,
    List<TaskTimeCompatibility>? taskTimeCompatibility,
    List<TaskDurationHistory>? durationHistory,
    CompletionBehaviorHistory? completionBehavior,
    List<ProfileFeedbackAdjustment>? feedbackAdjustments,
    List<String>? processedFeedbackIds,
    List<CategoryStats>? categoryStats,
    List<RestStats>? restStats,
    int? preferenceChanges,
    List<String>? archivedActiveDays,
    int? archivedCompleted,
    List<ActivityRecord>? deletedLog,
    List<ActivityRecord>? outOfHoursLog,
    Map<String, String>? achievementsUnlocked,
    }) =>
      UserProfileHistory(
      hourlyEnergyPatterns:
        hourlyEnergyPatterns ?? this.hourlyEnergyPatterns,
      taskTimeCompatibility:
        taskTimeCompatibility ?? this.taskTimeCompatibility,
      durationHistory: durationHistory ?? this.durationHistory,
      completionBehavior: completionBehavior ?? this.completionBehavior,
      feedbackAdjustments:
        feedbackAdjustments ?? this.feedbackAdjustments,
      processedFeedbackIds:
        processedFeedbackIds ?? this.processedFeedbackIds,
      categoryStats: categoryStats ?? this.categoryStats,
      restStats: restStats ?? this.restStats,
      preferenceChanges: preferenceChanges ?? this.preferenceChanges,
      archivedActiveDays: archivedActiveDays ?? this.archivedActiveDays,
      archivedCompleted: archivedCompleted ?? this.archivedCompleted,
      deletedLog: deletedLog ?? this.deletedLog,
      outOfHoursLog: outOfHoursLog ?? this.outOfHoursLog,
      achievementsUnlocked: achievementsUnlocked ?? this.achievementsUnlocked,
      );

  /// Añade un registro conservando solo los más recientes.
  static List<ActivityRecord> append(List<ActivityRecord> list, ActivityRecord record) {
    final next = [...list, record];
    return next.length <= maxRecords ? next : next.sublist(next.length - maxRecords);
  }

  Map<String, Object?> toJson() => {
    'hourlyEnergyPatterns': hourlyEnergyPatterns
        .map((pattern) => pattern.toJson())
        .toList(),
    'taskTimeCompatibility': taskTimeCompatibility
        .map((entry) => entry.toJson())
        .toList(),
    'durationHistory': durationHistory.map((entry) => entry.toJson()).toList(),
    'completionBehavior': completionBehavior?.toJson(),
    'feedbackAdjustments': feedbackAdjustments
        .map((entry) => entry.toJson())
        .toList(),
    'processedFeedbackIds': processedFeedbackIds,
    'categoryStats': categoryStats.map((entry) => entry.toJson()).toList(),
    'restStats': restStats.map((entry) => entry.toJson()).toList(),
    'preferenceChanges': preferenceChanges,
    'archivedActiveDays': archivedActiveDays,
    'archivedCompleted': archivedCompleted,
    'deletedLog': deletedLog.map((entry) => entry.toJson()).toList(),
    'outOfHoursLog': outOfHoursLog.map((entry) => entry.toJson()).toList(),
    'achievementsUnlocked': achievementsUnlocked,
  };

  factory UserProfileHistory.fromJson(Map<String, dynamic> json) =>
      UserProfileHistory(
        hourlyEnergyPatterns: _objectList(
          json['hourlyEnergyPatterns'],
        ).map(HourlyEnergyPattern.fromJson).toList(),
        taskTimeCompatibility: _objectList(
          json['taskTimeCompatibility'],
        ).map(TaskTimeCompatibility.fromJson).toList(),
        durationHistory: _objectList(
          json['durationHistory'],
        ).map(TaskDurationHistory.fromJson).toList(),
        completionBehavior: json['completionBehavior'] is Map<String, dynamic>
            ? CompletionBehaviorHistory.fromJson(
                json['completionBehavior'] as Map<String, dynamic>,
              )
            : null,
        feedbackAdjustments: _objectList(
          json['feedbackAdjustments'],
        ).map(ProfileFeedbackAdjustment.fromJson).toList(),
        processedFeedbackIds: json['processedFeedbackIds'] is List
            ? (json['processedFeedbackIds'] as List).whereType<String>().toList()
            : const [],
        categoryStats: _objectList(
          json['categoryStats'],
        ).map(CategoryStats.fromJson).toList(),
        restStats: _objectList(
          json['restStats'],
        ).map(RestStats.fromJson).whereType<RestStats>().toList(),
        preferenceChanges: (json['preferenceChanges'] as num?)?.toInt() ?? 0,
        archivedActiveDays: json['archivedActiveDays'] is List
            ? (json['archivedActiveDays'] as List).whereType<String>().toList()
            : const [],
        archivedCompleted: (json['archivedCompleted'] as num?)?.toInt() ?? 0,
        deletedLog: _objectList(json['deletedLog']).map(ActivityRecord.fromJson).whereType<ActivityRecord>().toList(),
        outOfHoursLog: _objectList(json['outOfHoursLog']).map(ActivityRecord.fromJson).whereType<ActivityRecord>().toList(),
        achievementsUnlocked: json['achievementsUnlocked'] is Map
            ? {
                for (final entry in (json['achievementsUnlocked'] as Map).entries)
                  if (entry.value is String) '${entry.key}': entry.value as String,
              }
            : const {},
      );
}

class UserProfile {
  UserProfile({
    this.context,
    this.otherContextDescription,
    List<WeeklyTimeRange> usualAvailability = const [],
    List<WeeklyTimeRange> preferredTimeRanges = const [],
    List<WeeklyTimeRange> avoidedTimeRanges = const [],
    List<WeeklyTimeRange> perceivedHighEnergyPeriods = const [],
    List<WeeklyTimeRange> perceivedLowEnergyPeriods = const [],
    List<FixedRoutine> fixedRoutines = const [],
    List<Routine> routines = const [],
    this.taskDistributionPreferences = const TaskDistributionPreferences(),
    UserProfileHistory? history,
    this.displayName,
    this.preferredFocusMinutes,
    this.onboardingCompletedAt,
    Map<String, String> questionnaire = const {},
    List<CategoryPreference> categories = const [],
    this.sleepWindow,
    Set<ProductivePeriod> productivePeriods = const {},
    this.preferences = const {},
    this.graceMinutes = defaultGraceMinutes,
    this.defaultMarginMinutes = initialMarginMinutes,
  }) : categories = List.unmodifiable(categories),
       productivePeriods = Set.unmodifiable(productivePeriods),
       questionnaire = Map.unmodifiable(questionnaire),
       usualAvailability = List.unmodifiable(usualAvailability),
       preferredTimeRanges = List.unmodifiable(preferredTimeRanges),
       avoidedTimeRanges = List.unmodifiable(avoidedTimeRanges),
       perceivedHighEnergyPeriods = List.unmodifiable(
         perceivedHighEnergyPeriods,
       ),
       perceivedLowEnergyPeriods = List.unmodifiable(perceivedLowEnergyPeriods),
       fixedRoutines = List.unmodifiable(fixedRoutines),
       routines = List.unmodifiable(routines),
       history = history ?? UserProfileHistory();

  final UserContext? context;
  final String? otherContextDescription;
  final List<WeeklyTimeRange> usualAvailability;
  final List<WeeklyTimeRange> preferredTimeRanges;
  final List<WeeklyTimeRange> avoidedTimeRanges;
  final List<WeeklyTimeRange> perceivedHighEnergyPeriods;
  final List<WeeklyTimeRange> perceivedLowEnergyPeriods;
  /// Las de versiones anteriores: al cargar pasan a [routines].
  final List<FixedRoutine> fixedRoutines;

  /// Tareas y eventos que se repiten.
  final List<Routine> routines;
  final TaskDistributionPreferences taskDistributionPreferences;
  final UserProfileHistory history;

  /// Nombre visible (se pide al registrarse; se sincroniza con la cuenta).
  final String? displayName;

  /// Duración habitual de concentración declarada en el cuestionario. Se
  /// ofrece como estimación sugerida cuando una tarea no tiene duración.
  final int? preferredFocusMinutes;

  /// Momento en que se completó el cuestionario inicial.
  final DateTime? onboardingCompletedAt;

  /// Respuestas del cuestionario (clave de pregunta → opción elegida), para
  /// revisarlas en Perfil.
  final Map<String, String> questionnaire;

  /// Apariencia, formato de hora, sonidos y vibración: van con la cuenta.
  final Map<String, String> preferences;

  /// Margen de cortesía antes de tratar una actividad como vencida.
  static const defaultGraceMinutes = 60;

  /// Margen inicial entre actividades mientras no hay historial suficiente.
  static const initialMarginMinutes = 10;

  /// Máximo de franjas productivas que se pueden declarar.
  static const maxProductivePeriods = 3;

  /// Categorías y su porcentaje deseado (ver `algorithm/category_rules.dart`).
  final List<CategoryPreference> categories;

  final SleepWindow? sleepWindow;
  final Set<ProductivePeriod> productivePeriods;
  final int graceMinutes;
  final int defaultMarginMinutes;

  /// Perfil creado antes de existir las categorías y el sueño: debe responder
  /// las preguntas nuevas. Su historial no se toca.
  bool get needsPlanningPreferences =>
      hasCompletedOnboarding && categories.isEmpty;

  bool get hasCompletedOnboarding => onboardingCompletedAt != null;

  /// Horario sin sueño cuando no se conoce el del usuario.
  static const defaultAwakeStart = 7 * 60;
  static const defaultAwakeEnd = 22 * 60;

  /// Horas en las que se puede recomendar: las que pasa despierto, todos los
  /// días. Las rutinas y la agenda se restan después. Un perfil antiguo sin
  /// sueño conserva la disponibilidad que configuró.
  List<WeeklyTimeRange> get planningAvailability {
    final sleep = sleepWindow;
    if (sleep == null) {
      if (usualAvailability.isNotEmpty) return usualAvailability;
      return [
        WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: defaultAwakeStart, endMinuteOfDay: defaultAwakeEnd),
      ];
    }
    final wake = sleep.wakeMinute;
    final bed = sleep.bedMinute;
    // Acostarse después de medianoche: el día disponible termina a las 24:00.
    final end = bed > wake ? bed : 24 * 60;
    if (end - wake < 60) {
      return [
        WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: defaultAwakeStart, endMinuteOfDay: defaultAwakeEnd),
      ];
    }
    return [WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: wake, endMinuteOfDay: end)];
  }

  /// El momento cae en su horario de sueño (solo si lo conocemos).
  bool sleepsAt(DateTime moment) => sleepWindow?.sleepsAt(moment.hour * 60 + moment.minute) ?? false;

  UserProfile copyWith({
    UserContext? context,
    String? otherContextDescription,
    List<WeeklyTimeRange>? usualAvailability,
    List<WeeklyTimeRange>? preferredTimeRanges,
    List<WeeklyTimeRange>? avoidedTimeRanges,
    List<WeeklyTimeRange>? perceivedHighEnergyPeriods,
    List<WeeklyTimeRange>? perceivedLowEnergyPeriods,
    List<FixedRoutine>? fixedRoutines,
    List<Routine>? routines,
    TaskDistributionPreferences? taskDistributionPreferences,
    UserProfileHistory? history,
    String? displayName,
    bool clearDisplayName = false,
    int? preferredFocusMinutes,
    DateTime? onboardingCompletedAt,
    Map<String, String>? questionnaire,
    Map<String, String>? preferences,
    List<CategoryPreference>? categories,
    SleepWindow? sleepWindow,
    Set<ProductivePeriod>? productivePeriods,
    int? graceMinutes,
    int? defaultMarginMinutes,
    bool clearContext = false,
    bool clearOtherContextDescription = false,
  }) => UserProfile(
    context: clearContext ? null : context ?? this.context,
    otherContextDescription: clearOtherContextDescription
        ? null
        : otherContextDescription ?? this.otherContextDescription,
    usualAvailability: usualAvailability ?? this.usualAvailability,
    preferredTimeRanges: preferredTimeRanges ?? this.preferredTimeRanges,
    avoidedTimeRanges: avoidedTimeRanges ?? this.avoidedTimeRanges,
    perceivedHighEnergyPeriods:
        perceivedHighEnergyPeriods ?? this.perceivedHighEnergyPeriods,
    perceivedLowEnergyPeriods:
        perceivedLowEnergyPeriods ?? this.perceivedLowEnergyPeriods,
    fixedRoutines: fixedRoutines ?? this.fixedRoutines,
    routines: routines ?? this.routines,
    taskDistributionPreferences:
        taskDistributionPreferences ?? this.taskDistributionPreferences,
    history: history ?? this.history,
    displayName: clearDisplayName ? null : displayName ?? this.displayName,
    preferredFocusMinutes: preferredFocusMinutes ?? this.preferredFocusMinutes,
    onboardingCompletedAt: onboardingCompletedAt ?? this.onboardingCompletedAt,
    questionnaire: questionnaire ?? this.questionnaire,
    preferences: preferences ?? this.preferences,
    categories: categories ?? this.categories,
    sleepWindow: sleepWindow ?? this.sleepWindow,
    productivePeriods: productivePeriods ?? this.productivePeriods,
    graceMinutes: graceMinutes ?? this.graceMinutes,
    defaultMarginMinutes: defaultMarginMinutes ?? this.defaultMarginMinutes,
  );

  Map<String, Object?> toJson() => {
    'context': context?.name,
    'otherContextDescription': otherContextDescription,
    'usualAvailability': usualAvailability
        .map((range) => range.toJson())
        .toList(),
    'preferredTimeRanges': preferredTimeRanges
        .map((range) => range.toJson())
        .toList(),
    'avoidedTimeRanges': avoidedTimeRanges
        .map((range) => range.toJson())
        .toList(),
    'perceivedHighEnergyPeriods': perceivedHighEnergyPeriods
        .map((range) => range.toJson())
        .toList(),
    'perceivedLowEnergyPeriods': perceivedLowEnergyPeriods
        .map((range) => range.toJson())
        .toList(),
    'fixedRoutines': fixedRoutines.map((routine) => routine.toJson()).toList(),
    'routines': routines.map((routine) => routine.toJson()).toList(),
    'taskDistributionPreferences': taskDistributionPreferences.toJson(),
    'history': history.toJson(),
    'displayName': displayName,
    'preferredFocusMinutes': preferredFocusMinutes,
    'onboardingCompletedAt': onboardingCompletedAt?.toIso8601String(),
    'questionnaire': questionnaire,
    'categories': categories.map((category) => category.toJson()).toList(),
    'sleepWindow': sleepWindow?.toJson(),
    'productivePeriods': productivePeriods.map((period) => period.name).toList(),
    if (preferences.isNotEmpty) 'preferences': preferences,
    'graceMinutes': graceMinutes,
    'defaultMarginMinutes': defaultMarginMinutes,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    context: _enumValue(UserContext.values, json['context']),
    otherContextDescription: json['otherContextDescription'] as String?,
    usualAvailability: _objectList(
      json['usualAvailability'],
    ).map(WeeklyTimeRange.fromJson).toList(),
    preferredTimeRanges: _objectList(
      json['preferredTimeRanges'],
    ).map(WeeklyTimeRange.fromJson).toList(),
    avoidedTimeRanges: _objectList(
      json['avoidedTimeRanges'],
    ).map(WeeklyTimeRange.fromJson).toList(),
    perceivedHighEnergyPeriods: _objectList(
      json['perceivedHighEnergyPeriods'],
    ).map(WeeklyTimeRange.fromJson).toList(),
    perceivedLowEnergyPeriods: _objectList(
      json['perceivedLowEnergyPeriods'],
    ).map(WeeklyTimeRange.fromJson).toList(),
    fixedRoutines: _objectList(
      json['fixedRoutines'],
    ).map(FixedRoutine.fromJson).toList(),
    routines: [for (final entry in _objectList(json['routines'])) ?Routine.fromJson(entry)],
    taskDistributionPreferences:
        json['taskDistributionPreferences'] is Map<String, dynamic>
        ? TaskDistributionPreferences.fromJson(
            json['taskDistributionPreferences'] as Map<String, dynamic>,
          )
        : const TaskDistributionPreferences(),
    history: json['history'] is Map<String, dynamic>
        ? UserProfileHistory.fromJson(json['history'] as Map<String, dynamic>)
        : null,
    displayName: json['displayName'] as String?,
    preferredFocusMinutes: (json['preferredFocusMinutes'] as num?)?.toInt(),
    onboardingCompletedAt: json['onboardingCompletedAt'] is String
        ? DateTime.tryParse(json['onboardingCompletedAt'] as String)
        : null,
    questionnaire: json['questionnaire'] is Map
        ? (json['questionnaire'] as Map).map(
            (key, value) => MapEntry('$key', '$value'),
          )
        : const {},
    categories: _objectList(
      json['categories'],
    ).map(CategoryPreference.fromJson).toList(),
    sleepWindow: SleepWindow.fromJson(json['sleepWindow']),
    productivePeriods: _enumValues(
      ProductivePeriod.values,
      // Las franjas de antes pasan a la que hoy las contiene.
      json['productivePeriods'] is List
          ? [for (final name in json['productivePeriods'] as List) switch (name) { 'earlyMorning' => 'morning', 'afterNoon' => 'afternoon', _ => name }]
          : json['productivePeriods'],
    ),
    preferences: json['preferences'] is Map ? {for (final e in (json['preferences'] as Map).entries) '${e.key}': '${e.value}'} : const {},
    graceMinutes: (json['graceMinutes'] as num?)?.toInt() ?? defaultGraceMinutes,
    defaultMarginMinutes:
        (json['defaultMarginMinutes'] as num?)?.toInt() ?? initialMarginMinutes,
  );
}

DateTime _dateTime(Object? value) {
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw const FormatException('Invalid date in user profile.');
}

List<Map<String, dynamic>> _objectList(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map<String, dynamic>>().toList();
}

Set<T> _enumValues<T extends Enum>(Iterable<T> values, Object? names) {
  if (names is! List) return {};
  return names.map((name) => _enumValue(values, name)).whereType<T>().toSet();
}

T? _enumValue<T extends Enum>(Iterable<T> values, Object? name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
