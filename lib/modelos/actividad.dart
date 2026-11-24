// Qué hace: Modelo de tareas, eventos y anotaciones: horario, fecha límite,
//   prioridad, estados de cumplimiento y su resultado real.
// Usado por: algoritmo/aprendizaje_por_franja.dart,
//   algoritmo/choques_de_rutinas.dart, algoritmo/curva_de_energia.dart,
//   algoritmo/energia_estimada.dart, algoritmo/espacios_libres.dart,
//   algoritmo/explicar_recomendacion.dart, algoritmo/gasto_de_energia.dart,
//   algoritmo/indicadores_de_progreso.dart, algoritmo/lo_que_encontre.dart,
//   algoritmo/memoria_por_categoria.dart, algoritmo/motor_de_horarios.dart,
//   algoritmo/mover_actividades.dart, algoritmo/nota_de_un_horario.dart,
//   algoritmo/nota_por_pilares.dart, algoritmo/racha_y_logros.dart,
//   algoritmo/recomendar_al_planificar.dart, algoritmo/recomendar_lugar.dart,
//   algoritmo/reglas_por_pilares.dart, comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/pagina_de_lista.dart,
//   comun/componentes/sesion_con_moody.dart,
//   comun/navegacion/destinos_de_animacion.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   demostracion/escenario_de_dos_meses.dart,
//   demostracion/escenario_de_un_mes.dart,
//   demostracion/escenario_de_una_semana.dart, estado/controlador_de_la_app.dart,
//   modelos/rutina.dart, pantallas/agenda/componentes/datos_de_actividad.dart,
//   pantallas/agenda/componentes/fila_de_actividad.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/completar/pantallas/preguntas_de_moody.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart,
//   servicios/guardar_actividades.dart, servicios/interprete_de_texto.dart,
//   servicios/limpieza_de_lo_antiguo.dart,
//   servicios/notificaciones_del_sistema.dart, sincronizacion/sincronizar.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: Formato compatible: los campos nuevos son opcionales y los datos antiguos
//   se siguen leyendo.
enum TaskType { task, event }

/// Ánimo asociado a la tarea en la entrada/UI; no es el feedback energético
/// que se registra después de completarla.
enum Mood { happy, neutral, fun, tired, stressed }

enum TaskEnergyFeedback { good, normal, tired, bad }

enum TaskSchedulingFlexibility { fixed, reprogrammable }

enum TaskAttemptOutcome { completed, postponed, interrupted }

/// Cierre de una actividad que no se completó. Se distingue de completarla: las
/// métricas tratan distinto no hacerla y que ya no sea necesaria.
enum TaskResolution { notDone, cancelled }

