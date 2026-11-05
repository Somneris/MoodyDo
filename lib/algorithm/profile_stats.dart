// Qué hace: Resume tareas, memoria y registros diarios en las estadísticas del
//   Perfil, indicando si hay datos suficientes.
// Usado por: algorithm/insights.dart, screens/profile_screen.dart
// Depende de: models/category.dart, models/daily_log.dart, models/task.dart,
//   models/user_profile.dart
// Notas: Dart puro. Las jornadas usan la hora en que se terminó la actividad; nada
//   se inventa.
import '../models/category.dart';
import '../models/daily_log.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

/// Jornadas del día para las estadísticas.
enum DayPart {
  morning('Mañana', 6, 12),
  afternoon('Tarde', 12, 18),
  night('Noche', 18, 24),
  lateNight('Madrugada', 0, 6);

  const DayPart(this.label, this.startHour, this.endHour);

  final String label;
  final int startHour;
  final int endHour;

  static DayPart ofHour(int hour) =>
      values.firstWhere((part) => hour >= part.startHour && hour < part.endHour);
}

/// Una semana de la evolución del cumplimiento.
class WeekPoint {
  const WeekPoint({required this.start, required this.completed, required this.notDone});

  final DateTime start;
  final int completed;
  final int notDone;

  int get decided => completed + notDone;

  /// `null` si esa semana no hubo resultados.
  double? get rate => decided == 0 ? null : completed / decided;
}

/// Tiempo de una categoría frente al que el usuario quisiera dedicarle.
class CategoryShare {
  const CategoryShare({
    required this.name,
    required this.minutes,
    required this.completed,
    required this.realPercent,
    required this.desiredPercent,
  });

  final String name;
  final double minutes;
  final int completed;
  final double realPercent;
  final double? desiredPercent;

  double get gap => (desiredPercent ?? realPercent) - realPercent;
}

/// Actividades completadas en una jornada: esta semana y en 30 días.
class PartCount {
  const PartCount({required this.part, required this.week, required this.month});

  final DayPart part;
  final int week;
  final int month;
}

/// Cumplimiento según la energía reportada ese día.
class EnergyBand {
  const EnergyBand({required this.label, required this.days, required this.completed});

  final String label;
  final int days;
  final int completed;

  double get averagePerDay => days == 0 ? 0 : completed / days;
}

/// Lo que los datos reales permiten decir del usuario. Si no hay suficientes
/// registros, cada bloque lo indica para no inventar nada.
///
/// El tiempo por jornada se calcula con `completedAt`, es decir cuándo se hizo la
/// actividad, no cuándo estaba planificada. Las cifras por semana y por 30 días
/// salen de los registros individuales, que se conservan 30 días; los totales, de
/// la memoria agregada, que no se borra.
class ProfileStats {
  ProfileStats._({
    required this.completed,
    required this.notDone,
    required this.totalMinutes,
    required this.weeks,
    required this.shares,
    required this.weekShares,
    required this.parts,
    required this.partByCategory,
    required this.energyPoints,
    required this.energyBands,
    required this.satisfactionSamples,
    required this.averageSatisfaction,
    required this.averageExpected,
    required this.bestPeriod,
    required this.bestPeriodRate,
    required this.bestPeriodSamples,
  });

  /// Registros mínimos para mostrar un patrón.
  static const minSamples = 3;

  /// Tiempo mínimo de la semana para comparar su reparto, en minutos.
  static const minWeekMinutes = 120.0;

  final int completed;
  final int notDone;
  final double totalMinutes;
  final List<WeekPoint> weeks;

  /// Reparto histórico, de la categoría con más tiempo a la que menos.
  final List<CategoryShare> shares;

  /// Reparto de los últimos 7 días.
  final List<CategoryShare> weekShares;
  final List<PartCount> parts;

  /// Jornada más activa de cada categoría en 30 días, con muestra suficiente.
  final Map<String, DayPart> partByCategory;

  /// Energía reportada, del día más antiguo al más reciente (últimos 14).
  final List<DailyLog> energyPoints;
  final List<EnergyBand> energyBands;
  final int satisfactionSamples;
  final double? averageSatisfaction;
  final double? averageExpected;

  /// Franja declarada o no con mejor cumplimiento histórico.
  final String? bestPeriod;
  final double? bestPeriodRate;
  final int bestPeriodSamples;

  double? get completionRate {
    final decided = completed + notDone;
    return decided == 0 ? null : completed / decided;
  }

  double? get averageMinutes => completed == 0 || totalMinutes == 0 ? null : totalMinutes / completed;

