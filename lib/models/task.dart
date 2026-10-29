/// Tipo de actividad.
///
/// - Una **tarea** puede existir sin fecha, sin hora, sin duración y sin fecha
///   límite; se programa cuando el usuario lo decide (manualmente o con el
///   algoritmo). La fecha límite no implica un horario programado.
/// - Un **evento** ocurre en una fecha y hora concretas: ambas son
///   obligatorias y el evento se respeta como restricción al planificar.
enum TaskType { task, event }

/// Ánimo asociado a la tarea en la entrada/UI; no es el feedback energético
/// que se registra después de completarla.
enum Mood { happy, neutral, fun, tired, stressed }

enum TaskEnergyFeedback { good, normal, tired, bad }

enum TaskSchedulingFlexibility { fixed, reprogrammable }

enum TaskAttemptOutcome { completed, postponed, interrupted }

class Task {
  final String? id;

  final String title;

  final String? description;

  final TaskType type;

  /// Fecha asignada actualmente, no una recomendación calculada aquí.
  final DateTime? scheduledDate;

  /// Hora asignada actualmente, en formato 0-23.
  final int? scheduledHour;

  /// Minuto de la hora asignada, en formato 0-59.
  final int? scheduledMinute;

  /// Fecha límite de una tarea (no es el horario programado). Los eventos no
  /// la usan: ocurren en su fecha y hora.
  final DateTime? deadline;

  /// Fecha/hora deseada por el usuario; no equivale al horario confirmado.
  final DateTime? preferredStartAt;

  /// Los registros antiguos se consideran fijos para evitar desplazarlos.
  final TaskSchedulingFlexibility schedulingFlexibility;

  /// Prioridad de entrada existente: 1 baja, 2 media, 3 alta.
  final int? importance;

  /// Complejidad/demanda estimada; su conversión a energía pertenece a otra pieza.
  final int? complexity;

  /// Satisfacción esperada al completar la tarea, independiente de [mood].
  final int? satisfaction;

  final Mood? mood;

  /// Duración estimada en minutos. `null` significa "desconocida": la tarea
  /// puede existir así, pero el algoritmo pide una estimación antes de
  /// proponer horarios.
  final int? durationMinutes;

  final String? category; // "Personal", "Trabajo", etc.

  /// Origen de la tarea: false si la creó el usuario, true si la generó el algoritmo.
  final bool generatedByAlgorithm;

  final String? aiReason; // explicación tipo "La IA la priorizó porque..."

  /// Resultado de ejecución; [completedAt] y [energyFeedback] guardan sus detalles.
  final bool isCompleted;

  final DateTime? completedAt;

  final TaskEnergyFeedback? energyFeedback;

  /// Duración real indicada por el usuario después del intento.
  final int? actualDurationMinutes;

  /// Satisfacción reportada después de completar, separada de la esperada.
  final int? actualSatisfaction;

  /// Energía estimada/reportada justo antes y después de la tarea.
  final double? energyBeforeTask;
  final double? energyAfterTask;
  final double? observedEnergyCost;

  /// Último resultado de ejecución y clave idempotente de su feedback.
  final TaskAttemptOutcome? lastAttemptOutcome;
  final String? feedbackEventId;

  /// Última modificación local; la sincronización resuelve conflictos con
  /// "la escritura más reciente gana" comparando este valor.
  final DateTime? updatedAt;

  Task({
    required this.id,
    required this.title,
    this.description,
    this.type = TaskType.task,
    this.scheduledDate,
    this.scheduledHour,
    this.scheduledMinute,
    this.deadline,
    this.preferredStartAt,
    this.schedulingFlexibility = TaskSchedulingFlexibility.fixed,
    this.importance,
    this.complexity,
    this.satisfaction,
    this.mood,
    this.durationMinutes,
    this.category,
    this.generatedByAlgorithm = false,
    this.aiReason,
    this.isCompleted = false,
    this.completedAt,
    this.energyFeedback,
    this.actualDurationMinutes,
    this.actualSatisfaction,
    this.energyBeforeTask,
    this.energyAfterTask,
    this.observedEnergyCost,
    this.lastAttemptOutcome,
    this.feedbackEventId,
    this.updatedAt,
  });