/// Estado de cumplimiento, derivado de los campos de la tarea.
enum TaskStatus { pending, scheduled, rescheduled, completed, notDone, cancelled }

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

  /// Anotación: se guarda sin planificar y el algoritmo no la tiene en cuenta
  /// hasta que el usuario la convierte en tarea.
  final bool isNote;

  /// Evento de todo el día: no usa hora de inicio ni de fin.
  final bool allDay;

  /// Cierre sin completar; `null` si la actividad sigue abierta o se completó.
  final TaskResolution? resolution;
  final DateTime? resolvedAt;

  /// Cuándo se confirmó la finalización. Puede ser posterior a [completedAt]
  /// si el usuario olvidó marcarla a tiempo.
  final DateTime? confirmedAt;

  /// Cambios de horario antes de considerarse incumplida.
  final int rescheduleCount;

  /// Veces que se volvió a ubicar después de vencer o de no realizarse.
  final int reagendaCount;

  /// El resultado ya se sumó a la memoria por categoría. Evita contarlo dos
  /// veces y permite borrar la tarea sin perder sus datos.
  final bool statsRecorded;

  /// Cuándo se creó. Las notas lo muestran; los datos antiguos no lo tienen.
  final DateTime? createdAt;

  /// Primer horario que se le asignó. Si cambia después, la tarea se muestra
  /// como reprogramada frente a este.
  final DateTime? originalScheduledStart;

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
    this.isNote = false,
    this.allDay = false,
    this.resolution,
    this.resolvedAt,
    this.confirmedAt,
    this.rescheduleCount = 0,
    this.reagendaCount = 0,
    this.statsRecorded = false,
    this.createdAt,
    this.originalScheduledStart,
    this.routineId,
  });

  /// La rutina de la que es una repetición; `null` si es suelta.
  final String? routineId;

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
    bool? isNote,
    bool? allDay,
    TaskResolution? resolution,
    DateTime? resolvedAt,
    DateTime? confirmedAt,
    int? rescheduleCount,
    int? reagendaCount,
    bool? statsRecorded,
    DateTime? createdAt,
    DateTime? originalScheduledStart,
    String? routineId,
    bool clearResolution = false,
    bool clearConfirmedAt = false,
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
      routineId: routineId ?? this.routineId,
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
      isNote: isNote ?? this.isNote,
      allDay: allDay ?? this.allDay,
      resolution: clearResolution ? null : resolution ?? this.resolution,
      resolvedAt: clearResolution ? null : resolvedAt ?? this.resolvedAt,
      confirmedAt: clearConfirmedAt ? null : confirmedAt ?? this.confirmedAt,
      rescheduleCount: rescheduleCount ?? this.rescheduleCount,
      reagendaCount: reagendaCount ?? this.reagendaCount,
      statsRecorded: statsRecorded ?? this.statsRecorded,
      createdAt: createdAt ?? this.createdAt,
      originalScheduledStart: originalScheduledStart ?? this.originalScheduledStart,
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

  /// Cerrada: completada, no realizada o cancelada. Ya no ocupa la agenda.
  bool get isClosed => isCompleted || resolution != null;

  /// Abierta y parte de la planificación (excluye las anotaciones).
  bool get isActive => !isClosed && !isNote;

  TaskStatus get status {
    if (isCompleted) return TaskStatus.completed;
    if (resolution == TaskResolution.notDone) return TaskStatus.notDone;
    if (resolution == TaskResolution.cancelled) return TaskStatus.cancelled;
    if (scheduledDate == null) return TaskStatus.pending;
    return rescheduleCount + reagendaCount > 0
        ? TaskStatus.rescheduled
        : TaskStatus.scheduled;
  }

  /// Vencida: abierta y con la fecha límite (tareas) o el fin (eventos) ya
  /// pasados. Las anotaciones nunca vencen.
  bool isOverdueAt(DateTime now) {
    if (!isActive) return false;
    final limit = isEvent ? scheduledEnd : deadline;
    return limit != null && limit.isBefore(now);
  }

  /// Valida las reglas del modelo. Devuelve un mensaje para el usuario o
  /// `null` si la tarea es válida.
  String? validate() {
    if (title.trim().isEmpty) return 'Escribe un título.';
    if (isEvent && scheduledDate == null) return 'Un evento necesita fecha y hora.';
    if (isEvent && !allDay && scheduledHour == null) {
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

  /// Sigue abierta y ya pasó el día de su horario o de su límite: se pregunta
  /// por ella al día siguiente, no a los pocos minutos. No cambia su estado: el
  /// usuario confirma qué ocurrió.
  bool isPastDueAt(DateTime now) {
    if (!isActive) return false;
    DateTime? dayAfter(DateTime? value) =>
        value == null ? null : DateTime(value.year, value.month, value.day + 1);
    final limits = [?dayAfter(scheduledEnd ?? scheduledDate), ?dayAfter(deadline)];
    return limits.any((limit) => !now.isBefore(limit));
  }

  /// Datos que faltan para entrar a la planificación; `null` si está completa.
  /// La duración de una tarea puede ser desconocida ("No lo sé"); un evento la
  /// obtiene de su intervalo, salvo que sea de todo el día.
  String? validateForPlanning() {
    final basic = validate();
    if (basic != null) return basic;
    if (importance == null) return 'Elige la prioridad.';
    if (needsCategory && (category == null || category!.trim().isEmpty)) return 'Elige una categoría.';
    if (needsSatisfaction && satisfaction == null) return '¿Cómo te hace sentir esta actividad?';
    if (isEvent && !allDay && !hasKnownDuration) return '¿A qué hora termina?';
    return null;
  }

  /// Categoría que no la necesita: lo cotidiano.
  static const routineCategory = 'Deberes personales';

  /// Una tarea rápida (importancia baja) se guarda sin categoría ni
  /// satisfacción; un evento, o algo de importancia media o alta, las pide.
  bool get needsCategory => isEvent || (importance ?? 2) >= 2;

  /// La satisfacción se pide cuando importa (media o alta), salvo en lo
  /// cotidiano («Deberes personales»).
  bool get needsSatisfaction => isEvent || ((importance ?? 2) >= 2 && category != routineCategory);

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
    'isNote': isNote,
    'allDay': allDay,
    'resolution': resolution?.name,
    'resolvedAt': resolvedAt?.toIso8601String(),
    'confirmedAt': confirmedAt?.toIso8601String(),
    'rescheduleCount': rescheduleCount,
    'reagendaCount': reagendaCount,
    'statsRecorded': statsRecorded,
    'createdAt': createdAt?.toUtc().toIso8601String(),
    'originalScheduledStart': originalScheduledStart?.toUtc().toIso8601String(),
    if (routineId != null) 'routineId': routineId,
  };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    routineId: json['routineId'] as String?,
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
    isNote: json['isNote'] as bool? ?? false,
    allDay: json['allDay'] as bool? ?? false,
    resolution: _enumValue(TaskResolution.values, json['resolution']),
    resolvedAt: _dateTimeValue(json['resolvedAt']),
    confirmedAt: _dateTimeValue(json['confirmedAt']),
    rescheduleCount: (json['rescheduleCount'] as num?)?.toInt() ?? 0,
    reagendaCount: (json['reagendaCount'] as num?)?.toInt() ?? 0,
    statsRecorded: json['statsRecorded'] as bool? ?? false,
    createdAt: _dateTimeValue(json['createdAt'])?.toLocal(),
    originalScheduledStart: _dateTimeValue(json['originalScheduledStart'])?.toLocal(),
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