  bool get hasEvolution => weeks.where((week) => week.rate != null).length >= 2;
  bool get hasShares => shares.isNotEmpty && totalMinutes > 0;
  bool get hasParts => parts.fold<int>(0, (sum, part) => sum + part.month) >= minSamples;
  bool get hasEnergy => energyPoints.length >= minSamples;
  bool get hasEnergyBands => energyBands.where((band) => band.days >= 2).length >= 2;
  bool get hasSatisfaction => satisfactionSamples >= minSamples;

  DayPart? get busiestPartWeek => _busiest((part) => part.week);
  DayPart? get busiestPartMonth => _busiest((part) => part.month);

  DayPart? _busiest(int Function(PartCount) count) {
    PartCount? best;
    for (final part in parts) {
      if (count(part) > 0 && (best == null || count(part) > count(best))) best = part;
    }
    return best?.part;
  }

  /// Categorías que reciben claramente menos de lo que el usuario quisiera.
  List<CategoryShare> get underserved =>
      hasShares && completed >= minSamples ? shares.where((share) => share.gap >= 10).toList() : const [];

  factory ProfileStats.compute({
    required Iterable<Task> tasks,
    required UserProfile profile,
    required List<DailyLog> logs,
    required DateTime now,
  }) {
    final history = profile.history;
    final all = tasks.toList();
    final done = all.where((task) => task.isCompleted && task.completedAt != null && !task.completedAt!.isAfter(now)).toList();
    final today = DateTime(now.year, now.month, now.day);
    final weekLimit = today.subtract(const Duration(days: 6));
    final monthLimit = today.subtract(const Duration(days: 29));

    // Totales: la memoria incluye lo ya borrado por la retención.
    final completed = history.categoryStats.fold<int>(0, (sum, entry) => sum + entry.completed);
    final notDone = history.categoryStats.fold<int>(0, (sum, entry) => sum + entry.notDone);
    final total = history.categoryStats.fold<double>(0, (sum, entry) => sum + entry.investedMinutes);

    // Evolución: las últimas cuatro semanas, de lunes a domingo.
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final weeks = <WeekPoint>[
      for (var i = 3; i >= 0; i--)
        () {
          final start = monday.subtract(Duration(days: 7 * i));
          final end = start.add(const Duration(days: 7));
          bool inWeek(DateTime? moment) => moment != null && !moment.isBefore(start) && moment.isBefore(end);
          return WeekPoint(
            start: start,
            completed: done.where((task) => inWeek(task.completedAt)).length,
            notDone: all.where((task) => task.resolution == TaskResolution.notDone && inWeek(task.resolvedAt)).length,
          );
        }(),
    ];

    // Reparto histórico frente al deseado.
    double? desiredFor(String name) {
      final key = name.trim().toLowerCase();
      for (final category in profile.categories) {
        if (!category.archived && category.name.trim().toLowerCase() == key) {
          return category.sharePercent.toDouble();
        }
      }
      return null;
    }

    final shares = <CategoryShare>[
      for (final entry in history.categoryStats)
        if (entry.investedMinutes > 0 || desiredFor(entry.category) != null)
          CategoryShare(
            name: entry.category,
            minutes: entry.investedMinutes,
            completed: entry.completed,
            realPercent: total == 0 ? 0 : entry.investedMinutes / total * 100,
            desiredPercent: desiredFor(entry.category),
          ),
      // Las categorías elegidas que aún no reciben tiempo también cuentan.
      for (final category in profile.categories)
        if (!category.archived &&
            !history.categoryStats.any((entry) => entry.category.trim().toLowerCase() == category.name.trim().toLowerCase()))
          CategoryShare(
            name: category.name,
            minutes: 0,
            completed: 0,
            realPercent: 0,
            desiredPercent: category.sharePercent.toDouble(),
          ),
    ]..sort((a, b) => b.minutes.compareTo(a.minutes));

    // Reparto de la última semana.
    final weekMinutes = <String, double>{};
    for (final task in done) {
      final name = task.category?.trim();
      if (name == null || name.isEmpty || task.completedAt!.isBefore(weekLimit)) continue;
      weekMinutes[name] = (weekMinutes[name] ?? 0) + (task.actualDurationMinutes ?? task.durationMinutes ?? 0);
    }
    final weekTotal = weekMinutes.values.fold<double>(0, (sum, value) => sum + value);
    final weekShares = weekTotal < minWeekMinutes
        ? const <CategoryShare>[]
        : ([
            for (final entry in weekMinutes.entries)
              CategoryShare(
                name: entry.key,
                minutes: entry.value,
                completed: done.where((task) => task.category?.trim() == entry.key && !task.completedAt!.isBefore(weekLimit)).length,
                realPercent: entry.value / weekTotal * 100,
                desiredPercent: desiredFor(entry.key),
              ),
          ]..sort((a, b) => b.minutes.compareTo(a.minutes)));

    // Jornadas: cuándo se hizo de verdad.
    final recent = done.where((task) => !task.completedAt!.isBefore(monthLimit)).toList();
    final parts = [
      for (final part in DayPart.values)
        PartCount(
          part: part,
          week: recent.where((task) => DayPart.ofHour(task.completedAt!.hour) == part && !task.completedAt!.isBefore(weekLimit)).length,
          month: recent.where((task) => DayPart.ofHour(task.completedAt!.hour) == part).length,
        ),
    ];
    final partByCategory = <String, DayPart>{};
    final byCategory = <String, Map<DayPart, int>>{};
    for (final task in recent) {
      final name = task.category?.trim();
      if (name == null || name.isEmpty) continue;
      final counts = byCategory.putIfAbsent(name, () => {});
      final part = DayPart.ofHour(task.completedAt!.hour);
      counts[part] = (counts[part] ?? 0) + 1;
    }
    byCategory.forEach((name, counts) {
      final samples = counts.values.fold<int>(0, (sum, value) => sum + value);
      if (samples < minSamples) return;
      partByCategory[name] = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    });

    // Energía.
    final reported = logs.where((log) => log.energy != null).toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    final energyPoints = reported.length <= 14 ? reported : reported.sublist(reported.length - 14);
    final bands = <String, (int, int)>{'Alta': (0, 0), 'Media': (0, 0), 'Baja': (0, 0)};
    for (final log in reported) {
      final energy = log.energy!;
      final label = energy >= 66 ? 'Alta' : (energy >= 33 ? 'Media' : 'Baja');
      final count = done.where((task) => DailyLog.keyFor(task.completedAt!) == log.dateKey).length;
      final (days, tasksDone) = bands[label]!;
      bands[label] = (days + 1, tasksDone + count);
    }

    // Satisfacción registrada tras completar.
    final rated = done.where((task) => task.actualSatisfaction != null).toList();
    final expected = rated.where((task) => task.satisfaction != null).toList();

    // Mejor franja: cumplidas frente a incumplidas en la memoria.
    final totals = <String, (int, int)>{};
    for (final entry in history.categoryStats) {
      entry.completedByPeriod.forEach((period, count) {
        final (ok, missed) = totals[period] ?? (0, 0);
        totals[period] = (ok + count, missed);
      });
      entry.missedByPeriod.forEach((period, count) {
        final (ok, missed) = totals[period] ?? (0, 0);
        totals[period] = (ok, missed + count);
      });
    }
    String? bestPeriod;
    double? bestRate;
    var bestSamples = 0;
    totals.forEach((period, value) {
      final (ok, missed) = value;
      final samples = ok + missed;
      if (samples < minSamples) return;
      final rate = ok / samples;
      if (bestRate == null || rate > bestRate! || (rate == bestRate && samples > bestSamples)) {
        bestPeriod = period;
        bestRate = rate;
        bestSamples = samples;
      }
    });

    return ProfileStats._(
      completed: completed,
      notDone: notDone,
      totalMinutes: total,
      weeks: weeks,
      shares: shares,
      weekShares: weekShares,
      parts: parts,
      partByCategory: partByCategory,
      energyPoints: energyPoints,
      energyBands: [
        for (final entry in bands.entries)
          EnergyBand(label: entry.key, days: entry.value.$1, completed: entry.value.$2),
      ],
      satisfactionSamples: rated.length,
      averageSatisfaction: rated.isEmpty
          ? null
          : rated.fold<int>(0, (sum, task) => sum + task.actualSatisfaction!) / rated.length,
      averageExpected: expected.isEmpty
          ? null
          : expected.fold<int>(0, (sum, task) => sum + task.satisfaction!) / expected.length,
      bestPeriod: bestPeriod,
      bestPeriodRate: bestRate,
      bestPeriodSamples: bestSamples,
    );
  }

  /// Etiqueta legible de una franja de la memoria.
  static String periodLabel(String? name) {
    for (final period in ProductivePeriod.values) {
      if (period.name == name) return period.label;
    }
    return '—';
  }
}

/// Totales de la memoria por tipo de descanso, para el Perfil.
int totalRestMinutes(List<RestStats> rests) => rests.fold(0, (sum, entry) => sum + entry.totalMinutes);
