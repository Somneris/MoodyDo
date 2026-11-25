// Qué hace: Interpreta el texto libre con reglas en español: título, fecha, hora,
//   rango, duración, fecha límite y categoría sugerida.
// Usado por: pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart
// Depende de: modelos/actividad.dart, modelos/rutina.dart
// Notas: No usa IA. La categoría sugerida nunca se asigna sola.
import '../modelos/rutina.dart';
import '../modelos/actividad.dart';

class InputInterpreterService {
  InputInterpreterService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  // INTERPRETACIÓN

  /// Convierte el texto del usuario en una Task.
  /// Extrae título, tipo (tarea/evento), fecha y hora programadas y, para
  /// tareas, una fecha límite cuando el texto usa "antes de". La fecha límite
  /// nunca se interpreta como horario programado.
  Task interpret(String rawInput) => interpretWithParts(rawInput).task;

  /// Como [interpret], y además dice qué partes del texto original se
  /// entendieron como fecha, hora, duración o fecha límite, para resaltarlas.
  Interpretation interpretWithParts(String rawInput) {
    final normalized = _normalizeWithMap(rawInput);
    final input = normalized.text;
    final found = <(TextPartKind, int, int)>[];
    void mark(TextPartKind kind, String? text, {int? at}) {
      if (text == null || text.trim().isEmpty) return;
      final start = at ?? input.indexOf(text);
      if (start < 0) return;
      found.add((kind, start, start + text.length));
    }
    String? id; // Se asignará en TaskRepository al crear la tarea.
    String title = input;
    DateTime? date;
    int? hour;
    int? minute;
    DateTime? deadline;

    final type = _detectType(input);

    // «cada martes», «todos los 15», «los jueves»: es una rutina. Se quita de
    // donde se buscan la fecha y la hora.
    final routine = _extractRoutine(input);
    if (routine != null) {
      mark(TextPartKind.routine, routine.text, at: routine.start);
      title = title.replaceFirst(routine.text, '');
    }

    // "antes de <fecha>" se interpreta como fecha límite y se excluye del
    // texto donde se buscan la fecha y la hora programadas.
    final deadlineMatch = RegExp(
      r'\bantes\s+de(?:l)?\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(input);

    String dateSearchInput = routine == null ? input : input.replaceFirst(routine.text, ' ' * routine.text.length);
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
        dateSearchInput = dateSearchInput.replaceFirst(deadlineMatch.group(0)!, ' ');
        mark(TextPartKind.deadline, deadlineMatch.group(0), at: deadlineMatch.start);
      }
    }

    // Primero buscamos una fecha concreta; después una relativa.
    final specificDate = _extractSpecificDate(dateSearchInput);

    if (specificDate != null) {
      date = specificDate.date;
      if (specificDate.text != null) {
        title = title.replaceFirst(specificDate.text!, '');
        mark(TextPartKind.date, specificDate.text);
      }
    } else {
      final relativeDate = _extractRelativeDate(dateSearchInput);
      date = relativeDate.date;

      if (relativeDate.text != null) {
        title = title.replaceFirst(relativeDate.text!, '');
        mark(TextPartKind.date, relativeDate.text);
      }
    }

