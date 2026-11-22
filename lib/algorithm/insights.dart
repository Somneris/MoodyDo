// Qué hace: Convierte la memoria en recomendaciones breves para el Perfil, cada una
//   con los datos de los que sale.
// Usado por: algorithm/algorithm_topics.dart, pantallas/s08_listas/categoria.dart,
//   pantallas/s09_progreso/partes.dart, pantallas/s09_progreso/progreso.dart,
//   pantallas/s10_cuenta/como_funciona.dart
// Depende de: algorithm/category_memory.dart, algorithm/profile_indicators.dart,
//   models/category.dart, models/user_profile.dart
// Notas: Dart puro. Describe lo observado sin afirmar causas y calla si la muestra
//   es insuficiente.
import 'category_memory.dart';
import '../models/category.dart';
import '../models/user_profile.dart';
import 'profile_indicators.dart';

class Insight {
  const Insight({required this.text, required this.evidence, this.category, this.good = false});

  final String text;

  /// Algo que va bien (un logro), no algo que conviene mejorar.
  final bool good;

  /// Datos de origen, para que el usuario pueda comprobar la conclusión.
  final String evidence;
  final String? category;
}

class InsightEngine {
  const InsightEngine();

  /// Registros mínimos para sacar una conclusión.
  static const minSamples = CategoryMemory.minPatternSamples;

  /// Error relativo por debajo del cual la estimación se considera buena.
  static const accurateRatio = 0.10;
  static const underestimateRatio = 0.15;

  List<Insight> forProfile(UserProfile profile, {ProfileIndicators? indicators}) => [
    if (indicators != null) ...forIndicators(indicators),
    for (final stats in profile.history.categoryStats) ...forCategory(stats),
    ?_hardPeriod(profile),
    ?_productiveMismatch(profile),
  ];

  /// Tiempo mínimo de la semana para comparar su reparto, en minutos.
  static const minWeekMinutes = 120.0;

  /// Agendadas fuera de horario en 30 días desde las que se sugiere revisar.
  static const outOfHoursPattern = 3;

  /// Observaciones sobre el reparto del tiempo y el horario, con los datos del
  /// Perfil.
  List<Insight> forIndicators(ProfileIndicators indicators) {
    final result = <Insight>[];
    final weekMinutes = indicators.shares.fold<double>(0, (sum, share) => sum + share.minutes);
    if (indicators.sharesAreWeekly && weekMinutes >= minWeekMinutes) {
      for (final share in indicators.shares) {
        final difference = share.difference;
        if (difference == null) continue;
        final lower = share.name.toLowerCase();
        final points = difference.abs().round();
        if (difference >= 10) {
          result.add(
            Insight(
              text: 'Esta semana dedicaste un $points % más a $lower de lo que habías previsto.',
              evidence: '${share.realPercent.round()} % de tu tiempo; querías ${share.desiredPercent!.round()} %.',
              category: share.name,
            ),
          );
        } else if (difference <= -10) {
          result.add(
            Insight(
              text: 'Esta semana dedicaste un $points % menos a $lower de lo que habías previsto.',
              evidence: '${share.realPercent.round()} % de tu tiempo; querías ${share.desiredPercent!.round()} %.',
              category: share.name,
            ),
          );
        }
      }
    }
    final shares = indicators.shares;
    if (indicators.completed.length >= minSamples && shares.isNotEmpty && shares.first.realPercent >= 60) {
      final top = shares.first;
      result.add(
        Insight(
          text: 'Tu tiempo está favoreciendo a ${top.name.toLowerCase()} sobre las demás categorías.',
          evidence: '${top.realPercent.round()} % de tu tiempo registrado.',
          category: top.name,
        ),
      );
    }
    final outside = indicators.outOfHours;
    if (outside.length >= outOfHoursPattern) {
      final sleep = outside.where((record) => record.reason == 'sleep').length;
      result.add(
        Insight(
          text: sleep * 2 >= outside.length
              ? 'Has agendado varias actividades en tu horario de sueño. ¿Sigue siendo tu horario real?'
              : 'Has agendado varias actividades encima de tus rutinas. ¿Conviene revisarlas?',
          evidence: '${outside.length} en los últimos 30 días ($sleep en horario de sueño).',
        ),
      );
    }
    return result;
  }

