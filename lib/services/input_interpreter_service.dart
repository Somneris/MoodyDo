// Qué hace: Interpreta el texto libre con reglas en español: título, fecha, hora,
//   rango, duración, fecha límite y categoría sugerida.
// Usado por: widgets/input_bar.dart, widgets/recommendation_panel.dart
// Depende de: models/task.dart
// Notas: No usa IA. La categoría sugerida nunca se asigna sola.
import '../models/task.dart';

class InputInterpreterService {
  InputInterpreterService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  // INTERPRETACIÓN

  /// Convierte el texto del usuario en una Task.
  /// Extrae título, tipo (tarea/evento), fecha y hora programadas y, para
  /// tareas, una fecha límite cuando el texto usa "antes de". La fecha límite
  /// nunca se interpreta como horario programado.
  Task interpret(String rawInput) {
    final input = _normalizeHourWords(rawInput);
    String? id; // Se asignará en TaskRepository al crear la tarea.
    String title = input;
    DateTime? date;
    int? hour;
    int? minute;
    DateTime? deadline;

    final type = _detectType(input);

    // "antes de <fecha>" se interpreta como fecha límite y se excluye del
    // texto donde se buscan la fecha y la hora programadas.
    final deadlineMatch = RegExp(
      r'\bantes\s+de(?:l)?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(input);

    String dateSearchInput = input;
    if (deadlineMatch != null) {
      final tail = deadlineMatch.group(1)!;
      final tailDate = _extractSpecificDate(tail) ?? _extractRelativeDate(tail);
      if (tailDate.date != null) {
        final tailTime = _extractTime(tail);
        final d = tailDate.date!;
        // Sin hora explícita, el plazo vence al final de ese día.
        deadline = tailTime.hour == null
            ? DateTime(d.year, d.month, d.day, 23, 59)
            : DateTime(d.year, d.month, d.day, tailTime.hour!, tailTime.minute ?? 0);
        dateSearchInput = input.replaceFirst(deadlineMatch.group(0)!, ' ');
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

    // "de 8 a 10" da el inicio y la duración; si no, se busca una hora suelta.
    int? durationMinutes;
    final range = _extractRange(dateSearchInput);
    if (range != null) {
      hour = range.startHour;
      minute = range.startMinute;
      durationMinutes = range.minutes;
      title = title.replaceFirst(range.text, '');
    } else {
      final time = _extractTime(dateSearchInput);
      hour = time.hour;
      minute = time.minute;

      if (time.text != null) {
        title = title.replaceFirst(time.text!, '');
      }
    }

    final duration = _extractDuration(title);
    if (duration != null) {
      durationMinutes = duration.minutes;
      title = title.replaceFirst(duration.text, '');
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
      // Los eventos ocurren en una fecha y hora; la fecha límite es propia
      // de las tareas.
      deadline: type == TaskType.task ? deadline : null,
      durationMinutes: durationMinutes,
    );
  }

  /// Título limpio de una anotación: quita las muletillas, pero no interpreta
  /// fechas ni horas porque una nota no se programa.
  String cleanTitle(String input) => _cleanTitle(_cleanConnectors(input));

  // CATEGORÍAS

  /// Palabras frecuentes por tema. Una categoría las usa si alguna palabra de su
  /// nombre coincide con el tema. Solo sirven para sugerir.
  static const _categoryHints = <String, List<String>>{
    'trabajo': ['trabajar', 'oficina', 'reunion', 'cliente', 'turno', 'jefe', 'informe', 'proyecto'],
    'estudio': ['estudiar', 'examen', 'parcial', 'clase', 'taller', 'tesis', 'universidad', 'leer', 'repasar', 'tarea', 'quiz'],
    'ocio': ['comer con', 'cine', 'salir', 'fiesta', 'amigos', 'jugar', 'juego', 'juegos', 'videojuego', 'videojuegos', 'pasear', 'concierto', 'serie', 'series', 'pelicula'],
    'recreacion': ['jugar', 'juego', 'juegos', 'videojuego', 'videojuegos', 'pasear', 'ejercicio', 'gimnasio', 'deporte'],
    'redes': ['instagram', 'tiktok', 'twitter', 'facebook', 'youtube', 'whatsapp'],
    'deberes': ['comprar', 'limpiar', 'lavar', 'ordenar', 'pagar', 'cocinar', 'mercado', 'tramite', 'banco', 'cita'],
    'hogar': ['limpiar', 'lavar', 'ordenar', 'cocinar', 'mercado'],
    'casa': ['limpiar', 'lavar', 'ordenar', 'cocinar', 'mercado'],
    'salud': ['medico', 'gimnasio', 'ejercicio', 'correr', 'cita', 'dentista'],
  };

  static const _stopWords = {'de', 'del', 'la', 'el', 'y', 'e', 'o', 'u', 'a', 'en', 'con', 'para', 'por', 'los', 'las', 'mi', 'un', 'una'};

  /// Letras comunes para considerar que dos palabras son la misma raíz.
  static const _minimumStem = 5;

  static String _plain(String text) {
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    final buffer = StringBuffer();
    for (final char in text.toLowerCase().split('')) {
      final index = from.indexOf(char);
      buffer.write(index == -1 ? char : to[index]);
    }
    return buffer.toString();
  }

  static List<String> _words(String text) => _plain(text)
      .split(RegExp(r'[^a-z0-9]+'))
      .where((word) => word.isNotEmpty && !_stopWords.contains(word))
      .toList();

  static int _sharedPrefix(String a, String b) {
    var i = 0;
    while (i < a.length && i < b.length && a[i] == b[i]) {
      i++;
    }
    return i;
  }

  /// Categorías activas que el texto parece indicar, de la más clara a la menos.
  /// Considera la primera palabra (también a medio escribir), las palabras del
  /// nombre, palabras de la misma raíz y términos frecuentes de cada tema. Nunca
  /// asigna: la interfaz las ofrece y el usuario elige.
  List<String> suggestCategories(String input, List<String> categories) {
    final text = _plain(input);
    final words = _words(input);
    if (words.isEmpty) return const [];
    final first = words.first;
    final byName = <String>[];
    final byHint = <String>[];
    for (final category in categories) {
      final parts = _words(category);
      final named = (first.length >= 3 && parts.any((part) => part.startsWith(first))) ||
          words.any((word) => parts.any((part) {
            if (word == part) return part.length >= 3;
            final shared = _sharedPrefix(word, part);
            return shared >= _minimumStem && shared >= (word.length < part.length ? word.length : part.length) - 2;
          }));
      if (named) {
        byName.add(category);
        continue;
      }
      final hinted = parts.any((part) => (_categoryHints[part] ?? const <String>[]).any(
        (hint) => RegExp('\\b${RegExp.escape(hint)}\\b').hasMatch(text),
      ));
      if (hinted) byHint.add(category);
    }
    return [...byName, ...byHint];
  }

  /// La sugerencia más clara, o `null` si no hay indicios.
  String? suggestCategory(String input, List<String> categories) {
    final found = suggestCategories(input, categories);
    return found.isEmpty ? null : found.first;
  }

  // HORAS Y DURACIONES ESCRITAS

  static const _numberWords = {
    'una': 1, 'un': 1, 'dos': 2, 'tres': 3, 'cuatro': 4, 'cinco': 5, 'seis': 6,
    'siete': 7, 'ocho': 8, 'nueve': 9, 'diez': 10, 'once': 11, 'doce': 12,
  };

  /// Convierte "a las ocho" en "a las 8" para reutilizar el análisis numérico.
  String _normalizeHourWords(String input) => input.replaceAllMapped(
    RegExp(r'\b(a\s+las?)\s+(una|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce)\b', caseSensitive: false),
    (match) => '${match.group(1)} ${_numberWords[match.group(2)!.toLowerCase()]}',
  );

  _RangeResult? _extractRange(String input) {
    final match = RegExp(
      r'\bde\s+(?:las?\s+)?(\d{1,2})(?::(\d{2}))?\s+a\s+(?:las?\s+)?(\d{1,2})(?::(\d{2}))?'
      r'(\s+de\s+la\s+(?:ma[ñn]ana|tarde|noche))?',
      caseSensitive: false,
    ).firstMatch(input);
    if (match == null) return null;
    var start = int.parse(match.group(1)!);
    final startMinute = int.tryParse(match.group(2) ?? '') ?? 0;
    var end = int.parse(match.group(3)!);
    final endMinute = int.tryParse(match.group(4) ?? '') ?? 0;
    final period = match.group(5)?.toLowerCase() ?? '';
    if (start > 23 || end > 23 || startMinute > 59 || endMinute > 59) return null;
    if ((period.contains('tarde') || period.contains('noche')) && end < 12) {
      end += 12;
      if (start < 12 && start + 12 < end) start += 12;
    }
    final minutes = (end * 60 + endMinute) - (start * 60 + startMinute);
    if (minutes <= 0) return null;
    return _RangeResult(start, startMinute, minutes, match.group(0)!);
  }

  _DurationResult? _extractDuration(String input) {
    final half = RegExp(r'\b(?:durante\s+|por\s+)?media\s+hora\b', caseSensitive: false).firstMatch(input);
    if (half != null) return _DurationResult(30, half.group(0)!);
    final match = RegExp(
      r'\b(?:durante|por)\s+(\d+|una?|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce)\s*'
      r'(horas?|h|minutos?|min)\b(\s+y\s+media)?',
      caseSensitive: false,
    ).firstMatch(input);
    if (match == null) return null;
    final raw = match.group(1)!.toLowerCase();
    final amount = int.tryParse(raw) ?? _numberWords[raw];
    if (amount == null || amount <= 0) return null;
    final isHours = match.group(2)!.toLowerCase().startsWith('h');
    final minutes = isHours ? amount * 60 + (match.group(3) != null ? 30 : 0) : amount;
    return _DurationResult(minutes, match.group(0)!);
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
    final now = _clock();

    final regex = RegExp(
      r'\b(?:el\s+)?'
      r'(?:(lunes|martes|mi[eé]rcoles|jueves|viernes|s[aá]bado|domingo)\s+)?'
      r'(\d{1,2})\s*(?:de\s+)?'
      r'(enero|febrero|marzo|abril|mayo|junio|julio|agosto|'
      r'septiembre|setiembre|octubre|noviembre|diciembre)'
      r'(?:\s+de\s+(\d{4}))?\b',
      caseSensitive: false,
    );

    final match = regex.firstMatch(input);

    if (match == null) return null;

    final weekdayText = match.group(1)?.toLowerCase();
    final day = int.parse(match.group(2)!);
    final month = _monthNumber(match.group(3)!.toLowerCase());
    final yearText = match.group(4);

    if (month == null) return null;

    if (weekdayText != null) {
      final weekday = _weekdayNumber(weekdayText);
      final firstYear = yearText == null ? now.year : int.parse(yearText);
      final yearCount = yearText == null ? 12 : 1;
      final today = DateTime(now.year, now.month, now.day);

      for (var offset = 0; offset < yearCount; offset++) {
        final year = firstYear + offset;
        final candidate = DateTime(year, month, day);
        if (candidate.day == day &&
            candidate.weekday == weekday &&
            (yearText != null || !candidate.isBefore(today))) {
          return _DateResult(candidate, match.group(0)!);
        }
      }
      return _DateResult(null, match.group(0)!);
    }

    var year = yearText != null ? int.parse(yearText) : now.year;

    if (day < 1 || day > DateTime(year, month + 1, 0).day) {
      if (yearText != null || month != 2 || day != 29) return null;
      while (DateTime(year, month, day).day != day) {
        year++;
      }
    }

    // Sin año: si ya pasó este año, usamos el siguiente.
    if (yearText == null) {
      final candidate = DateTime(year, month, day);
      final today = DateTime(now.year, now.month, now.day);

      if (candidate.isBefore(today)) year++;
    }

    return _DateResult(DateTime(year, month, day), match.group(0)!);
  }

  // FECHAS RELATIVAS

  /// Detecta "hoy", "mañana", "pasado mañana" y días de semana.
  _DateResult _extractRelativeDate(String input) {
    final now = _clock();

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
      r'(?<!de la )\bmañana\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (tomorrow != null) {
      return _DateResult(
        DateTime(now.year, now.month, now.day + 1),
        tomorrow.group(0)!,
      );
    }

    final today = RegExp(r'\bhoy\b', caseSensitive: false).firstMatch(input);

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
        if (day < 1 || day > 31) return _DateResult(null, null);

        return _DateResult(
          _findWeekdayWithDay(now, entry.value, day),
          match.group(0)!,
        );
      }
    }

    for (final entry in weekdays.entries) {
      final regex = RegExp(
        '\\b(?:el\\s+)?(?:(?:pr[oó]ximo|siguiente)\\s+)?${entry.key}'
        '(?:\\s+(?:que\\s+viene|de\\s+la\\s+pr[oó]xima\\s+semana))?\\b',
        caseSensitive: false,
      );

      final match = regex.firstMatch(input);

      if (match != null) {
        final explicitlyNextWeek = RegExp(
          r'pr[oó]ximo|siguiente|que\s+viene|pr[oó]xima\s+semana',
          caseSensitive: false,
        ).hasMatch(match.group(0)!);
        return _DateResult(
          _nextWeekday(now, entry.value, nextWeek: explicitlyNextWeek),
          match.group(0)!,
        );
      }
    }

    return _DateResult(null, null);
  }

