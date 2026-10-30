import '../models/daily_log.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

/// Escenario reproducible de una semana (lunes 2 – domingo 8 de noviembre
/// de 2026) para un estudiante universitario que también trabaja.
///
/// Es Dart puro (sin Flutter) para poder usarlo en pruebas y exportarlo a
/// JSON con `dart run tool/export_week_scenario.dart`. Todos los ids
/// empiezan por [idPrefix]: la carga en Firebase solo toca esos documentos
/// y repetirla no duplica nada.
///
/// Mapeo al modelo real (no se inventan campos):
/// - La prioridad del modelo tiene 3 niveles (`importance` 1–3). "Crítica"
///   se representa como importancia 3 con fecha límite inminente.
/// - "Dificultad" es `complexity` (1–5); "satisfacción esperada" es
///   `satisfaction` (1–5) con el `mood` asociado.
/// - Los eventos tienen fecha y hora; las tareas pueden no tenerlas.
class WeekScenario {
  WeekScenario._();

  static const idPrefix = 'week2026-';

  /// Marca de modificación fija: la carga respeta ediciones posteriores.
  static final DateTime seededAt = DateTime.utc(2026, 10, 29, 12);

  static final DateTime monday = DateTime(2026, 11, 2);

  static DateTime day(int offset) => DateTime(2026, 11, 2 + offset);

  static const _weekdays = {
    Weekday.monday,
    Weekday.tuesday,
    Weekday.wednesday,
    Weekday.thursday,
    Weekday.friday,
  };

  static WeeklyTimeRange _range(Set<Weekday> days, int startHour, int endHour) =>
      WeeklyTimeRange(weekdays: days, startMinuteOfDay: startHour * 60, endMinuteOfDay: endHour * 60);

  static UserProfile profile() => UserProfile(
    context: UserContext.studentAndWorker,
    displayName: 'Usuario de prueba',
    usualAvailability: [
      _range(_weekdays, 7, 22),
      _range({Weekday.saturday}, 8, 20),
      _range({Weekday.sunday}, 9, 18),
    ],
    fixedRoutines: [FixedRoutine(name: 'Almuerzo', timeRange: _range(_weekdays, 12, 13))],
    perceivedHighEnergyPeriods: [_range(_weekdays, 7, 11)],
    perceivedLowEnergyPeriods: [_range(_weekdays, 14, 16)],
    taskDistributionPreferences: const TaskDistributionPreferences(
      spreadTasksAcrossDay: true,
      preferredBreakMinutes: 10,
    ),
    preferredFocusMinutes: 50,
    onboardingCompletedAt: DateTime(2026, 10, 29),
    questionnaire: const {
      'dias': 'Lun, Mar, Mié, Jue, Vie, Sáb, Dom',
      'horario': '07:00–22:00 (sáb 08–20, dom 09–18)',
      'energia_alta': 'Mañana',
      'energia_baja': 'Tarde',
      'concentracion': '50 min',
      'organizacion': 'Repartir en el día',
      'pausa': '10 min',
      'rutinas': 'Almuerzo 12:00–13:00',
    },
  );

  static Task _event(String id, String title, int dayOffset, int hour, int minutes, {String? category, bool flexible = false}) => Task(
    id: '$idPrefix$id',
    title: title,
    type: TaskType.event,
    category: category,
    scheduledDate: day(dayOffset),
    scheduledHour: hour,
    scheduledMinute: 0,
    durationMinutes: minutes,
    importance: 3,
    schedulingFlexibility: flexible ? TaskSchedulingFlexibility.reprogrammable : TaskSchedulingFlexibility.fixed,
    updatedAt: seededAt,
  );

  /// Eventos fijos que bloquean horarios (clases, trabajo, reuniones).
  static List<Task> events() => [
    for (final d in [0, 2]) _event('calculo-$d', 'Clase de Cálculo', d, 8, 120, category: 'Estudio'),
    for (final d in [1, 3]) _event('programacion-$d', 'Clase de Programación', d, 10, 120, category: 'Estudio'),
    for (final d in [1, 3]) _event('trabajo-$d', 'Trabajo de medio tiempo', d, 14, 240, category: 'Trabajo'),
    _event('reunion-proyecto', 'Reunión de proyecto', 2, 16, 60, category: 'Estudio'),
    _event('tutoria', 'Tutoría con el profesor', 4, 9, 60, category: 'Estudio'),
    // Evento flexible: el gimnasio se puede mover si hace falta.
    for (final d in [0, 2, 4]) _event('gimnasio-$d', 'Gimnasio', d, 18, 60, category: 'Personal', flexible: true),
  ];