  Task copyWith({
    String? id,
    String? title,
    String? description,
    TaskType? type,
    DateTime? scheduledDate,
    int? scheduledHour,
    int? scheduledMinute,
    DateTime? deadline,
    DateTime? preferredStartAt,
    TaskSchedulingFlexibility? schedulingFlexibility,
    int? importance,
    int? complexity,
    int? satisfaction,
    Mood? mood,
    int? durationMinutes,
    String? category,
    bool? generatedByAlgorithm,
    String? aiReason,
    bool? isCompleted,
    DateTime? completedAt,
    TaskEnergyFeedback? energyFeedback,
    int? actualDurationMinutes,
    int? actualSatisfaction,
    double? energyBeforeTask,
    double? energyAfterTask,
    double? observedEnergyCost,
    TaskAttemptOutcome? lastAttemptOutcome,
    String? feedbackEventId,
    DateTime? updatedAt,
    bool clearScheduledDate = false,
    bool clearScheduledHour = false,
    bool clearScheduledMinute = false,
    bool clearPreferredStartAt = false,
    bool clearActualDurationMinutes = false,
    bool clearActualSatisfaction = false,
    bool clearEnergyBeforeTask = false,
    bool clearEnergyAfterTask = false,
    bool clearLastAttemptOutcome = false,
    bool clearFeedbackEventId = false,
    bool clearCompletedAt = false,
    bool clearEnergyFeedback = false,
    bool clearDeadline = false,
    bool clearAiReason = false,
    bool clearDescription = false,
    bool clearCategory = false,
    bool clearDurationMinutes = false,
    bool clearObservedEnergyCost = false,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: clearDescription ? null : description ?? this.description,
      type: type ?? this.type,
        scheduledDate: clearScheduledDate ? null : scheduledDate ?? this.scheduledDate,
        scheduledHour: clearScheduledHour ? null : scheduledHour ?? this.scheduledHour,
        scheduledMinute:
          clearScheduledMinute ? null : scheduledMinute ?? this.scheduledMinute,
      deadline: clearDeadline ? null : deadline ?? this.deadline,
        preferredStartAt: clearPreferredStartAt
          ? null
          : preferredStartAt ?? this.preferredStartAt,
        schedulingFlexibility:
          schedulingFlexibility ?? this.schedulingFlexibility,
      importance: importance ?? this.importance,
      complexity: complexity ?? this.complexity,
      satisfaction: satisfaction ?? this.satisfaction,
      mood: mood ?? this.mood,
      durationMinutes: clearDurationMinutes
          ? null
          : durationMinutes ?? this.durationMinutes,
      category: clearCategory ? null : category ?? this.category,
      generatedByAlgorithm: generatedByAlgorithm ?? this.generatedByAlgorithm,
      aiReason: clearAiReason ? null : aiReason ?? this.aiReason,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: clearCompletedAt ? null : completedAt ?? this.completedAt,
      energyFeedback: clearEnergyFeedback
          ? null
          : energyFeedback ?? this.energyFeedback,
        actualDurationMinutes: clearActualDurationMinutes
          ? null
          : actualDurationMinutes ?? this.actualDurationMinutes,
        actualSatisfaction: clearActualSatisfaction
          ? null
          : actualSatisfaction ?? this.actualSatisfaction,
        energyBeforeTask: clearEnergyBeforeTask
          ? null
          : energyBeforeTask ?? this.energyBeforeTask,
        energyAfterTask: clearEnergyAfterTask
          ? null
          : energyAfterTask ?? this.energyAfterTask,
        observedEnergyCost: clearObservedEnergyCost
          ? null
          : observedEnergyCost ?? this.observedEnergyCost,
        lastAttemptOutcome: clearLastAttemptOutcome
          ? null
          : lastAttemptOutcome ?? this.lastAttemptOutcome,
        feedbackEventId: clearFeedbackEventId
          ? null
          : feedbackEventId ?? this.feedbackEventId,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Inicio asignado si hay fecha y hora; `null` si la tarea no tiene horario.
  DateTime? get scheduledStart {
    final date = scheduledDate;
    final hour = scheduledHour;
    if (date == null || hour == null) return null;
    return DateTime(date.year, date.month, date.day, hour, scheduledMinute ?? 0);
  }

  /// Fin asignado; sin duración estimada se asume una hora, como en la vista.
  DateTime? get scheduledEnd =>
      scheduledStart?.add(Duration(minutes: durationMinutes ?? 60));

  bool get hasSchedule =>
      scheduledDate != null || scheduledHour != null || scheduledMinute != null;

  bool get isFixed => schedulingFlexibility == TaskSchedulingFlexibility.fixed;

  bool get isEvent => type == TaskType.event;

  bool get hasKnownDuration => durationMinutes != null && durationMinutes! > 0;

  /// Vencida: no completada y con la fecha límite (tareas) o el fin
  /// (eventos) ya pasados.
  bool isOverdueAt(DateTime now) {
    if (isCompleted) return false;
    final limit = isEvent ? scheduledEnd : deadline;
    return limit != null && limit.isBefore(now);
  }

  /// Valida las reglas del modelo. Devuelve un mensaje para el usuario o
  /// `null` si la tarea es válida.
  String? validate() {
    if (title.trim().isEmpty) return 'Escribe un título.';
    if (isEvent && (scheduledDate == null || scheduledHour == null)) {
      return 'Un evento necesita fecha y hora.';
    }
    if (scheduledHour != null && scheduledDate == null) {
      return 'Elige también la fecha de ese horario.';
    }
    if (durationMinutes != null && durationMinutes! <= 0) {
      return 'La duración debe ser mayor que cero.';
    }
    return null;
  }

  /// Copia sin horario asignado, usada para buscar un horario nuevo.
  Task withoutSchedule() => copyWith(
    clearScheduledDate: true,
    clearScheduledHour: true,
    clearScheduledMinute: true,
    clearPreferredStartAt: true,
  );

  /// Copia programada en [start].
  Task scheduledAt(DateTime start) => copyWith(
    scheduledDate: DateTime(start.year, start.month, start.day),
    scheduledHour: start.hour,
    scheduledMinute: start.minute,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'type': type.name,
    'scheduledDate': scheduledDate?.toIso8601String(),
    'scheduledHour': scheduledHour,
    'scheduledMinute': scheduledMinute,
    'deadline': deadline?.toIso8601String(),
    'preferredStartAt': preferredStartAt?.toIso8601String(),
    'schedulingFlexibility': schedulingFlexibility.name,
    'importance': importance,
    'complexity': complexity,
    'satisfaction': satisfaction,
    'mood': mood?.name,
    'durationMinutes': durationMinutes,
    'category': category,
    'generatedByAlgorithm': generatedByAlgorithm,
    'aiReason': aiReason,
    'status': isCompleted ? 'completed' : 'pending',
    'completedAt': completedAt?.toIso8601String(),
    'energyFeedback': energyFeedback?.name,
    'actualDurationMinutes': actualDurationMinutes,
    'actualSatisfaction': actualSatisfaction,
    'energyBeforeTask': energyBeforeTask,
    'energyAfterTask': energyAfterTask,
    'observedEnergyCost': observedEnergyCost,
    'lastAttemptOutcome': lastAttemptOutcome?.name,
    'feedbackEventId': feedbackEventId,
    'updatedAt': updatedAt?.toUtc().toIso8601String(),
  };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id: json['id'] as String?,
    title: json['title'] as String? ?? '',
    description: json['description'] as String?,
    type: _enumValue(TaskType.values, json['type']) ?? TaskType.task,
    scheduledDate: _dateTimeValue(json['scheduledDate']),
    scheduledHour: (json['scheduledHour'] as num?)?.toInt(),
    scheduledMinute: (json['scheduledMinute'] as num?)?.toInt(),
    deadline: _dateTimeValue(json['deadline']),
    preferredStartAt: _dateTimeValue(json['preferredStartAt']),
    schedulingFlexibility:
        _enumValue(
          TaskSchedulingFlexibility.values,
          json['schedulingFlexibility'],
        ) ??
        TaskSchedulingFlexibility.fixed,
    importance: (json['importance'] as num?)?.toInt(),
    complexity: (json['complexity'] as num?)?.toInt(),
    satisfaction: (json['satisfaction'] as num?)?.toInt(),
    mood: _enumValue(Mood.values, json['mood']),
    durationMinutes: (json['durationMinutes'] as num?)?.toInt(),
    category: json['category'] as String?,
    generatedByAlgorithm: json['generatedByAlgorithm'] as bool? ?? false,
    aiReason: json['aiReason'] as String?,
    isCompleted: json['status'] == 'completed' || json['isCompleted'] == true,
    completedAt: _dateTimeValue(json['completedAt']),
    energyFeedback: _enumValue(
      TaskEnergyFeedback.values,
      json['energyFeedback'],
    ),
    actualDurationMinutes: (json['actualDurationMinutes'] as num?)?.toInt(),
    actualSatisfaction: (json['actualSatisfaction'] as num?)?.toInt(),
    energyBeforeTask: (json['energyBeforeTask'] as num?)?.toDouble(),
    energyAfterTask: (json['energyAfterTask'] as num?)?.toDouble(),
    observedEnergyCost: (json['observedEnergyCost'] as num?)?.toDouble(),
    lastAttemptOutcome: _enumValue(
      TaskAttemptOutcome.values,
      json['lastAttemptOutcome'],
    ),
    feedbackEventId: json['feedbackEventId'] as String?,
    updatedAt: _dateTimeValue(json['updatedAt']),
  );

  static DateTime? _dateTimeValue(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  static T? _enumValue<T extends Enum>(Iterable<T> values, Object? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