    // "de 8 a 10" da el inicio y la duración; si no, se busca una hora suelta.
    int? durationMinutes;
    final range = _extractRange(dateSearchInput);
    if (range != null) {
      hour = range.startHour;
      minute = range.startMinute;
      durationMinutes = range.minutes;
      // «hoy de 6 a 11» escrito a las 3 p. m. es de 18 a 23.
      if (range.ambiguous) {
        final now = _clock();
        final today = DateTime(now.year, now.month, now.day);
        final day = date == null ? today : DateTime(date.year, date.month, date.day);
        // Una rutina no es «hoy»: su hora se toma tal cual.
        if (day == today && routine == null) {
          final morning = DateTime(now.year, now.month, now.day, range.startHour, range.startMinute);
          if (!morning.isAfter(now) && morning.add(const Duration(hours: 12)).isAfter(now)) hour = range.startHour + 12;
        }
        // «de 3 a 4» sin mañana ni tarde es de la tarde: casi nadie planifica
        // algo entre la 1 y las 5 de la madrugada.
        if (hour == range.startHour && range.startHour >= 1 && range.startHour <= 5) hour = range.startHour + 12;
      }
      title = title.replaceFirst(range.text, '');
      mark(TextPartKind.time, range.text);
    } else {
      final time = _extractTime(dateSearchInput);
      hour = time.hour;
      minute = time.minute;
      // «hoy a las 9» escrito a las 2 p. m. quiere decir las 9 de la noche:
      // si la hora de la mañana ya pasó y la de la tarde no, se toma la tarde.
      if (time.ambiguous && hour != null) {
        final now = _clock();
        final today = DateTime(now.year, now.month, now.day);
        final day = date == null ? today : DateTime(date.year, date.month, date.day);
        // Una rutina no es «hoy»: su hora se toma tal cual.
        if (day == today && routine == null) {
          final morning = DateTime(now.year, now.month, now.day, hour, minute ?? 0);
          final evening = morning.add(const Duration(hours: 12));
          if (!morning.isAfter(now) && evening.isAfter(now)) hour += 12;
        }
        // «a las 3» sin mañana ni tarde es de la tarde (ver arriba).
        if (hour >= 1 && hour <= 5) hour += 12;
      }

      if (time.text != null) {
        title = title.replaceFirst(time.text!, '');
        mark(TextPartKind.time, time.text);
      }
    }

    final duration = _extractDuration(title);
    if (duration != null) {
      durationMinutes = duration.minutes;
      title = title.replaceFirst(duration.text, '');
      mark(TextPartKind.duration, duration.text);
    }

    // Si detectamos un plazo tipo "antes de X", lo quitamos del título.
    if (deadlineMatch != null && deadline != null) {
      title = title.replaceFirst(deadlineMatch.group(0)!, '');
    }

    title = _cleanConnectors(title);
    title = _cleanTitle(title);

    final task = Task(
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
    // Las posiciones se llevan del texto normalizado al que escribió el usuario.
    final parts = <TextPart>[];
    for (final (kind, start, end) in found..sort((a, b) => a.$2.compareTo(b.$2))) {
      final from = normalized.originalIndex(start);
      final to = normalized.originalIndex(end);
      if (parts.any((part) => from < part.end && part.start < to)) continue;
      // Sin espacios en los bordes, para que la etiqueta abarque solo la expresión.
      var a = from;
      var b = to;
      while (a < b && rawInput[a].trim().isEmpty) {
        a++;
      }
      while (b > a && rawInput[b - 1].trim().isEmpty) {
        b--;
      }
      if (a < b) parts.add(TextPart(kind: kind, start: a, end: b, text: rawInput.substring(a, b)));
    }
    return Interpretation(task, parts, rule: routine?.rule, isRange: range != null);
  }

  /// Quita del texto la parte indicada y deja un solo espacio donde estaba.
  static String removePart(String text, TextPart part) {
    if (part.end > text.length || text.substring(part.start, part.end) != part.text) return text;
    final before = text.substring(0, part.start).trimRight();
    final after = text.substring(part.end).trimLeft();
    if (before.isEmpty) return after;
    if (after.isEmpty) return before;
    return '$before $after';
  }

  /// Título limpio de una anotación: quita las muletillas, pero no interpreta
  /// fechas ni horas porque una nota no se programa.
  String cleanTitle(String input) => _cleanTitle(_cleanConnectors(input));

  // RUTINAS

  static const _dayWord = r'(lunes|martes|mi[eé]rcoles|jueves|viernes|s[aá]bados?|domingos?)';

