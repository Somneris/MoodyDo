import 'dart:math';
import '../models/task.dart';

/// GreetingEngine decide qué frase de encabezado mostrar ("¿Listo para
/// trabajar?"). Hoy elige al azar; cuando exista el algoritmo de
/// planificación, `pick` se reemplaza por una decisión condicionada al
/// estado real del día (energía, cantidad de tareas, hora, racha, etc.)
/// sin tocar la UI que lo consume — por eso ya recibe `DayContext`.
class DayContext {
  const DayContext({
    required this.pendingToday,
    required this.streakDays,
    this.hasOverdue = false,
    this.hasFreeAfternoon = false,
  });

  final int pendingToday;
  final int streakDays;
  final bool hasOverdue;
  final bool hasFreeAfternoon;
}

class GreetingEngine {
  static const List<String> _phrasesGeneric = [
    '¿Listo para trabajar?',
    '¿Empezamos el día?',
    'Vamos con todo hoy',
    'Tu día, a tu ritmo',
    '¿Qué tal si avanzamos?',
  ];

  static const List<String> _phrasesStreak = [
    'Sigues en racha 🔥',
    'No rompas la racha hoy',
  ];

  static const List<String> _phrasesLight = [
    'Hoy pinta tranquilo',
    'Día liviano por delante',
  ];

  /// Selección aleatoria por ahora (Sprint 1). Ya queda cableada para que,
  /// cuando exista el algoritmo real, este método simplemente pese las
  /// listas según `context` en lugar de un Random uniforme.
  static String pick(DayContext context) {
    final rnd = Random();

    if (context.streakDays >= 2 && rnd.nextBool()) {
      return _phrasesStreak[rnd.nextInt(_phrasesStreak.length)];
    }
    if (context.pendingToday <= 1 && rnd.nextBool()) {
      return _phrasesLight[rnd.nextInt(_phrasesLight.length)];
    }
    return _phrasesGeneric[rnd.nextInt(_phrasesGeneric.length)];
  }
}

/// NowSelector decide qué tarjeta mostrar en la sección "Ahora": la tarea
/// que está sucediendo en este momento, o si no hay ninguna, la más
/// próxima/importante. Si tampoco hay nada agendado, la UI debe mostrar el
/// estado "Estás libre".
class NowSelector {
  static Task? currentOrNext(List<Task> tasks, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = tasks.where((t) {
      if (t.scheduledDate == null) return false;
      return t.scheduledDate!.year == n.year &&
          t.scheduledDate!.month == n.month &&
          t.scheduledDate!.day == n.day;
    }).toList();

    if (today.isEmpty) return null;

    // 1) Tarea sucediendo ahora mismo.
    for (final t in today) {
      if (t.scheduledHour == null) continue;
      final start = DateTime(
        n.year,
        n.month,
        n.day,
        t.scheduledHour!,
        t.scheduledMinute ?? 0,
      );
      final end = start.add(Duration(minutes: t.durationMinutes ?? 60));
      if (!n.isBefore(start) && n.isBefore(end)) return t;
    }

    // 2) La más próxima que aún no empieza.
    final upcoming = today.where((t) {
      if (t.scheduledHour == null) return false;
      final start = DateTime(
        n.year,
        n.month,
        n.day,
        t.scheduledHour!,
        t.scheduledMinute ?? 0,
      );
      return start.isAfter(n);
    }).toList()
      ..sort((a, b) {
        final sa = DateTime(n.year, n.month, n.day, a.scheduledHour!, a.scheduledMinute ?? 0);
        final sb = DateTime(n.year, n.month, n.day, b.scheduledHour!, b.scheduledMinute ?? 0);
        return sa.compareTo(sb);
      });

    if (upcoming.isNotEmpty) return upcoming.first;

    // 3) Ninguna con hora: la más importante.
    final sortedByImportance = [...today]
      ..sort((a, b) => (b.importance ?? 0).compareTo(a.importance ?? 0));
    return sortedByImportance.isNotEmpty ? sortedByImportance.first : null;
  }
}
