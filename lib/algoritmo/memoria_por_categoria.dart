// Qué hace: Memoria del algoritmo por categoría: suma los resultados reales de las
//   tareas y deduce márgenes, duraciones sugeridas y patrones.
// Usado por: algoritmo/conclusiones.dart, algoritmo/curva_de_energia.dart,
//   algoritmo/explicar_recomendacion.dart, algoritmo/recomendar_al_planificar.dart,
//   algoritmo/recomendar_lugar.dart, estado/controlador_de_la_app.dart,
//   pantallas/como_funciona/componentes/demostraciones_del_recorrido.dart,
//   pantallas/listas/pantallas/lo_que_moody_sabe_de_categoria.dart
// Depende de: modelos/actividad.dart, modelos/categoria.dart, modelos/perfil.dart
// Notas: Dart puro. Cada categoría aprende por separado y las conclusiones exigen
//   una muestra mínima.
import '../modelos/categoria.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';

class CategoryMemory {
  CategoryMemory(UserProfile profile)
    : _stats = profile.history.categoryStats,
      _defaultMargin = profile.defaultMarginMinutes;

  /// Muestras para confiar en un dato de duración o de margen.
  static const minDurationSamples = 3;

  /// Registros para comentar un patrón de comportamiento al usuario.
  static const minPatternSamples = 5;

  /// Proporción de reprogramaciones desde la que se considera un patrón.
  static const reschedulePatternRate = 0.4;

  /// Límite del margen, para que un dato raro no vacíe la agenda.
  static const maxMarginMinutes = 120;

  final List<CategoryStats> _stats;
  final int _defaultMargin;

  CategoryStats? statsFor(String? category) => findStats(_stats, category);

  /// Minutos de holgura que conviene dejar tras una actividad de la categoría.
  /// Con pocas muestras se usa el margen inicial del perfil; luego, el error
  /// medio cuando suele tardar de más, más media desviación.
  int marginFor(String? category) {
    final stats = statsFor(category);
    if (stats == null || stats.durationSamples < minDurationSamples) return _defaultMargin;
    final mean = stats.meanErrorMinutes!;
    final deviation = stats.errorDeviationMinutes!;
    final margin = (mean > 0 ? mean : 0) + deviation / 2;
    return margin.round().clamp(0, maxMarginMinutes);
  }

  /// Duración real promedio, redondeada a 5 minutos. `null` sin datos
  /// suficientes: en ese caso se pregunta y no se inventa un valor.
  int? suggestedDuration(String? category) {
    final stats = statsFor(category);
    if (stats == null || stats.durationSamples < minDurationSamples) return null;
    final average = stats.averageActualMinutes!;
    return ((average / 5).round() * 5).clamp(5, 24 * 60);
  }

  /// Hay suficientes registros para decir que la categoría se mueve mucho.
  bool hasReschedulePattern(String? category) {
    final stats = statsFor(category);
    if (stats == null) return false;
    final records = stats.outcomes + stats.rescheduled;
    if (records < minPatternSamples) return false;
    return stats.rescheduled / records >= reschedulePatternRate;
  }

