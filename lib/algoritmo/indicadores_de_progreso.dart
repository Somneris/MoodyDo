// Qué hace: Indicadores del Perfil con las actividades que los justifican: calidad
//   de planificación, semana, mejor día, reparto, días y franjas.
// Usado por: algoritmo/conclusiones.dart, algoritmo/racha_y_logros.dart,
//   estado/controlador_de_la_app.dart,
//   pantallas/progreso/componentes/resumen_de_calidad.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: algoritmo/${deleted.length} ${deleted.length == 1 ? ,
//   algoritmo/${notDone.length} no ${notDone.length == 1 ? ,
//   algoritmo/${rescheduled.length} ${rescheduled.length == 1 ? ,
//   modelos/actividad.dart, modelos/perfil.dart
// Notas: Dart puro. Mira los últimos 30 días (se conservan 60 para comparar con los
//   anteriores) los registros individuales.
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';

/// Ventana de los indicadores que miran hacia atrás: los registros
/// individuales se conservan 30 días.
const kIndicatorDays = 30;

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

/// Qué tan bien se ajustó lo planificado a lo que ocurrió en los últimos 30
/// días. Cuenta como "según lo planificado" lo que se completó sin moverse.
class PlanningQuality {
  const PlanningQuality({
    required this.onPlan,
    required this.rescheduled,
    required this.notDone,
    required this.deleted,
  });

  /// Completadas en su horario original.
  final List<Task> onPlan;

  /// Movidas antes o después de incumplirlas (aún abiertas o ya cerradas).
  final List<Task> rescheduled;

  /// Marcadas como no realizadas.
  final List<Task> notDone;

  /// Eliminadas teniendo un horario.
  final List<ActivityRecord> deleted;

  int get total => onPlan.length + rescheduled.length + notDone.length + deleted.length;

  /// `null` sin actividades planificadas que evaluar.
  double? get rate => total == 0 ? null : onPlan.length / total;

  /// El valor en palabras: muy bien, bien, mejorable, regular o no muy bien.
  String? get label {
    final value = rate;
    if (value == null) return null;
    if (value >= 0.85) return 'Muy bien';
    if (value >= 0.70) return 'Bien';
    if (value >= 0.55) return 'Mejorable';
    if (value >= 0.40) return 'Regular';
    return 'No muy bien';
  }

