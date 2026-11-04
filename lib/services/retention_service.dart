// Qué hace: decide qué registros individuales ya cumplieron los 30 días de
//   conservación y resume lo que la racha necesita recordar de ellos.
// Usado por: state/app_controller.dart, screens/category_detail_screen.dart
// Depende de: models/task.dart, models/daily_log.dart
// Notas: Dart puro. Solo selecciona: el borrado local y en Firebase lo hace el
//   controlador con deleteTask. Lo pendiente, lo no realizado (requiere
//   seguimiento) y lo que aún no está en la memoria nunca se selecciona.
import '../models/daily_log.dart';
import '../models/task.dart';

class RetentionService {
  const RetentionService({this.days = keptDays});

  /// Días que se conservan los registros individuales.
  static const keptDays = 30;

  /// Días de actividad que se recuerdan para la racha.
  static const maxArchivedDays = 800;

  final int days;

  /// Completadas y canceladas cuyo cierre ya superó el período de conservación.
  List<Task> expired(Iterable<Task> tasks, DateTime now) {
    final limit = now.subtract(Duration(days: days));
    return tasks.where((task) {
      if (!task.statsRecorded) return false;
      final closedAt = task.isCompleted
          ? task.completedAt
          : task.resolution == TaskResolution.cancelled
          ? task.resolvedAt
          : null;
      return closedAt != null && closedAt.isBefore(limit);
    }).toList();
  }

  /// Días de actividad de los registros que se van a borrar, para que la racha
  /// no los pierda.
  List<String> archivedDays(List<String> existing, Iterable<Task> removed) {
    final days = {
      ...existing,
      for (final task in removed)
        if (task.isCompleted && task.completedAt != null) DailyLog.keyFor(task.completedAt!),
    }.toList()..sort();
    return days.length <= maxArchivedDays ? days : days.sublist(days.length - maxArchivedDays);
  }
}