  /// «cada martes y jueves», «todos los 15», «los lunes», «entre semana». Con
  /// números hace falta «cada» o «todos los»: «los 15 tenis» no es una rutina.
  _RoutineResult? _extractRoutine(String input) {
    Iterable<int> week(String text) => [for (final m in RegExp(_dayWord, caseSensitive: false).allMatches(text)) _weekdayNumber(m.group(1)!.toLowerCase().replaceAll(RegExp(r'(?<=sábado|sabado|domingo)s$'), ''))];
    RegExpMatch? find(String pattern) => RegExp(pattern, caseSensitive: false).firstMatch(input);

    if (find(r'\b(?:cada\s+d[ií]a|todos\s+los\s+d[ií]as|a\s+diario|diariamente)\b(?!\s+\d)') case final m?) return _RoutineResult(RoutineRule(weekdays: const [1, 2, 3, 4, 5, 6, 7]), m.group(0)!, m.start);
    if (find(r'\b(?:entre\s+semana|de\s+lunes\s+a\s+viernes)\b') case final m?) return _RoutineResult(RoutineRule(weekdays: const [1, 2, 3, 4, 5]), m.group(0)!, m.start);
    if (find(r'\b(?:(?:cada|todos\s+los|los)\s+)fin(?:es)?\s+de\s+semana\b') case final m?) return _RoutineResult(RoutineRule(weekdays: const [6, 7]), m.group(0)!, m.start);
    // «de lunes a viernes», «de martes a jueves», «lunes a sábado».
    if (find('\\b(?:(?:de|desde|todos\\s+los\\s+d[ií]as\\s+de)\\s+)?$_dayWord\\s+(?:a|hasta)\\s+(?:el\\s+)?$_dayWord\\b') case final m?) {
      final days = week(m.group(0)!).toList();
      if (days.length == 2) {
        final list = <int>[];
        for (var d = days[0]; list.length < 7; d = d % 7 + 1) {
          list.add(d);
          if (d == days[1]) break;
        }
        if (list.length >= 2) return _RoutineResult(RoutineRule(weekdays: list), m.group(0)!, m.start);
      }
    }
    // «cada martes y jueves», «los lunes, miércoles», «los lunes martes y sábado».
    if (find('\\b(?:cada|todos\\s+los|los)\\s+$_dayWord(?:(?:\\s*(?:,|y|e)\\s*|\\s+)(?:(?:cada|todos\\s+los|los)\\s+)?$_dayWord)*\\b(?!\\s+\\d{1,2}\\b)') case final m?) return _RoutineResult(RoutineRule(weekdays: week(m.group(0)!)), m.group(0)!, m.start);
    if (find(r'\b(?:cada|todos\s+los)\s+(?:d[ií]as?\s+)?\d{1,2}(?:\s*(?:,|y)\s*\d{1,2})*\b(?!\s*(?:d[ií]as?|semanas?|mes(?:es)?|horas?|h|min|minutos?|veces|:))(?:\s+de\s+cada\s+mes)?') case final m?) {
      final days = [for (final n in RegExp(r'\d{1,2}').allMatches(m.group(0)!)) int.parse(n.group(0)!)];
      if (days.every((d) => d >= 1 && d <= 31)) return _RoutineResult(RoutineRule(monthDays: days), m.group(0)!, m.start);
    }
    return null;
  }

  // HORAS Y DURACIONES ESCRITAS

  static const _numberWords = {
    'una': 1, 'un': 1, 'dos': 2, 'tres': 3, 'cuatro': 4, 'cinco': 5, 'seis': 6,
    'siete': 7, 'ocho': 8, 'nueve': 9, 'diez': 10, 'once': 11, 'doce': 12,
  };

  static final _hourWords = RegExp(
    r'\b(a\s+las?)\s+(una|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce)\b',
    caseSensitive: false,
  );

  /// Convierte "a las ocho" en "a las 8" para reutilizar el análisis numérico,
  /// recordando a qué posición del texto original corresponde cada carácter.
  _Normalized _normalizeWithMap(String input) {
    final buffer = StringBuffer();
    final map = <int>[];
    var last = 0;
    for (final match in _hourWords.allMatches(input)) {
      for (var i = last; i < match.start; i++) {
        buffer.write(input[i]);
        map.add(i);
      }
      final replaced = '${match.group(1)} ${_numberWords[match.group(2)!.toLowerCase()]}';
      buffer.write(replaced);
      for (var i = 0; i < replaced.length; i++) {
        map.add(match.start);
      }
      last = match.end;
    }
    for (var i = last; i < input.length; i++) {
      buffer.write(input[i]);
      map.add(i);
    }
    return _Normalized(buffer.toString(), map, input.length);
  }

