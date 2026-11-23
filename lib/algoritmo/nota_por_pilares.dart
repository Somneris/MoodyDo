// Qué hace: La nota de 0 a 10 de un hueco: cada pilar da puntos fijos según una
//   tabla, para que cada valor esté definido de antemano y se explique suma por
//   suma.
// Usado por: algoritmo/recomendar_lugar.dart, comun/navegacion/flujos.dart,
//   pantallas/como_funciona/componentes/demostraciones_del_recorrido.dart,
//   pantallas/planificar/pantallas/conversacion.dart
// Depende de: algoritmo/curva_de_energia.dart, modelos/actividad.dart,
//   modelos/perfil.dart
// Notas: El pilar 1 (disponibilidad) filtra antes y no suma. Si un pilar no aplica,
//   da la mitad de su máximo a todas las opciones y no decide.
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import 'curva_de_energia.dart';

/// Jornadas del día. Se ajustan a las horas despierto de cada persona.
enum DayPart {
  morning('Mañana', 'en la mañana'),
  afternoon('Tarde', 'en la tarde'),
  night('Noche', 'en la noche');

  const DayPart(this.label, this.phrase);

  final String label;
  final String phrase;

  /// «mañana», «tarde», «noche».
  String get word => label.toLowerCase();
}

/// Un pilar con sus puntos y la frase que los explica.
class PillarPoints {
  const PillarPoints(this.number, this.name, this.points, this.max, this.reason);

  final int number;
  final String name;
  final double points;
  final double max;
  final String reason;
}

/// La nota de un hueco, pilar por pilar.
class PillarScore {
  const PillarScore(this.pillars);

  final List<PillarPoints> pillars;

  /// Suma de los pilares 2 a 9, con un decimal.
  double get total => (pillars.fold<double>(0, (sum, p) => sum + p.points) * 10).round() / 10;

  PillarPoints pillar(int number) => pillars.firstWhere((p) => p.number == number);

  /// «8,2».
  String get label => formatScore(total);
}