  // HORAS

  /// Detecta horas numéricas y expresiones comunes en español.
  _TimeResult _extractTime(String input) {
    final natural = RegExp(
      r'\b(?:a\s+las?\s+)?(\d{1,2})(?::(\d{1,2}))?\s*'
      r'(a\.?\s*m\.?|p\.?\s*m\.?|de\s+la\s+(?:ma[ñn]ana|tarde|noche|madrugada))\b\.?',
      caseSensitive: false,
    ).firstMatch(input);

    if (natural != null) {
      var hour = int.parse(natural.group(1)!);
      final minute = natural.group(2) != null
          ? int.parse(natural.group(2)!)
          : 0;
      final period = natural.group(3)!.toLowerCase().replaceAll('.', '').trim();

      if (hour > 12 || minute > 59 || hour == 0) {
        return _TimeResult(null, null, null);
      }
      if (period.startsWith('p') ||
          RegExp(r'de\s+la\s+(?:tarde|noche)').hasMatch(period)) {
        if (hour != 12) hour += 12;
      } else if ((period.startsWith('a') ||
              period.contains('mañana') ||
              period.contains('madrugada')) &&
          hour == 12) {
        hour = 0;
      }
      return _TimeResult(hour, minute, natural.group(0)!);
    }

    final simple = RegExp(
      r'\b(?:a\s+las?\s+)?(\d{1,2}):(\d{2})\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (simple != null) {
      final hour = int.parse(simple.group(1)!);
      final minute = int.parse(simple.group(2)!);
      if (hour <= 23 && minute <= 59) {
        return _TimeResult(hour, minute, simple.group(0)!);
      }
    }

    final bare = RegExp(
      r'\ba\s+las?\s+(\d{1,2})\b',
      caseSensitive: false,
    ).firstMatch(input);
    if (bare != null) {
      final hour = int.parse(bare.group(1)!);
      if (hour >= 0 && hour <= 23) {
        return _TimeResult(hour, 0, bare.group(0)!);
      }
    }

    return _TimeResult(null, null, null);
  }