  /// «de 8 a 9», «de 8:30 a. m. a 10 p. m.», «desde las 8 hasta las 9», «entre
  /// las 8 y las 9».
  _RangeResult? _extractRange(String input) {
    const time = r'(?:las?\s+)?(\d{1,2})(?::(\d{2}))?\s*(a\.?\s*m\.?|p\.?\s*m\.?)?';
    final match = RegExp(
      '\\b(?:de|desde|entre)\\s+$time\\s*(?:\\ba\\b|hasta|y)\\s+$time'
      r'(\s*de\s+la\s+(?:ma[ñn]ana|tarde|noche))?',
      caseSensitive: false,
    ).firstMatch(input);
    if (match == null) return null;
    // «entre» va con «y»; «de 2 y 3» no es un rango.
    final text = match.group(0)!.toLowerCase();
    if (text.startsWith('entre') != RegExp(r'\d[^a-z]*(?:[ap]\.?\s*m\.?)?\s*\by\b').hasMatch(text)) return null;
    var start = int.parse(match.group(1)!);
    final startMinute = int.tryParse(match.group(2) ?? '') ?? 0;
    var end = int.parse(match.group(4)!);
    final endMinute = int.tryParse(match.group(5) ?? '') ?? 0;
    if (start > 23 || end > 23 || startMinute > 59 || endMinute > 59) return null;
    final tail = match.group(7)?.toLowerCase() ?? '';
    bool? pm(String? value) => value?.toLowerCase().startsWith('p');
    var startPm = pm(match.group(3)), endPm = pm(match.group(6));
    if (tail.contains('tarde') || tail.contains('noche')) endPm ??= true;
    if (tail.contains('ma')) endPm ??= false;
    int at(int hour, bool half) => hour > 12 ? hour : hour % 12 + (half ? 12 : 0);
    if (endPm != null) end = at(end, endPm);
    if (startPm != null) start = at(start, startPm);
    // «de 8 a 9 p. m.»: las dos son de la noche, si así cuadra.
    if (startPm == null && endPm != null && start <= 12) {
      final late = at(start, true);
      start = endPm && late * 60 + startMinute < end * 60 + endMinute ? late : at(start, false);
    }
    final written = startPm != null || endPm != null;
    var minutes = (end * 60 + endMinute) - (start * 60 + startMinute);
    // «de 7 a 5»: hasta las 5 de la tarde. Con a. m. o p. m., hasta el otro día.
    if (minutes <= 0) {
      if (written) {
        minutes += 24 * 60;
      } else if (start <= 12 && end < 12) {
        minutes += 12 * 60;
      }
    }
    if (minutes <= 0 || minutes > 18 * 60) return null;
    return _RangeResult(start, startMinute, minutes, match.group(0)!.trimRight(), ambiguous: !written && start >= 1 && start <= 11 && end <= 12);
  }

