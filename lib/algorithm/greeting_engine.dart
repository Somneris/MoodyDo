import '../models/task.dart';

/// GreetingEngine decide qué frase de ánimo mostrar bajo la esfera. Es
/// determinista: el mismo contexto y la misma [seed] producen la misma frase,
/// de modo que no cambia al reconstruir la pantalla; tocar la esfera
/// incrementa la semilla para pedir otra.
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
    'Vamos con todo hoy',
    'Tu día, a tu ritmo',
    '¿Qué tal si avanzamos?',
    'Un paso a la vez',
    '¿Empezamos el día?',
  ];

  static const List<String> _phrasesStreak = [
    'Sigues en racha',
    'No rompas la racha hoy',
  ];

  static const List<String> _phrasesLight = [
    'Hoy pinta tranquilo',
    'Día liviano por delante',
  ];

  static String pick(DayContext context, {int seed = 0, String? name}) {
    final options = <String>[
      ..._phrasesGeneric,
      if (context.streakDays >= 2) ..._phrasesStreak,
      if (context.pendingToday <= 1) ..._phrasesLight,
    ];
    final phrase = options[seed % options.length];
    final trimmed = name?.trim();
    if (trimmed == null || trimmed.isEmpty || seed % options.length != 0) {
      return phrase;
    }
    return '$trimmed, ${phrase[0].toLowerCase()}${phrase.substring(1)}';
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
