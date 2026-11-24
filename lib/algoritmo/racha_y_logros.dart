// Qué hace: Calcula la racha de constancia y los logros. Un día cuenta si se
//   completó al menos una actividad; la racha sigue viva si la última fue ayer.
// Usado por: estado/controlador_de_la_app.dart,
//   pantallas/progreso/componentes/aviso_de_logro.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: algoritmo/indicadores_de_progreso.dart, modelos/actividad.dart
// Notas: Dart puro. No se persiste: se deriva de las tareas y de los días
//   archivados por la retención.
import 'indicadores_de_progreso.dart';
import '../modelos/actividad.dart';

/// Resumen de constancia derivado del historial de tareas completadas.
class StreakSummary {
  const StreakSummary({
    required this.currentStreak,
    required this.bestStreak,
    required this.activeDays,
    required this.completedTasks,
    required this.completedThisWeek,
    required this.activeToday,
  });

  /// Días consecutivos con al menos una tarea completada, terminando hoy (o
  /// ayer, si hoy todavía no se completó nada).
  final int currentStreak;
  final int bestStreak;

  /// Días distintos con alguna tarea completada.
  final Set<DateTime> activeDays;
  final int completedTasks;
  final int completedThisWeek;
  final bool activeToday;
}

/// Logro desbloqueable calculado a partir de datos reales; no se persiste
/// para no duplicar información que ya está en las tareas.
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.progress,
    required this.goal,
  });

  final String id;
  final String title;
  final String description;
  final int progress;
  final int goal;

  bool get unlocked => progress >= goal;
  double get ratio => (progress / goal).clamp(0, 1).toDouble();
}

class StreakCalculator {
  const StreakCalculator();

  StreakSummary summarize(
    Iterable<Task> tasks,
    DateTime now, {
    List<String> archivedDays = const [],
    int archivedCompleted = 0,
  }) {
    final completed = tasks
        .where((task) => task.isCompleted && task.completedAt != null)
        .toList();
    final days = {
      ...completed.map((task) => _day(task.completedAt!)),
      for (final key in archivedDays)
        if (DateTime.tryParse(key) case final parsed?) _day(parsed),
    };
    final today = _day(now);
    final activeToday = days.contains(today);

    var current = 0;
    var cursor = activeToday ? today : _addDays(today, -1);
    while (days.contains(cursor)) {
      current++;
      cursor = _addDays(cursor, -1);
    }

    var best = 0;
    var run = 0;
    DateTime? previous;
    for (final day in days.toList()..sort()) {
      run = previous != null && _addDays(previous, 1) == day ? run + 1 : 1;
      if (run > best) best = run;
      previous = day;
    }

    final weekStart = _addDays(today, -(now.weekday - 1));
    final completedThisWeek = completed
        .where((task) => !_day(task.completedAt!).isBefore(weekStart))
        .length;

    return StreakSummary(
      currentStreak: current,
      bestStreak: best,
      activeDays: Set.unmodifiable(days),
      completedTasks: completed.length + archivedCompleted,
      completedThisWeek: completedThisWeek,
      activeToday: activeToday,
    );
  }

  /// Logros de hábitos reales. Ninguno premia hacer más a cualquier costo.
  List<Achievement> achievements(
    Iterable<Task> tasks,
    DateTime now, {
    List<String> archivedDays = const [],
    int archivedCompleted = 0,
    bool adviceFollowed = false,
    ProfileIndicators? indicators,
  }) {
    bool high(double? rate, int total) => total >= 5 && rate != null && rate >= .85;
    final summary = summarize(tasks, now, archivedDays: archivedDays, archivedCompleted: archivedCompleted);
    final all = tasks.toList();
    final done = all.where((task) => task.isCompleted);
    final followedPlan = done
        .where((task) => task.generatedByAlgorithm && task.rescheduleCount == 0)
        .length;
    final goodEstimates = done.where((task) {
      final estimated = task.durationMinutes;
      final actual = task.actualDurationMinutes;
      return estimated != null && estimated > 0 && actual != null && (actual - estimated).abs() / estimated <= 0.15;
    }).length;
    final withoutMoves = done
        .where((task) => task.scheduledStart != null && task.rescheduleCount == 0 && task.reagendaCount == 0)
        .length;
    final feedbackCount = all.where((task) => task.energyFeedback != null).length;
    return [
      Achievement(
        id: 'first-task',
        title: 'Primer paso',
        description: 'Completa tu primera actividad.',
        progress: summary.completedTasks,
        goal: 1,
      ),
      Achievement(
        id: 'plan-3',
        title: 'Con agenda',
        description: 'Agenda 3 cosas.',
        progress: all.where((task) => !task.isNote && task.routineId == null && task.scheduledDate != null).length,
        goal: 3,
      ),
      Achievement(
        id: 'done-3',
        title: 'En marcha',
        description: 'Completa 3 actividades.',
        progress: summary.completedTasks,
        goal: 3,
      ),
      Achievement(
        id: 'follow-1',
        title: 'En equipo',
        description: 'Agenda algo donde Moody te lo recomendó.',
        progress: all.where((task) => task.generatedByAlgorithm).length,
        goal: 1,
      ),
      Achievement(
        id: 'streak-3',
        title: 'Constancia',
        description: 'Mantén una racha de 3 días.',
        progress: summary.bestStreak,
        goal: 3,
      ),
      Achievement(
        id: 'streak-7',
        title: 'Semana completa',
        description: 'Mantén una racha de 7 días.',
        progress: summary.bestStreak,
        goal: 7,
      ),
      Achievement(
        id: 'plan-5',
        title: 'Buen plan',
        description: 'Cumple 5 horarios recomendados sin moverlos.',
        progress: followedPlan,
        goal: 5,
      ),
      Achievement(
        id: 'estimate-5',
        title: 'Buen ojo',
        description: 'Estima bien la duración de 5 actividades.',
        progress: goodEstimates,
        goal: 5,
      ),
      Achievement(
        id: 'steady-10',
        title: 'Sin vueltas',
        description: 'Completa 10 actividades en el horario que elegiste.',
        progress: withoutMoves,
        goal: 10,
      ),
      Achievement(
        id: 'feedback-10',
        title: 'Autoconocimiento',
        description: 'Cuenta cómo te sentiste en 10 actividades.',
        progress: feedbackCount,
        goal: 10,
      ),
      Achievement(
        id: 'advice-1',
        title: 'Buen consejo',
        description: 'Sigue una recomendación de Progreso.',
        progress: adviceFollowed ? 1 : 0,
        goal: 1,
      ),
      Achievement(
        id: 'week-high',
        title: 'Semana redonda',
        description: 'Llega a Muy bien en tu cumplimiento semanal (85 % o más, con 5 actividades).',
        progress: high(indicators?.weekly.rate, indicators?.weekly.total ?? 0) ? 1 : 0,
        goal: 1,
      ),
      Achievement(
        id: 'quality-high',
        title: 'Gran planificación',
        description: 'Llega a Muy bien en tu calidad de planificación (85 % o más, con 5 actividades).',
        progress: high(indicators?.quality.rate, indicators?.quality.total ?? 0) ? 1 : 0,
        goal: 1,
      ),
    ];
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime _addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);
}