  /// Una franja donde se incumple con frecuencia, sumando todas las categorías.
  Insight? _hardPeriod(UserProfile profile) {
    final completed = <String, int>{};
    final missed = <String, int>{};
    for (final stats in profile.history.categoryStats) {
      stats.completedByPeriod.forEach((period, count) => completed[period] = (completed[period] ?? 0) + count);
      stats.missedByPeriod.forEach((period, count) => missed[period] = (missed[period] ?? 0) + count);
    }
    String? worst;
    var worstRate = 0.0;
    var worstTotal = 0;
    missed.forEach((period, count) {
      final total = count + (completed[period] ?? 0);
      if (total < minSamples) return;
      final rate = count / total;
      if (rate >= 0.4 && rate > worstRate) {
        worst = period;
        worstRate = rate;
        worstTotal = total;
      }
    });
    if (worst == null) return null;
    return Insight(
      text: 'Te ha costado cumplir lo planificado ${_periodPhrase(worst!)}.',
      evidence: '${missed[worst]} sin hacer de $worstTotal en esa franja.',
    );
  }

  List<Insight> forCategory(CategoryStats stats) {
    final name = stats.category;
    final lower = name.toLowerCase();
    final result = <Insight>[];

    if (stats.durationSamples >= minSamples) {
      final mean = stats.meanErrorMinutes!;
      final estimated = stats.averageEstimatedMinutes!;
      final actual = stats.averageActualMinutes!;
      final ratio = estimated == 0 ? 0 : mean / estimated;
      final evidence = '${stats.durationSamples} tareas: estimas ${estimated.round()} min y tardas ${actual.round()} min en promedio.';
      if (ratio.abs() <= accurateRatio) {
        result.add(Insight(text: 'Sueles calcular bien la duración de tus tareas de $lower.', good: true, evidence: evidence, category: name));
      } else if (ratio >= underestimateRatio) {
        result.add(Insight(text: 'Tus tareas de $lower suelen necesitar más tiempo del que estimas.', evidence: evidence, category: name));
      }
    }

    final records = stats.outcomes + stats.rescheduled;
    if (records >= minSamples && stats.rescheduled / records >= CategoryMemory.reschedulePatternRate) {
      result.add(
        Insight(
          text: 'Tus tareas de $lower se reprograman con frecuencia.',
          evidence: '${stats.rescheduled} reprogramaciones en $records registros.',
          category: name,
        ),
      );
    }

    final decided = stats.completed + stats.notDone;
    if (decided >= minSamples && stats.notDone / decided >= 0.3) {
      result.add(
        Insight(
          text: 'Varias tareas de $lower se quedan sin hacer. Quizá ayude darles menos o más tiempo.',
          evidence: '${stats.notDone} sin hacer de $decided.',
          category: name,
        ),
      );
    }

    final best = stats.bestPeriod;
    final total = stats.completedByPeriod.values.fold<int>(0, (sum, count) => sum + count);
    if (best != null && total >= minSamples && stats.completedByPeriod[best]! / total >= 0.5) {
      result.add(
        Insight(
          text: 'Sueles cumplir tus tareas de $lower ${_periodPhrase(best)}.',
          good: true,
          evidence: '${stats.completedByPeriod[best]} de $total completadas en esa franja.',
          category: name,
        ),
      );
    }

    final responses = stats.energyGood + stats.energySame + stats.energyTired;
    if (responses >= minSamples && stats.energyTired / responses >= 0.5) {
      result.add(
        Insight(
          text: 'Tras tareas de $lower sueles responder que estás cansado.',
          evidence: '${stats.energyTired} de $responses respuestas. Es una coincidencia observada, no una causa.',
          category: name,
        ),
      );
    }
    return result;
  }

  /// La conducta contradice repetidamente las franjas declaradas. Solo sugiere
  /// revisarlas: nunca cambia el perfil.
  Insight? _productiveMismatch(UserProfile profile) {
    final declared = profile.productivePeriods.map((period) => period.name).toSet();
    if (declared.isEmpty) return null;
    var inside = 0;
    var outside = 0;
    for (final stats in profile.history.categoryStats) {
      stats.completedByPeriod.forEach((period, count) {
        if (declared.contains(period)) {
          inside += count;
        } else {
          outside += count;
        }
      });
    }
    final total = inside + outside;
    if (total < minSamples * 2 || inside / total >= 0.25) return null;
    return Insight(
      text: 'Cumples más fuera de las franjas productivas que elegiste. ¿Quieres revisarlas?',
      evidence: '$outside de $total tareas completadas fuera de esas franjas.',
    );
  }

  static String _periodPhrase(String period) => switch (period) {
    'earlyMorning' => 'temprano en la mañana',
    'morning' => 'durante la mañana',
    'afterNoon' => 'después del mediodía',
    'afternoon' => 'durante la tarde',
    'night' => 'durante la noche',
    'lateNight' => 'de madrugada',
    _ => 'en esa franja',
  };
}
