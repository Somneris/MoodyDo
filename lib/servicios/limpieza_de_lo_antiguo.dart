// Qué hace: Decide qué registros individuales ya cumplieron los 60 días de
//   conservación y qué debe recordar la racha de ellos.
// Usado por: estado/controlador_de_la_app.dart,
//   pantallas/listas/pantallas/lo_que_moody_sabe_de_categoria.dart
// Depende de: modelos/actividad.dart, modelos/registro_diario.dart
// Notas: Dart puro. Lo pendiente, lo no realizado y lo que aún no está en la
//   memoria nunca se selecciona.
import '../modelos/registro_diario.dart';
import '../modelos/actividad.dart';

class RetentionService {
  const RetentionService({this.days = keptDays});

  /// Días que se conservan los registros individuales.
  static const keptDays = 60;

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
