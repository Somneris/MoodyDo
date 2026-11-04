// Qué hace: escenario reproducible de una semana (lunes 9 a domingo 15 de noviembre
//   de 2026) de un estudiante que también trabaja, con todos los casos de prueba:
//   eventos fijos y flexibles, jornada sobrecargada, vencidas, reprogramadas,
//   completadas tarde y duraciones desconocidas.
// Usado por: demo/demo_mode.dart, tool/export_week_scenario.dart,
//   test/week_scenario_test.dart
// Depende de: models/task.dart, models/category.dart, models/daily_log.dart,
//   models/user_profile.dart
// Notas: Dart puro. Todos los ids empiezan por [WeekScenario.idPrefix]: la carga en
//   Firebase solo toca esos documentos y repetirla no duplica nada. La memoria por
//   categoría no se escribe aquí: la app la calcula de estas tareas al cargarlas.
import '../models/category.dart';
import '../models/daily_log.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

class WeekScenario {
  WeekScenario._();

  static const idPrefix = 'week2026-';

  /// Momento en el que empieza a mirarse el escenario.
  static final DateTime start = DateTime(2026, 11, 9, 7);

  /// Marca de modificación fija: la carga respeta ediciones posteriores.
  static final DateTime seededAt = DateTime.utc(2026, 11, 4, 12);

  static final DateTime monday = DateTime(2026, 11, 9);