  _DurationResult? _extractDuration(String input) {
    final half = RegExp(r'\b(?:durante\s+|por\s+)?media\s+hora\b', caseSensitive: false).firstMatch(input);
    if (half != null) return _DurationResult(30, half.group(0)!);
    final match = RegExp(
      r'(?<!\bcada )(?<!\ben )(?<!\bdentro de )\b(?:(?:durante|por)\s+)?(\d+|una?|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce)\s*'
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
      r'\bpasado\s+ma[ñn]ana\b',
      caseSensitive: false,
    ).firstMatch(input);

    if (afterTomorrow != null) {
      return _DateResult(
        DateTime(now.year, now.month, now.day + 2),
        afterTomorrow.group(0)!,
      );
    }

    final tomorrow = RegExp(
      r'(?<!de la )\bma[ñn]ana\b',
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

    final inDays = RegExp(r'\b(?:en|dentro\s+de)\s+(\d{1,2}|un|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez)\s+d[ií]as?\b', caseSensitive: false).firstMatch(input);
    if (inDays != null) {
      final raw = inDays.group(1)!.toLowerCase();
      return _DateResult(DateTime(now.year, now.month, now.day + (int.tryParse(raw) ?? _numberWords[raw]!)), inDays.group(0)!);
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
    final noon = RegExp(r'\b(?:al?\s+)?(mediod[ií]a|medianoche)\b', caseSensitive: false).firstMatch(input);
    if (noon != null) return _TimeResult(noon.group(1)!.toLowerCase() == 'medianoche' ? 0 : 12, 0, noon.group(0)!);

    final quarter = RegExp(r'\ba\s+las?\s+(\d{1,2})\s+y\s+(media|cuarto)\b(\s+de\s+la\s+(?:ma[ñn]ana|tarde|noche))?', caseSensitive: false).firstMatch(input);
    if (quarter != null) {
      var hour = int.parse(quarter.group(1)!);
      final period = quarter.group(3)?.toLowerCase();
      if (hour <= 23) {
        if (period != null && !period.contains('ma') && hour < 12) hour += 12;
        return _TimeResult(hour, quarter.group(2)!.toLowerCase() == 'media' ? 30 : 15, quarter.group(0)!, ambiguous: period == null && hour >= 1 && hour <= 11);
      }
    }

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
        return _TimeResult(hour, minute, simple.group(0)!, ambiguous: hour >= 1 && hour <= 11);
      }
    }

    final bare = RegExp(
      r'\ba\s+las?\s+(\d{1,2})\b',
      caseSensitive: false,
    ).firstMatch(input);
    if (bare != null) {
      final hour = int.parse(bare.group(1)!);
      if (hour >= 0 && hour <= 23) {
        return _TimeResult(hour, 0, bare.group(0)!, ambiguous: hour >= 1 && hour <= 11);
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

  /// «de 6 a 11» sin mañana ni tarde: puede ser de 6 a 11 o de 18 a 23.
  final bool ambiguous;

  _RangeResult(this.startHour, this.startMinute, this.minutes, this.text, {this.ambiguous = false});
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

  /// «a las 9» sin mañana, tarde ni a. m./p. m.: puede ser 9 o 21.
  final bool ambiguous;

  _TimeResult(this.hour, this.minute, this.text, {this.ambiguous = false});
}

/// Texto normalizado y la posición original de cada carácter.
class _Normalized {
  _Normalized(this.text, this._map, this._originalLength);

  final String text;
  final List<int> _map;
  final int _originalLength;

  /// Posición en el texto original. El final del texto (o de una palabra
  /// convertida) apunta al carácter siguiente del original.
  int originalIndex(int index) {
    if (index >= _map.length) return _originalLength;
    if (index > 0 && _map[index] == _map[index - 1]) {
      // Dentro de una palabra convertida: avanza hasta su final.
      var i = index;
      while (i < _map.length && _map[i] == _map[index]) {
        i++;
      }
      return i >= _map.length ? _originalLength : _map[i];
    }
    return _map[index];
  }
}

/// Qué representa una parte resaltada del texto.
enum TextPartKind { date, time, duration, deadline, routine }

/// Parte del texto escrito que se entendió como fecha, hora, etc.
class TextPart {
  const TextPart({required this.kind, required this.start, required this.end, required this.text});

  final TextPartKind kind;

  /// Posición en el texto original, `[start, end)`.
  final int start;
  final int end;
  final String text;
}

/// Resultado de interpretar un texto: la tarea y las partes reconocidas.
class Interpretation {
  const Interpretation(this.task, this.parts, {this.rule, this.isRange = false});

  /// Dice de qué hora a qué hora: es un evento.
  final bool isRange;

  /// Cada cuánto se repite, si el texto lo dice («cada martes»).
  final RoutineRule? rule;

  final Task task;
  final List<TextPart> parts;

  TextPart? partOf(TextPartKind kind) {
    for (final part in parts) {
      if (part.kind == kind) return part;
    }
    return null;
  }
}

class _RoutineResult {
  const _RoutineResult(this.rule, this.text, this.start);

  final RoutineRule rule;
  final String text;
  final int start;
}