/// 8.2 → «8,2».
String formatScore(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

/// Diferencia de nota a partir de la cual otra opción es «claramente mejor».
const kRecommendGap = 1.0;

/// Gasto esperado desde el cual algo es exigente (en puntos de energía).
const kDemandingSpend = 8.0;

/// Mínimo de registros para que el historial de una jornada cuente.
const kHistoryMinimum = 5;

class PillarScorer {
  const PillarScorer();

  /// Jornada de una hora del día.
  static DayPart partOf(DateTime at) {
    final minute = at.hour * 60 + at.minute;
    if (minute < 12 * 60) return DayPart.morning;
    if (minute < 18 * 60) return DayPart.afternoon;
    return DayPart.night;
  }

  static DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  /// Calcula la nota de poner [task] de [start] a [end].
  ///
  /// [earliest] es el inicio del primer hueco posible entre todas las
  /// opciones (para la importancia alta). [requested] es la jornada que pidió
  /// la persona, si pidió una. [history] son todas las actividades, para el
  /// historial de la jornada. [startEnergy] es la energía con la que empieza
  /// ese día y [spentBefore], lo que ya se gastó antes de [start] ese día.
  PillarScore score({
    required Task task,
    required DateTime start,
    required DateTime end,
    required DateTime now,
    required UserProfile profile,
    required Iterable<Task> agenda,
    Iterable<Task> history = const [],
    DateTime? earliest,
    DayPart? requested,
    double startEnergy = 100,
    double spentBefore = 0,
  }) {
    final curve = EnergyCurve(profile);
    final today = _day(now);
    final day = _day(start);
    final daysAway = day.difference(today).inDays;
    final sameDay = agenda.where((other) => other.id != task.id && other.isActive && !other.isNote && other.scheduledDate != null && _day(other.scheduledDate!) == day).toList();

    // 2. Importancia: qué tan pronto.
    final PillarPoints importance;
    switch (task.importance) {
      case 3:
        final first = earliest != null && !start.isAfter(earliest);
        final (points, why) = first
            ? (1.5, 'Importancia alta, primer hueco')
            : daysAway <= 0
            ? (1.2, 'Importancia alta, hoy')
            : daysAway == 1
            ? (0.9, 'Importancia alta, al día siguiente')
            : (0.5, 'Importancia alta, más adelante');
        importance = PillarPoints(2, 'Importancia', points, 1.5, why);
      case 2:
        importance = daysAway <= 1
            ? const PillarPoints(2, 'Importancia', 1.0, 1.5, 'Importancia media, pronto')
            : const PillarPoints(2, 'Importancia', 0.6, 1.5, 'Importancia media, más adelante');
      default:
        importance = const PillarPoints(2, 'Importancia', 0.75, 1.5, 'Importancia baja: no tiene prisa');
    }

    // 3. Fecha límite.
    final deadline = task.deadline;
    final PillarPoints limit;
    if (deadline == null) {
      limit = const PillarPoints(3, 'Fecha límite', 0.5, 1.0, 'Sin fecha límite');
    } else {
      final before = _day(deadline).difference(day).inDays;
      limit = before >= 2
          ? const PillarPoints(3, 'Fecha límite', 1.0, 1.0, 'Con margen antes del límite')
          : before == 1
          ? const PillarPoints(3, 'Fecha límite', 0.6, 1.0, 'El día antes del límite')
          : const PillarPoints(3, 'Fecha límite', 0.3, 1.0, 'El mismo día del límite');
    }

    // 4. La jornada que pidió la persona.
    final part = partOf(start);
    final PillarPoints asked = requested == null
        ? const PillarPoints(4, 'Jornada pedida', 0.75, 1.5, 'No pediste jornada')
        : requested == part
        ? PillarPoints(4, 'Jornada pedida', 1.5, 1.5, 'Es la ${part.word}, la que pediste')
        : PillarPoints(4, 'Jornada pedida', 0, 1.5, 'Pediste la ${requested.word}');

    // 5. Energía que quedaría después del gasto esperado, y las franjas.
    final expected = curve.expectedSpend(task) * _boredFactor(task);
    final left = (curve.at(start, start: startEnergy, spent: spentBefore) - expected).clamp(0, 100).toDouble();
    final (points, word) = left >= 70
        ? (2.0, 'alta')
        : left >= 50
        ? (1.5, 'buena')
        : left >= 35
        ? (1.0, 'media')
        : left >= 15
        ? (0.5, 'baja')
        : (0.0, 'muy baja');
    final focus = curve.inFocus(start);
    final energy = PillarPoints(5, 'Energía y franjas', points + (focus ? 1.0 : 0), 3.0, 'Energía $word (${left.round()} %)${focus ? ' y tu franja' : ''}');

    // 6. No juntar lo exigente.
    bool demanding(Task other) => curve.expectedSpend(other) >= kDemandingSpend;
    bool near(Task other, {required bool before}) {
      final s = other.scheduledStart;
      final e = other.scheduledEnd;
      if (s == null || e == null || other.allDay) return false;
      return before ? !e.isAfter(start) && start.difference(e).inMinutes <= 30 : !s.isBefore(end) && s.difference(end).inMinutes <= 30;
    }

    final heavyBefore = sameDay.any((other) => near(other, before: true) && demanding(other));
    final heavyAfter = sameDay.any((other) => near(other, before: false) && demanding(other));
    final neighbours = heavyBefore && heavyAfter
        ? const PillarPoints(6, 'No juntar lo exigente', 0.25, 1.0, 'Entre dos cosas exigentes')
        : heavyBefore
        ? const PillarPoints(6, 'No juntar lo exigente', 0.5, 1.0, 'Justo después de algo exigente')
        : const PillarPoints(6, 'No juntar lo exigente', 1.0, 1.0, 'Nada exigente justo antes ni después');

    // 7. Carga del día.
    final minutes = sameDay.fold<int>(0, (sum, other) => sum + (other.durationMinutes ?? 0));
    final load = sameDay.length >= 5 || minutes >= 360
        ? PillarPoints(7, 'Carga del día', 0.15, 0.75, 'Día ocupado (${sameDay.length} actividades)')
        : sameDay.length >= 3
        ? PillarPoints(7, 'Carga del día', 0.45, 0.75, 'Día normal (${sameDay.length} actividades)')
        : PillarPoints(7, 'Carga del día', 0.75, 0.75, sameDay.isEmpty ? 'Día libre' : 'Día liviano (${sameDay.length} ${sameDay.length == 1 ? 'actividad' : 'actividades'})');

    // 8. Historial en esa jornada.
    var done = 0;
    var total = 0;
    for (final past in history) {
      final s = past.scheduledStart;
      if (s == null || past.isNote || past.allDay || partOf(s) != part || !s.isBefore(now)) continue;
      if (past.isCompleted) {
        done++;
        total++;
      } else if (past.resolution == TaskResolution.notDone) {
        total++;
      }
    }
    final PillarPoints record;
    if (total < kHistoryMinimum) {
      record = const PillarPoints(8, 'Tu historial', 0.4, 0.75, 'Aún pocos registros');
    } else {
      final rate = done / total;
      final pointsFor = rate >= .7 ? 0.75 : rate >= .4 ? 0.45 : 0.15;
      record = PillarPoints(8, 'Tu historial', pointsFor, 0.75, 'Cumples $done de $total en la ${part.word}');
    }

    // 9. Variedad del día (desempate).
    final category = task.category?.trim().toLowerCase();
    final repeated = category != null && category.isNotEmpty && sameDay.any((other) => other.category?.trim().toLowerCase() == category);
    final variety = repeated
        ? PillarPoints(9, 'Variedad del día', 0.25, 0.5, 'Ya hay ${task.category} ese día')
        : const PillarPoints(9, 'Variedad del día', 0.5, 0.5, 'Ese día no se repite la categoría');

    return PillarScore([importance, limit, asked, energy, neighbours, load, record, variety]);
  }

  /// Lo que aburre gasta más: así la satisfacción entra por la energía.
  static double _boredFactor(Task task) => switch (task.satisfaction) {
    null => 1.0,
    <= 2 => 1.5,
    <= 3 => 1.25,
    _ => 1.0,
  };
}