  static CategoryStats? findStats(List<CategoryStats> stats, String? category) {
    final key = category?.trim().toLowerCase();
    if (key == null || key.isEmpty) return null;
    for (final entry in stats) {
      if (entry.category.trim().toLowerCase() == key) return entry;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Actualizaciones. Devuelven el historial nuevo; no guardan nada.
  // ---------------------------------------------------------------------------

  /// Suma (o, con [undo], resta) el resultado final de una tarea cerrada. Quien
  /// llama marca `Task.statsRecorded` para no contarla dos veces.
  static UserProfileHistory recordOutcome(
    UserProfileHistory history,
    Task task, {
    required int graceMinutes,
    bool undo = false,
  }) {
    final category = task.category?.trim();
    if (category == null || category.isEmpty || !task.isClosed) return history;
    return _update(history, category, (stats) => _apply(stats, task, graceMinutes, undo ? -1 : 1));
  }

  static UserProfileHistory recordReschedule(UserProfileHistory history, String? category) =>
      _update(history, category, (stats) => stats.copyWith(rescheduled: stats.rescheduled + 1));

  /// Aceptación o rechazo de una recomendación.
  static UserProfileHistory recordSuggestion(
    UserProfileHistory history,
    String? category, {
    required bool accepted,
  }) => _update(
    history,
    category,
    (stats) => accepted
        ? stats.copyWith(accepted: stats.accepted + 1)
        : stats.copyWith(rejected: stats.rejected + 1),
  );

  /// Suma una sola vez las tareas cerradas que aún no están en la memoria
  /// (datos anteriores a esta versión). Devuelve también las tareas marcadas.
  static ({UserProfileHistory history, List<Task> recorded}) backfill(
    UserProfileHistory history,
    Iterable<Task> tasks, {
    required int graceMinutes,
  }) {
    var next = history;
    final recorded = <Task>[];
    for (final task in tasks) {
      if (!task.isClosed || task.statsRecorded) continue;
      next = recordOutcome(next, task, graceMinutes: graceMinutes);
      recorded.add(task.copyWith(statsRecorded: true));
    }
    return (history: next, recorded: recorded);
  }

  /// Terminada después de su límite o de su horario más el margen de cortesía.
  static bool wasLate(Task task, int graceMinutes) {
    final done = task.completedAt;
    if (done == null) return false;
    final deadline = task.deadline;
    if (deadline != null && done.isAfter(deadline)) return true;
    final end = task.scheduledEnd;
    return end != null && done.isAfter(end.add(Duration(minutes: graceMinutes)));
  }

  static UserProfileHistory _update(
    UserProfileHistory history,
    String? category,
    CategoryStats Function(CategoryStats) change,
  ) {
    final name = category?.trim();
    if (name == null || name.isEmpty) return history;
    final current = findStats(history.categoryStats, name);
    final updated = change(current ?? CategoryStats(category: name));
    return history.copyWith(
      categoryStats: current == null
          ? [...history.categoryStats, updated]
          : [
              for (final entry in history.categoryStats)
                identical(entry, current) ? updated : entry,
            ],
    );
  }

  static CategoryStats _apply(CategoryStats stats, Task task, int graceMinutes, int sign) {
    var next = stats;
    final satisfaction = task.satisfaction;
    if (satisfaction != null) {
      next = next.copyWith(
        satisfactionSum: next.satisfactionSum + sign * satisfaction,
        satisfactionCount: _atLeastZero(next.satisfactionCount + sign),
      );
    }
    final period = _periodOf(task);
    if (!task.isCompleted) {
      if (task.resolution == TaskResolution.cancelled) {
        return next.copyWith(cancelled: _atLeastZero(next.cancelled + sign));
      }
      return next.copyWith(
        notDone: _atLeastZero(next.notDone + sign),
        missedByPeriod: period == null ? null : _bump(next.missedByPeriod, period, sign),
      );
    }

    final estimated = task.durationMinutes;
    final actual = task.actualDurationMinutes;
    if (estimated != null && estimated > 0 && actual != null && actual > 0) {
      final error = (actual - estimated).toDouble();
      next = next.copyWith(
        durationSamples: _atLeastZero(next.durationSamples + sign),
        sumEstimatedMinutes: next.sumEstimatedMinutes + sign * estimated,
        sumActualMinutes: next.sumActualMinutes + sign * actual,
        sumError: next.sumError + sign * error,
        sumSquaredError: next.sumSquaredError + sign * error * error,
      );
    }
    final feedback = task.energyFeedback;
    final before = task.energyBeforeTask;
    final after = task.energyAfterTask;
    if (before != null && after != null && before >= after) {
      next = next.copyWith(
        energySpentSum: next.energySpentSum + sign * (before - after),
        energySpentCount: _atLeastZero(next.energySpentCount + sign),
      );
    }
    return next.copyWith(
      investedMinutes: next.investedMinutes + sign * (actual ?? estimated ?? 0),
      completed: _atLeastZero(next.completed + sign),
      completedLate: wasLate(task, graceMinutes)
          ? _atLeastZero(next.completedLate + sign)
          : null,
      energyGood: feedback == TaskEnergyFeedback.good
          ? _atLeastZero(next.energyGood + sign)
          : null,
      energySame: feedback == TaskEnergyFeedback.normal
          ? _atLeastZero(next.energySame + sign)
          : null,
      energyTired: feedback == TaskEnergyFeedback.tired || feedback == TaskEnergyFeedback.bad
          ? _atLeastZero(next.energyTired + sign)
          : null,
      completedByPeriod: period == null ? null : _bump(next.completedByPeriod, period, sign),
    );
  }

  /// Franja en que se hizo de verdad; si no se hizo, la que tenía planificada.
  static String? _periodOf(Task task) {
    final moment = task.completedAt ?? task.scheduledStart;
    return moment == null ? null : ProductivePeriod.ofHour(moment.hour).name;
  }

  static Map<String, int> _bump(Map<String, int> counts, String key, int sign) => {
    ...counts,
    key: _atLeastZero((counts[key] ?? 0) + sign),
  };

  static int _atLeastZero(int value) => value < 0 ? 0 : value;
}
