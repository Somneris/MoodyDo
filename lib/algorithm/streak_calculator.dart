import '../models/task.dart';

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

  StreakSummary summarize(Iterable<Task> tasks, DateTime now) {
    final completed = tasks
        .where((task) => task.isCompleted && task.completedAt != null)
        .toList();
    final days = completed.map((task) => _day(task.completedAt!)).toSet();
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
      completedTasks: completed.length,
      completedThisWeek: completedThisWeek,
      activeToday: activeToday,
    );
  }

  List<Achievement> achievements(Iterable<Task> tasks, DateTime now) {
    final summary = summarize(tasks, now);
    final all = tasks.toList();
    final followedRecommendations = all
        .where((task) => task.isCompleted && task.generatedByAlgorithm)
        .length;
    final feedbackCount = all.where((task) => task.energyFeedback != null).length;
    return [
      Achievement(
        id: 'first-task',
        title: 'Primer paso',
        description: 'Completa tu primera tarea.',
        progress: summary.completedTasks,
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
        id: 'recommended-5',
        title: 'Buen consejo',
        description: 'Completa 5 tareas agendadas con una recomendación.',
        progress: followedRecommendations,
        goal: 5,
      ),
      Achievement(
        id: 'feedback-10',
        title: 'Autoconocimiento',
        description: 'Comparte cómo te sentiste en 10 tareas.',
        progress: feedbackCount,
        goal: 10,
      ),
      Achievement(
        id: 'tasks-25',
        title: 'Imparable',
        description: 'Completa 25 tareas.',
        progress: summary.completedTasks,
        goal: 25,
      ),
    ];
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime _addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);
}