  /// La categoría y la franja donde más se mueve o no se cumple, si hay al
  /// menos dos casos.
  (String, ProductivePeriod)? get hardest {
    final counts = <(String, ProductivePeriod), int>{};
    for (final task in [...rescheduled, ...notDone]) {
      final start = task.originalScheduledStart ?? task.scheduledStart;
      if (task.category == null || start == null) continue;
      final key = (task.category!, ProductivePeriod.ofHour(start.hour));
      counts[key] = (counts[key] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    final top = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return top.value >= 2 ? top.key : null;
  }

  /// Resumen que informa: por qué tiene ese valor, con sus cifras.
  String get summary {
    if (total == 0) return 'Aún no hay actividades planificadas que evaluar.';
    final parts = <String>[
      'Cumpliste ${onPlan.length} de $total en su horario (${(rate! * 100).round()} %).',
      if (rescheduled.isNotEmpty) '${rescheduled.length} ${rescheduled.length == 1 ? 'la moviste' : 'las moviste'}.',
      if (notDone.isNotEmpty) '${notDone.length} no ${notDone.length == 1 ? 'la hiciste' : 'las hiciste'}.',
      if (deleted.isNotEmpty) '${deleted.length} ${deleted.length == 1 ? 'la eliminaste' : 'las eliminaste'}.',
    ];
    final hard = hardest;
    if (hard != null) parts.add('Lo que más te cuesta: ${hard.$1} ${hard.$2.label.toLowerCase()}.');
    return parts.join(' ');
  }
}

/// Cumplimiento de la semana en curso (lunes a hoy).
class WeeklyCompletion {
  const WeeklyCompletion({required this.start, required this.completed, required this.pending});

  final DateTime start;
  final List<Task> completed;

  /// Lo que estaba para esta semana y no se completó.
  final List<Task> pending;

  int get total => completed.length + pending.length;
  double? get rate => total == 0 ? null : completed.length / total;

  /// Completadas por día, para ver en qué días se cumplieron.
  Map<DateTime, List<Task>> get byDay {
    final days = <DateTime, List<Task>>{};
    for (final task in completed) {
      days.putIfAbsent(_day(task.completedAt!), () => []).add(task);
    }
    return Map.fromEntries(days.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  }
}

/// Reparto real del tiempo de una categoría frente al deseado.
class CategoryShare {
  const CategoryShare({
    required this.name,
    required this.minutes,
    required this.realPercent,
    required this.desiredPercent,
    required this.tasks,
  });

  final String name;
  final double minutes;
  final double realPercent;
  final double? desiredPercent;
  final List<Task> tasks;

  /// Diferencia en puntos: positiva si dedicó más de lo previsto.
  double? get difference => desiredPercent == null ? null : realPercent - desiredPercent!;
}

/// Lo que se muestra en el Perfil, siempre con las actividades que lo
/// justifican. Nada se inventa: sin datos, las listas quedan vacías.
class ProfileIndicators {
  ProfileIndicators._({
    required this.quality,
    required this.weekly,
    required this.bestDay,
    required this.bestDayTasks,
    required this.shares,
    required this.sharesAreWeekly,
    required this.completed,
    required this.byWeekday,
    required this.byPeriod,
    required this.declaredPeriods,
    required this.outOfHours,
  });

  final PlanningQuality quality;
  final WeeklyCompletion weekly;

  /// Día con más actividades completadas entre los registros conservados.
  final DateTime? bestDay;
  final List<Task> bestDayTasks;

  /// Reparto por categoría (esta semana o, si aún no hay, los últimos 30 días).
  final List<CategoryShare> shares;
  final bool sharesAreWeekly;

  /// Completadas en los últimos 30 días.
  final List<Task> completed;

  /// Completadas por día de la semana (1 = lunes).
  final Map<int, List<Task>> byWeekday;

  /// Completadas según la franja en que se terminaron.
  final Map<ProductivePeriod, List<Task>> byPeriod;
  final Set<ProductivePeriod> declaredPeriods;

  /// Agendadas en sueño o en una rutina en los últimos 30 días.
  final List<ActivityRecord> outOfHours;

  /// Reprogramadas y eliminadas: las mismas listas que la calidad.
  List<Task> get rescheduled => quality.rescheduled;
  List<ActivityRecord> get deleted => quality.deleted;

  /// Día de la semana con más completadas, si hay al menos 3 en total.
  int? get busiestWeekday {
    if (completed.length < 3) return null;
    return byWeekday.entries.reduce((a, b) => b.value.length > a.value.length ? b : a).key;
  }

  /// Franja en que más se completa, si hay al menos 3.
  ProductivePeriod? get realBestPeriod {
    if (completed.length < 3 || byPeriod.isEmpty) return null;
    return byPeriod.entries.reduce((a, b) => b.value.length > a.value.length ? b : a).key;
  }

  /// Porcentaje de completadas que cayó en las franjas declaradas.
  double? get insideDeclaredRate {
    if (declaredPeriods.isEmpty || completed.length < 3) return null;
    final inside = declaredPeriods.fold<int>(0, (sum, period) => sum + (byPeriod[period]?.length ?? 0));
    return inside / completed.length;
  }

  factory ProfileIndicators.compute({
    required Iterable<Task> tasks,
    required UserProfile profile,
    required DateTime now,
    bool month = true,
  }) {
    final all = tasks.where((task) => !task.isNote).toList();
    final today = _day(now);
    final since = today.subtract(const Duration(days: kIndicatorDays - 1));
    bool recent(DateTime? moment) => moment != null && !moment.isBefore(since) && !moment.isAfter(now);

    // Calidad de planificación: los últimos 30 días o desde el lunes.
    final qualitySince = month ? since : today.subtract(Duration(days: today.weekday - 1));
    bool inPeriod(DateTime? moment) => recent(moment) && !moment!.isBefore(qualitySince);
    final onPlan = <Task>[];
    final rescheduled = <Task>[];
    final notDone = <Task>[];
    for (final task in all) {
      final planned = task.originalScheduledStart ?? task.scheduledStart ?? task.scheduledDate;
      if (planned == null) continue;
      final moved = task.rescheduleCount > 0 || task.reagendaCount > 0;
      if (moved && (inPeriod(planned) || inPeriod(task.scheduledStart) || (month && task.isActive))) {
        rescheduled.add(task);
      } else if (task.resolution == TaskResolution.notDone && inPeriod(task.resolvedAt ?? planned)) {
        notDone.add(task);
      } else if (task.isCompleted && inPeriod(task.completedAt)) {
        onPlan.add(task);
      }
    }
    final deleted = profile.history.deletedLog.where((record) => record.scheduledAt != null && inPeriod(record.at)).toList();

    // Semana en curso.
    final monday = today.subtract(Duration(days: today.weekday - 1));
    bool thisWeek(DateTime? moment) => moment != null && !moment.isBefore(monday) && !moment.isAfter(now);
    final weekCompleted = all.where((task) => task.isCompleted && thisWeek(task.completedAt)).toList();
    final weekPending = all
        .where((task) => task.isActive && task.scheduledDate != null && thisWeek(task.scheduledDate) && !_day(task.scheduledDate!).isAfter(today))
        .toList();

    // Mejor día.
    final completed = all.where((task) => task.isCompleted && recent(task.completedAt)).toList()
      ..sort((a, b) => a.completedAt!.compareTo(b.completedAt!));
    final perDay = <DateTime, List<Task>>{};
    for (final task in all.where((task) => task.isCompleted && task.completedAt != null && !task.completedAt!.isAfter(now))) {
      perDay.putIfAbsent(_day(task.completedAt!), () => []).add(task);
    }
    MapEntry<DateTime, List<Task>>? best;
    for (final entry in perDay.entries) {
      if (best == null || entry.value.length > best.value.length || (entry.value.length == best.value.length && entry.key.isAfter(best.key))) {
        best = entry;
      }
    }

    // Reparto por categoría frente al deseado.
    List<CategoryShare> sharesOf(Iterable<Task> done) {
      final byCategory = <String, List<Task>>{};
      for (final task in done) {
        final name = task.category?.trim();
        if (name == null || name.isEmpty) continue;
        byCategory.putIfAbsent(name, () => []).add(task);
      }
      double minutesOf(Task task) => (task.actualDurationMinutes ?? task.durationMinutes ?? 0).toDouble();
      final total = byCategory.values.expand((list) => list).fold<double>(0, (sum, task) => sum + minutesOf(task));
      double? desired(String name) {
        for (final category in profile.categories) {
          if (!category.archived && category.name.trim().toLowerCase() == name.toLowerCase()) return category.sharePercent.toDouble();
        }
        return null;
      }

      final names = {
        ...byCategory.keys,
        for (final category in profile.categories)
          if (!category.archived) category.name,
      };
      return [
        for (final name in names)
          () {
            final list = byCategory[name] ?? const <Task>[];
            final minutes = list.fold<double>(0, (sum, task) => sum + minutesOf(task));
            return CategoryShare(
              name: name,
              minutes: minutes,
              realPercent: total == 0 ? 0 : minutes / total * 100,
              desiredPercent: desired(name),
              tasks: list,
            );
          }(),
      ]..sort((a, b) => b.minutes.compareTo(a.minutes));
    }

    final weekShares = sharesOf(weekCompleted);
    final weekly = weekShares.any((share) => share.minutes > 0);

    final byWeekday = {for (var day = 1; day <= 7; day++) day: <Task>[]};
    final byPeriod = <ProductivePeriod, List<Task>>{};
    for (final task in completed) {
      byWeekday[task.completedAt!.weekday]!.add(task);
      byPeriod.putIfAbsent(ProductivePeriod.ofHour(task.completedAt!.hour), () => []).add(task);
    }

    return ProfileIndicators._(
      quality: PlanningQuality(onPlan: onPlan, rescheduled: rescheduled, notDone: notDone, deleted: deleted),
      weekly: WeeklyCompletion(start: monday, completed: weekCompleted, pending: weekPending),
      bestDay: best?.key,
      bestDayTasks: best?.value ?? const [],
      shares: weekly ? weekShares : sharesOf(completed),
      sharesAreWeekly: weekly,
      completed: completed,
      byWeekday: byWeekday,
      byPeriod: byPeriod,
      declaredPeriods: profile.productivePeriods,
      outOfHours: profile.history.outOfHoursLog.where((record) => recent(record.at)).toList(),
    );
  }
}

/// Lo completado de lo planificado en un tramo.
typedef PeriodCount = ({DateTime from, DateTime to, int done, int total});

/// Este periodo (la semana en curso o los últimos 30 días) y el mismo tramo del
/// anterior.
(PeriodCount, PeriodCount) periodComparison(Iterable<Task> tasks, DateTime now, {required bool month}) {
  final today = _day(now);
  final start = month ? DateTime(today.year, today.month, today.day - 29) : DateTime(today.year, today.month, today.day - (today.weekday - 1));
  final length = month ? 30 : 7;
  PeriodCount count(DateTime from, DateTime to) {
    final planned = [
      for (final task in tasks)
        if (!task.isNote && task.scheduledDate != null && task.resolution != TaskResolution.cancelled && !task.scheduledDate!.isBefore(from) && !_day(task.scheduledDate!).isAfter(to)) task,
    ];
    return (from: from, to: to, done: planned.where((task) => task.isCompleted).length, total: planned.length);
  }

  DateTime back(DateTime day) => DateTime(day.year, day.month, day.day - length);
  // Hasta ayer: lo de hoy todavía puede hacerse.
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  final end = yesterday.isBefore(start) ? today : yesterday;
  return (count(start, end), count(back(start), back(end)));
}

/// Cuánto cambió el cumplimiento, en puntos, frente al mismo tramo de la semana
/// pasada (o los 30 días anteriores). `null` si no hay con qué comparar.
int? compareWithBefore(Iterable<Task> tasks, DateTime now, {required bool month}) {
  final (current, before) = periodComparison(tasks, now, month: month);
  if (current.total < 3 || before.total < 3) return null;
  return ((current.done / current.total - before.done / before.total) * 100).round();
}