  /// Tareas con distintas prioridades, duraciones, fechas límite y estados.
  static List<Task> tasks() => [
    Task(
      id: '${idPrefix}proyecto-final',
      title: 'Entregar proyecto final de Programación',
      description: 'Prioridad crítica: vence el miércoles.',
      category: 'Estudio',
      importance: 3,
      complexity: 5,
      satisfaction: 3,
      mood: Mood.neutral,
      durationMinutes: 180,
      deadline: DateTime(2026, 11, 4, 23, 59),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    Task(
      id: '${idPrefix}parcial-calculo',
      title: 'Estudiar para el parcial de Cálculo',
      category: 'Estudio',
      importance: 3,
      complexity: 4,
      satisfaction: 2,
      mood: Mood.tired,
      durationMinutes: 120,
      deadline: DateTime(2026, 11, 6, 8),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Tarea fija (no reprogramable) con hora asignada.
    Task(
      id: '${idPrefix}informe-trabajo',
      title: 'Informe semanal del trabajo',
      category: 'Trabajo',
      importance: 3,
      complexity: 3,
      satisfaction: 3,
      mood: Mood.neutral,
      durationMinutes: 60,
      scheduledDate: day(3),
      scheduledHour: 19,
      scheduledMinute: 0,
      schedulingFlexibility: TaskSchedulingFlexibility.fixed,
      updatedAt: seededAt,
    ),
    // Tarea flexible ya programada.
    Task(
      id: '${idPrefix}diapositivas',
      title: 'Preparar diapositivas de la reunión',
      category: 'Estudio',
      importance: 2,
      complexity: 3,
      satisfaction: 4,
      mood: Mood.happy,
      durationMinutes: 90,
      deadline: DateTime(2026, 11, 4, 16),
      scheduledDate: day(1),
      scheduledHour: 19,
      scheduledMinute: 0,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    Task(
      id: '${idPrefix}lectura-fisica',
      title: 'Leer el capítulo 5 de Física',
      category: 'Estudio',
      importance: 2,
      complexity: 2,
      satisfaction: 3,
      mood: Mood.neutral,
      durationMinutes: 45,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    Task(
      id: '${idPrefix}escritorio',
      title: 'Ordenar el escritorio',
      category: 'Casa',
      importance: 1,
      complexity: 1,
      satisfaction: 4,
      mood: Mood.happy,
      durationMinutes: 30,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Sin duración y sin hora (solo fecha).
    Task(
      id: '${idPrefix}llamar-abuela',
      title: 'Llamar a la abuela',
      category: 'Personal',
      importance: 1,
      satisfaction: 5,
      mood: Mood.happy,
      scheduledDate: day(5),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Con duración pero sin hora.
    Task(
      id: '${idPrefix}cuaderno',
      title: 'Comprar cuaderno',
      category: 'Personal',
      importance: 1,
      durationMinutes: 20,
      scheduledDate: day(0),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Vencida y sin completar (atrasos).
    Task(
      id: '${idPrefix}formulario-beca',
      title: 'Enviar formulario de beca',
      category: 'Estudio',
      importance: 3,
      complexity: 2,
      durationMinutes: 40,
      deadline: DateTime(2026, 10, 28, 18),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Completada: no debe reaparecer como pendiente.
    Task(
      id: '${idPrefix}taller-2',
      title: 'Entregar taller 2 de Cálculo',
      category: 'Estudio',
      importance: 2,
      complexity: 3,
      durationMinutes: 60,
      deadline: DateTime(2026, 10, 28, 23, 59),
      scheduledDate: DateTime(2026, 10, 27),
      scheduledHour: 19,
      scheduledMinute: 0,
      isCompleted: true,
      completedAt: DateTime(2026, 10, 27, 20, 10),
      energyFeedback: TaskEnergyFeedback.normal,
      actualDurationMinutes: 70,
      actualSatisfaction: 4,
      lastAttemptOutcome: TaskAttemptOutcome.completed,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
  ];

  static List<Task> all() => [...events(), ...tasks()];

  /// Energía declarada por día (de mucho a poco), con ánimo ocasional.
  static const energyByDay = [80.0, 55.0, 40.0, 70.0, 35.0, 85.0, 60.0];

  static List<DailyLog> dailyLogs() => [
    for (var i = 0; i < 7; i++)
      DailyLog(
        dateKey: DailyLog.keyFor(day(i)),
        energy: energyByDay[i],
        mood: switch (i) {
          2 => DailyMood.stressed,
          4 => DailyMood.low,
          5 => DailyMood.great,
          _ => null,
        },
        updatedAt: seededAt,
      ),
  ];
}