  /// Día [offset] de la semana; los negativos son la semana anterior.
  static DateTime day(int offset) => DateTime(2026, 11, 9 + offset);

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
    displayName: 'Usuario de prueba',
    categories: const [
      CategoryPreference(name: 'Trabajo', sharePercent: 35),
      CategoryPreference(name: 'Estudio', sharePercent: 30),
      CategoryPreference(name: 'Ocio y recreación', sharePercent: 20),
      CategoryPreference(name: 'Deberes personales', sharePercent: 15),
    ],
    sleepWindow: const SleepWindow(
      bedtimeEarliest: 23 * 60,
      bedtimeLatest: 1 * 60,
      wakeEarliest: 6 * 60,
      wakeLatest: 8 * 60,
    ),
    productivePeriods: const {ProductivePeriod.morning, ProductivePeriod.night},
    usualAvailability: [
      _range(_weekdays, 7, 22),
      _range({Weekday.saturday}, 8, 20),
      _range({Weekday.sunday}, 9, 18),
    ],
    fixedRoutines: [FixedRoutine(name: 'Almuerzo', timeRange: _range(_weekdays, 12, 13))],
    taskDistributionPreferences: const TaskDistributionPreferences(
      spreadTasksAcrossDay: true,
      preferredBreakMinutes: 10,
    ),
    onboardingCompletedAt: DateTime(2026, 10, 1),
    questionnaire: const {
      'categorias': 'Trabajo 35 %, Estudio 30 %, Ocio y recreación 20 %, Deberes personales 15 %',
      'acuesta': '23:00–01:00',
      'levanta': '06:00–08:00',
      'franjas': 'Durante la mañana, Durante la noche',
      'dias': 'Lun, Mar, Mié, Jue, Vie, Sáb, Dom',
      'horario': '07:00–22:00 (sáb 08–20, dom 09–18)',
      'rutinas': 'Almuerzo 12:00–13:00',
    },
  );

  static Task _event(
    String id,
    String title,
    int dayOffset,
    int hour,
    int minutes, {
    required String category,
    bool flexible = false,
    int importance = 3,
    int satisfaction = 3,
    int? complexity,
  }) => Task(
    id: '$idPrefix$id',
    title: title,
    type: TaskType.event,
    category: category,
    scheduledDate: day(dayOffset),
    scheduledHour: hour,
    scheduledMinute: 0,
    durationMinutes: minutes,
    importance: importance,
    satisfaction: satisfaction,
    complexity: complexity,
    mood: satisfaction >= 4
        ? Mood.happy
        : satisfaction == 3
        ? Mood.neutral
        : Mood.tired,
    schedulingFlexibility: flexible ? TaskSchedulingFlexibility.reprogrammable : TaskSchedulingFlexibility.fixed,
    updatedAt: seededAt,
  );

  /// Eventos: clases, turnos y reuniones que no se mueven; el gimnasio es un
  /// evento flexible que el usuario autorizó mover. El jueves es la jornada
  /// sobrecargada.
  static List<Task> events() => [
    for (final d in [0, 2]) _event('calculo-$d', 'Clase de Cálculo', d, 8, 120, category: 'Estudio', complexity: 4),
    for (final d in [1, 3]) _event('programacion-$d', 'Clase de Programación', d, 10, 120, category: 'Estudio', complexity: 4),
    for (final d in [1, 3]) _event('trabajo-$d', 'Turno de trabajo', d, 14, 240, category: 'Trabajo', complexity: 3),
    _event('reunion-proyecto', 'Reunión de proyecto', 2, 16, 60, category: 'Estudio', complexity: 3),
    _event('tutoria', 'Tutoría con el profesor', 4, 9, 60, category: 'Estudio', complexity: 2),
    _event('lab-jueves', 'Laboratorio de Física', 3, 7, 180, category: 'Estudio', complexity: 5),
    _event('reunion-jueves', 'Reunión con el jefe', 3, 13, 60, category: 'Trabajo', complexity: 3),
    _event('grupo-jueves', 'Grupo de estudio', 3, 18, 120, category: 'Estudio', complexity: 4),
    _event('comida-amigos', 'Comer con Esmeralda', 5, 20, 120, category: 'Ocio y recreación', importance: 2, satisfaction: 5),
    Task(
      id: '${idPrefix}cumple',
      title: 'Cumpleaños de mamá',
      type: TaskType.event,
      allDay: true,
      category: 'Ocio y recreación',
      scheduledDate: day(6),
      importance: 3,
      satisfaction: 5,
      mood: Mood.happy,
      schedulingFlexibility: TaskSchedulingFlexibility.fixed,
      updatedAt: seededAt,
    ),
    for (final d in [0, 2, 4])
      _event('gimnasio-$d', 'Gimnasio', d, 18, 60, category: 'Ocio y recreación', flexible: true, importance: 1, satisfaction: 5, complexity: 3),
  ];

  /// Tareas con prioridades, duraciones y límites distintos.
  static List<Task> tasks() => [
    Task(
      id: '${idPrefix}proyecto-final',
      title: 'Entregar proyecto final de Programación',
      description: 'Vence el miércoles.',
      category: 'Estudio',
      importance: 3,
      complexity: 5,
      satisfaction: 3,
      mood: Mood.neutral,
      durationMinutes: 180,
      deadline: DateTime(2026, 11, 11, 23, 59),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    Task(
      id: '${idPrefix}parcial-calculo',
      title: 'Estudiar para el parcial de Cálculo',
      category: 'Estudio',
      importance: 3,
      complexity: 4,
      satisfaction: 1,
      mood: Mood.tired,
      durationMinutes: 120,
      deadline: DateTime(2026, 11, 13, 8),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Tarea fija con hora asignada.
    Task(
      id: '${idPrefix}informe-trabajo',
      title: 'Informe semanal del trabajo',
      category: 'Trabajo',
      importance: 3,
      complexity: 3,
      satisfaction: 3,
      mood: Mood.neutral,
      durationMinutes: 60,
      scheduledDate: day(4),
      scheduledHour: 19,
      scheduledMinute: 0,
      schedulingFlexibility: TaskSchedulingFlexibility.fixed,
      updatedAt: seededAt,
    ),
    // Flexible ya programada, movida varias veces.
    Task(
      id: '${idPrefix}diapositivas',
      title: 'Preparar diapositivas de la reunión',
      category: 'Estudio',
      importance: 2,
      complexity: 3,
      satisfaction: 5,
      mood: Mood.happy,
      durationMinutes: 90,
      deadline: DateTime(2026, 11, 11, 16),
      scheduledDate: day(1),
      scheduledHour: 19,
      scheduledMinute: 0,
      rescheduleCount: 3,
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
      category: 'Deberes personales',
      importance: 1,
      complexity: 1,
      satisfaction: 5,
      mood: Mood.happy,
      durationMinutes: 30,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Sin duración y sin hora (solo fecha).
    Task(
      id: '${idPrefix}llamar-abuela',
      title: 'Llamar a la abuela',
      category: 'Ocio y recreación',
      importance: 1,
      satisfaction: 5,
      mood: Mood.happy,
      scheduledDate: day(5),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Duración desconocida y sin fecha.
    Task(
      id: '${idPrefix}tramite',
      title: 'Hacer el trámite del banco',
      category: 'Deberes personales',
      importance: 2,
      satisfaction: 1,
      mood: Mood.tired,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Con duración pero sin hora.
    Task(
      id: '${idPrefix}cuaderno',
      title: 'Comprar cuaderno',
      category: 'Deberes personales',
      importance: 1,
      satisfaction: 3,
      durationMinutes: 20,
      scheduledDate: day(0),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Vencida y sin completar: el usuario debe aclarar qué pasó.
    Task(
      id: '${idPrefix}formulario-beca',
      title: 'Enviar formulario de beca',
      category: 'Estudio',
      importance: 3,
      complexity: 2,
      satisfaction: 3,
      durationMinutes: 40,
      deadline: DateTime(2026, 11, 5, 18),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Completada a tiempo.
    Task(
      id: '${idPrefix}taller-2',
      title: 'Entregar taller 2 de Cálculo',
      category: 'Estudio',
      importance: 2,
      complexity: 3,
      satisfaction: 3,
      durationMinutes: 60,
      deadline: DateTime(2026, 11, 6, 23, 59),
      scheduledDate: DateTime(2026, 11, 6),
      scheduledHour: 19,
      scheduledMinute: 0,
      isCompleted: true,
      completedAt: DateTime(2026, 11, 6, 20, 10),
      confirmedAt: DateTime(2026, 11, 6, 20, 10),
      energyFeedback: TaskEnergyFeedback.normal,
      actualDurationMinutes: 70,
      lastAttemptOutcome: TaskAttemptOutcome.completed,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Completada más tarde de lo estimado y después de su límite.
    Task(
      id: '${idPrefix}ensayo-tarde',
      title: 'Terminar el ensayo',
      category: 'Estudio',
      importance: 2,
      complexity: 4,
      satisfaction: 1,
      mood: Mood.tired,
      durationMinutes: 60,
      deadline: DateTime(2026, 11, 7, 12),
      scheduledDate: DateTime(2026, 11, 7),
      scheduledHour: 9,
      scheduledMinute: 0,
      isCompleted: true,
      completedAt: DateTime(2026, 11, 7, 15),
      confirmedAt: DateTime(2026, 11, 7, 15),
      energyFeedback: TaskEnergyFeedback.tired,
      actualDurationMinutes: 150,
      rescheduleCount: 2,
      lastAttemptOutcome: TaskAttemptOutcome.completed,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // No realizada y cancelada: estados distintos.
    Task(
      id: '${idPrefix}repaso-no-hecho',
      title: 'Repasar para el quiz',
      category: 'Estudio',
      importance: 2,
      complexity: 3,
      satisfaction: 3,
      durationMinutes: 45,
      scheduledDate: DateTime(2026, 11, 5),
      scheduledHour: 20,
      scheduledMinute: 0,
      resolution: TaskResolution.notDone,
      resolvedAt: DateTime(2026, 11, 6, 8),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    Task(
      id: '${idPrefix}cita-cancelada',
      title: 'Renovar el carné',
      category: 'Deberes personales',
      importance: 1,
      satisfaction: 1,
      durationMinutes: 30,
      resolution: TaskResolution.cancelled,
      resolvedAt: DateTime(2026, 11, 6, 9),
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    // Anotación: no entra al algoritmo.
    Task(
      id: '${idPrefix}nota-regalo',
      title: 'Ideas para el regalo de mamá',
      isNote: true,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      updatedAt: seededAt,
    ),
    ..._history(),
  ];

  /// Semanas anteriores: dan a la memoria muestras suficientes. En ocio suele
  /// tardar más de lo estimado; en trabajo estima bien.
  static List<Task> _history() {
    Task done(String id, String title, String category, int daysAgo, int hour, int estimated, int actual, TaskEnergyFeedback feedback) {
      final date = monday.subtract(Duration(days: daysAgo));
      return Task(
        id: '${idPrefix}hist-$id',
        title: title,
        category: category,
        importance: 2,
        satisfaction: 3,
        durationMinutes: estimated,
        scheduledDate: date,
        scheduledHour: hour,
        scheduledMinute: 0,
        isCompleted: true,
        completedAt: DateTime(date.year, date.month, date.day, hour, 0).add(Duration(minutes: actual)),
        confirmedAt: DateTime(date.year, date.month, date.day, hour, 0).add(Duration(minutes: actual)),
        actualDurationMinutes: actual,
        energyFeedback: feedback,
        lastAttemptOutcome: TaskAttemptOutcome.completed,
        schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
        updatedAt: seededAt,
      );
    }

    return [
      for (var i = 0; i < 5; i++)
        done('ocio-$i', 'Salida con amigos', 'Ocio y recreación', 1 + i * 2, 19, 60, 100, TaskEnergyFeedback.good),
      for (var i = 0; i < 5; i++)
        done('trabajo-$i', 'Reporte del turno', 'Trabajo', 2 + i * 2, 18, 45, 47, TaskEnergyFeedback.normal),
    ];
  }

  static List<Task> all() => [...events(), ...tasks()];

  /// Energía declarada de la semana anterior y de esta, con días distintos.
  static const energyByDay = [80.0, 55.0, 40.0, 70.0, 35.0, 85.0, 60.0];

  static List<DailyLog> dailyLogs() => [
    for (var i = 0; i < 7; i++)
      DailyLog(
        dateKey: DailyLog.keyFor(day(i - 7)),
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
