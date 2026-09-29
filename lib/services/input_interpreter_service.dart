import '../models/task.dart';

class InputInterpreterService {
  // INTERPRETACIÓN

  /// Convierte el texto del usuario en una Task.
  /// Extrae título, tipo (tarea/evento), fecha, hora y — si es evento —
  /// un plazo límite cuando el texto usa "antes de".
  Task interpret(String input) {
    String? id; // Se asignará en TaskRepository al crear la tarea.
    String title = input;
    DateTime? date;
    int? hour;
    int? minute;
    DateTime? deadline;

    final type = _detectType(input);

    // "antes de <fecha>" se interpreta como plazo (solo relevante en
    // eventos, pero lo extraemos siempre para no perder información).
    final deadlineMatch = RegExp(
      r'\bantes\s+de(?:l)?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(input);

    String dateSearchInput = input;
    if (deadlineMatch != null) {
      final tail = deadlineMatch.group(1)!;
      final tailDate = _extractSpecificDate(tail) ?? _extractRelativeDate(tail);
      if (tailDate.date != null) {
        deadline = tailDate.date;
      }
    }

    // Primero buscamos una fecha concreta; después una relativa.
    final specificDate = _extractSpecificDate(dateSearchInput);

    if (specificDate != null) {
      date = specificDate.date;
      if (specificDate.text != null) {
        title = title.replaceFirst(specificDate.text!, '');
      }
    } else {
      final relativeDate = _extractRelativeDate(dateSearchInput);
      date = relativeDate.date;

      if (relativeDate.text != null) {
        title = title.replaceFirst(relativeDate.text!, '');
      }
    }

    final time = _extractTime(input);
    hour = time.hour;
    minute = time.minute;

    if (time.text != null) {
      title = title.replaceFirst(time.text!, '');
    }

    // Si detectamos un plazo tipo "antes de X", lo quitamos del título.
    if (deadlineMatch != null && deadline != null) {
      title = title.replaceFirst(deadlineMatch.group(0)!, '');
    }

    title = _cleanConnectors(title);
    title = _cleanTitle(title);

    return Task(
      id: id,
      title: title,
      type: type,
      scheduledDate: date,
      scheduledHour: hour,
      scheduledMinute: minute,
      deadline: type == TaskType.event ? deadline : null,
    );
  }

  // TIPO: TAREA VS EVENTO

  /// Heurística simple: palabras como "reunión", "cita", "llamada",
  /// "evento" sugieren un evento con plazo; el resto se trata como tarea.
  /// Cuando exista el algoritmo esto puede volverse más fino o incluso
  /// dejarse a elección manual del usuario en la InputBar.
  TaskType _detectType(String input) {
    final eventWords = RegExp(
      r'\b(reunión|reunion|cita|llamada|evento|entrevista|clase)\b',
      caseSensitive: false,
    );
    return eventWords.hasMatch(input) ? TaskType.event : TaskType.task;
  }

  // FECHAS ESPECÍFICAS

  /// Detecta fechas como "28 de julio" o "28 de julio de 2026".
  _DateResult? _extractSpecificDate(String input) {
    final now = DateTime.now();

    final regex = RegExp(
      r'\b(?:el\s+)?'
      r'(\d{1,2})\s*(?:de\s+)?'
      r'(enero|febrero|marzo|abril|mayo|junio|julio|agosto|'
      r'septiembre|setiembre|octubre|noviembre|diciembre)'
      r'(?:\s+de\s+(\d{4}))?\b',
      caseSensitive: false,
    );

    final match = regex.firstMatch(input);

    if (match == null) return null;

    final day = int.parse(match.group(1)!);
    final month = _monthNumber(match.group(2)!.toLowerCase());
    final yearText = match.group(3);

    if (month == null) return null;

    var year = yearText != null ? int.parse(yearText) : now.year;

    // Sin año: si ya pasó este año, usamos el siguiente.
    if (yearText == null) {
      final candidate = DateTime(year, month, day);
      final today = DateTime(now.year, now.month, now.day);

      if (candidate.isBefore(today)) year++;
    }

    return _DateResult(
      DateTime(year, month, day),
      match.group(0)!,
    );
  }

  // FECHAS RELATIVAS

  /// Detecta "hoy", "mañana", "pasado mañana" y días de semana.
  _DateResult _extractRelativeDate(String input) {
    final now = DateTime.now();

    final afterTomorrow = RegExp(
      r'\bpasado\s+mañana\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (afterTomorrow != null) {
      return _DateResult(
        DateTime(now.year, now.month, now.day + 2),
        afterTomorrow.group(0)!,
      );
    }

    final tomorrow = RegExp(
      r'\bmañana\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (tomorrow != null) {
      return _DateResult(
        DateTime(now.year, now.month, now.day + 1),
        tomorrow.group(0)!,
      );
    }

    final today = RegExp(
      r'\bhoy\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (today != null) {
      return _DateResult(
        DateTime(now.year, now.month, now.day),
        today.group(0)!,
      );
    }

    const weekdays = {
      'lunes': DateTime.monday,
      'martes': DateTime.tuesday,
      'miércoles': DateTime.wednesday,
      'miercoles': DateTime.wednesday,
      'jueves': DateTime.thursday,
      'viernes': DateTime.friday,
      'sábado': DateTime.saturday,
      'sabado': DateTime.saturday,
      'domingo': DateTime.sunday,
    };

    for (final entry in weekdays.entries) {
      final regex = RegExp(
        '\\b(?:el\\s+)?${entry.key}\\s+(\\d{1,2})\\b',
        caseSensitive: false,
      );

      final match = regex.firstMatch(input);

      if (match != null) {
        final day = int.parse(match.group(1)!);

        return _DateResult(
          _findWeekdayWithDay(now, entry.value, day),
          match.group(0)!,
        );
      }
    }

    for (final entry in weekdays.entries) {
      final regex = RegExp(
        '\\b(?:el\\s+)?${entry.key}\\b',
        caseSensitive: false,
      );

      final match = regex.firstMatch(input);

      if (match != null) {
        return _DateResult(
          _nextWeekday(now, entry.value),
          match.group(0)!,
        );
      }
    }

    return _DateResult(null, null);
  }

  // HORAS

  /// Detecta horas con AM/PM y formatos como "a las 8".
  _TimeResult _extractTime(String input) {
    final amPm = RegExp(
      r'\b(?:a\s+las\s+)?'
      r'(\d{1,2})(?::(\d{1,2}))?\s*'
      r'(a\.?\s*m\.?|p\.?\s*m\.?)\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (amPm != null) {
      var hour = int.parse(amPm.group(1)!);
      final minute = amPm.group(2) != null ? int.parse(amPm.group(2)!) : 0;

      final period = amPm.group(3)!
          .toLowerCase()
          .replaceAll('.', '')
          .replaceAll(' ', '');

      if (period == 'pm' && hour != 12) hour += 12;
      if (period == 'am' && hour == 12) hour = 0;

      return _TimeResult(hour, minute, amPm.group(0)!);
    }

    final simple = RegExp(
      r'\ba\s+las\s+(\d{1,2})(?::(\d{1,2}))?\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (simple != null) {
      var hour = int.parse(simple.group(1)!);
      final minute = simple.group(2) != null ? int.parse(simple.group(2)!) : 0;

      if (hour >= 1 && hour <= 7) hour += 12;

      return _TimeResult(hour, minute, simple.group(0)!);
    }

    return _TimeResult(null, null, null);
  }

  // LIMPIEZA

  String _cleanConnectors(String title) {
    title = title.trim();

    title = title.replaceFirst(
      RegExp(r'^el\s+', caseSensitive: false),
      '',
    );

    title = title.replaceFirst(
      RegExp(r'\s+a\s+las\s*$', caseSensitive: false),
      '',
    );

    return title.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _cleanTitle(String title) {
    title = title.trim();

    title = title.replaceFirst(
      RegExp(r'^quiero\s+', caseSensitive: false),
      '',
    );

    title = title.replaceFirst(
      RegExp(r'^necesito\s+', caseSensitive: false),
      '',
    );

    title = title.replaceFirst(
      RegExp(r'^tengo que\s+', caseSensitive: false),
      '',
    );

    title = title.replaceAll(RegExp(r'\s+'), ' ');

    if (title.isNotEmpty) {
      title = title[0].toUpperCase() + title.substring(1);
    }

    return title.trim();
  }

  // UTILIDADES DE FECHA

  DateTime _findWeekdayWithDay(DateTime from, int weekday, int day) {
    var year = from.year;
    var month = from.month;

    for (var i = 0; i < 24; i++) {
      final candidate = DateTime(year, month, day);

      if (candidate.month == month &&
          candidate.weekday == weekday &&
          !candidate.isBefore(DateTime(from.year, from.month, from.day))) {
        return candidate;
      }

      month++;

      if (month > 12) {
        month = 1;
        year++;
      }
    }

    return DateTime(from.year, from.month, from.day);
  }

  DateTime _nextWeekday(DateTime from, int weekday) {
    var days = weekday - from.weekday;

    if (days <= 0) days += 7;

    return DateTime(from.year, from.month, from.day + days);
  }

  int? _monthNumber(String month) {
    const months = {
      'enero': 1,
      'febrero': 2,
      'marzo': 3,
      'abril': 4,
      'mayo': 5,
      'junio': 6,
      'julio': 7,
      'agosto': 8,
      'septiembre': 9,
      'setiembre': 9,
      'octubre': 10,
      'noviembre': 11,
      'diciembre': 12,
    };

    return months[month];
  }
}

// RESULTADOS INTERNOS

class _DateResult {
  final DateTime? date;
  final String? text;

  _DateResult(this.date, this.text);
}

class _TimeResult {
  final int? hour;
  final int? minute;
  final String? text;

  _TimeResult(this.hour, this.minute, this.text);
}