  // LIMPIEZA

  String _cleanConnectors(String title) {
    title = title.trim();

    title = title.replaceFirst(RegExp(r'^el\s+', caseSensitive: false), '');

    title = title.replaceFirst(
      RegExp(r'\s+a\s+las\s*$', caseSensitive: false),
      '',
    );

    title = title.replaceFirst(RegExp(r'\s+(?:el|la|de|del)\s*$', caseSensitive: false), '');

    return title.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _cleanTitle(String title) {
    title = title.trim();

    title = title.replaceFirst(RegExp(r'^quiero\s+', caseSensitive: false), '');

    title = title.replaceFirst(
      RegExp(r'^necesito\s+', caseSensitive: false),
      '',
    );

    title = title.replaceFirst(
      RegExp(r'^tengo que\s+', caseSensitive: false),
      '',
    );

    title = title.replaceFirst(
      RegExp(r'^(?:debo|quisiera|me gustar[ií]a|voy a)\s+', caseSensitive: false),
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
          candidate.day == day &&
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

  DateTime _nextWeekday(DateTime from, int weekday, {bool nextWeek = false}) {
    var days = weekday - from.weekday;

    if (days < 0) days += 7;
    if (nextWeek) days += 7;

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

  int _weekdayNumber(String weekday) => switch (weekday) {
    'lunes' => DateTime.monday,
    'martes' => DateTime.tuesday,
    'miércoles' || 'miercoles' => DateTime.wednesday,
    'jueves' => DateTime.thursday,
    'viernes' => DateTime.friday,
    'sábado' || 'sabado' => DateTime.saturday,
    'domingo' => DateTime.sunday,
    _ => DateTime.monday,
  };
}

// RESULTADOS INTERNOS

class _DateResult {
  final DateTime? date;
  final String? text;

  _DateResult(this.date, this.text);
}

class _RangeResult {
  final int startHour;
  final int startMinute;
  final int minutes;
  final String text;

  _RangeResult(this.startHour, this.startMinute, this.minutes, this.text);
}

class _DurationResult {
  final int minutes;
  final String text;

  _DurationResult(this.minutes, this.text);
}

class _TimeResult {
  final int? hour;
  final int? minute;
  final String? text;

  _TimeResult(this.hour, this.minute, this.text);
}
