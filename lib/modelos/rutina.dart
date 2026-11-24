// Qué hace: Una rutina: la tarea o el evento que se repite, cada cuánto (días de la
//   semana o del mes) y los días que se saltó.
// Usado por: algoritmo/choques_de_rutinas.dart,
//   comun/navegacion/flujo_de_rutinas.dart, estado/controlador_de_la_app.dart,
//   modelos/perfil.dart, pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   servicios/interprete_de_texto.dart
// Depende de: modelos/${monthDays.length == 1 ? , modelos/actividad.dart,
//   modelos/día ${(monthDays.toList()..sort()).join(
// Notas: Dart puro. Cada repetición es una actividad normal con un identificador
//   fijo por rutina y día.
import 'actividad.dart';

const _weekdayNames = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const _weekdayShort = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// Cada cuánto se repite: días de la semana (1 = lunes), días del mes (1–31) o
/// ambos.
class RoutineRule {
  RoutineRule({Iterable<int> weekdays = const [], Iterable<int> monthDays = const []}) : weekdays = Set.unmodifiable(weekdays), monthDays = Set.unmodifiable(monthDays);

  final Set<int> weekdays;
  final Set<int> monthDays;

  bool get isEmpty => weekdays.isEmpty && monthDays.isEmpty;

  /// Solo por días del mes: se revisa más adelante.
  bool get monthly => weekdays.isEmpty;

  /// Cuántos días hacia adelante se preparan y se revisan: un mes, o tres si
  /// es por día del mes.
  int get horizon => monthly ? 92 : 28;

  /// Los días 29, 30 y 31 caen en el último día de los meses que no los tienen.
  bool occursOn(DateTime day) {
    if (weekdays.contains(day.weekday)) return true;
    final last = DateTime(day.year, day.month + 1, 0).day;
    return monthDays.any((d) => d == day.day || (d > last && day.day == last));
  }

  /// El primer día desde [from] que le toca.
  DateTime? next(DateTime from) {
    if (isEmpty) return null;
    for (var i = 0; i < 366; i++) {
      final day = DateTime(from.year, from.month, from.day + i);
      if (occursOn(day)) return day;
    }
    return null;
  }

  static String _join(List<String> items) => items.length < 2 ? items.join() : '${items.sublist(0, items.length - 1).join(', ')} y ${items.last}';

  /// Los días de la semana en palabras: «cada martes», «entre semana».
  static String weekdaysText(Set<int> days) {
    if (days.length == 7) return 'cada día';
    if (days.length == 5 && !days.contains(6) && !days.contains(7)) return 'entre semana';
    if (days.length == 2 && days.contains(6) && days.contains(7)) return 'los fines de semana';
    return 'cada ${_join([for (final d in days.toList()..sort()) _weekdayNames[d - 1]])}';
  }

  /// «Cada martes y jueves», «Los días 15 y 20 de cada mes».
  String get label {
    final parts = [
      if (weekdays.isNotEmpty) weekdaysText(weekdays),
      if (monthDays.isNotEmpty) '${monthDays.length == 1 ? 'el día' : 'los días'} ${_join([for (final d in monthDays.toList()..sort()) '$d'])} de cada mes',
    ];
    final text = parts.join(' y ');
    return text.isEmpty ? 'Elige los días' : '${text[0].toUpperCase()}${text.substring(1)}';
  }

  /// Como [label], con los días abreviados: «Cada lun, mar, mié».
  String get compact {
    final days = weekdays.toList()..sort();
    final words = weekdaysText(weekdays);
    final parts = [
      if (days.isNotEmpty) days.length == 7 || !words.startsWith('cada') ? words : 'cada ${[for (final d in days) _weekdayShort[d - 1].toLowerCase()].join(', ')}',
      if (monthDays.isNotEmpty) '${monthDays.length == 1 ? 'día' : 'días'} ${(monthDays.toList()..sort()).join(', ')} de cada mes',
    ];
    final text = parts.join(' y ');
    return text.isEmpty ? 'Elige los días' : '${text[0].toUpperCase()}${text.substring(1)}';
  }

  /// Corto, para la burbuja: «Mar, Jue», «Cada día», «Día 15».
  String get short {
    if (weekdays.length == 7) return 'Cada día';
    if (weekdays.length == 5 && monthDays.isEmpty && !weekdays.contains(6) && !weekdays.contains(7)) return 'Lun–Vie';
    final parts = [
      for (final d in weekdays.toList()..sort()) _weekdayShort[d - 1],
      if (monthDays.isNotEmpty) 'día ${(monthDays.toList()..sort()).join(', ')}',
    ];
    if (parts.isEmpty) return '+ días';
    final text = parts.length > 4 ? '${parts.take(3).join(', ')}…' : parts.join(', ');
    return '${text[0].toUpperCase()}${text.substring(1)}';
  }

  Map<String, Object?> toJson() => {'weekdays': weekdays.toList()..sort(), 'monthDays': monthDays.toList()..sort()};

  factory RoutineRule.fromJson(Object? json) {
    Iterable<int> ints(Object? value, int max) => value is List ? [for (final v in value) if (v is num && v >= 1 && v <= max) v.toInt()] : const [];
    return json is Map ? RoutineRule(weekdays: ints(json['weekdays'], 7), monthDays: ints(json['monthDays'], 31)) : RoutineRule();
  }

  @override
  bool operator ==(Object other) => other is RoutineRule && other.weekdays.length == weekdays.length && other.weekdays.containsAll(weekdays) && other.monthDays.length == monthDays.length && other.monthDays.containsAll(monthDays);

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(weekdays), Object.hashAllUnordered(monthDays));
}

/// Una rutina: una tarea o un evento que se repite. Sus repeticiones son
/// actividades normales, con un identificador fijo por rutina y día.
class Routine {
  Routine({required this.id, required this.template, required this.rule, required this.from, Iterable<String> skipped = const []}) : skipped = Set.unmodifiable(skipped);

  final String id;

  /// Lo que se repite: título, tipo, hora, duración y variables.
  final Task template;
  final RoutineRule rule;

  /// Desde qué día.
  final DateTime from;

  /// Días que se quitaron (aaaa-mm-dd).
  final Set<String> skipped;

  static String dayKey(DateTime day) => '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  String taskId(DateTime day) => 'rutina-$id-${dayKey(day)}';

  bool get timed => template.scheduledHour != null && !template.allDay;
  int get startMinute => (template.scheduledHour ?? 0) * 60 + (template.scheduledMinute ?? 0);
  int get minutes => template.durationMinutes ?? 30;

  bool occursOn(DateTime day) => !day.isBefore(from) && rule.occursOn(day) && !skipped.contains(dayKey(day));

  /// Los días que le tocan desde [start], en su horizonte (o [days]).
  List<DateTime> daysFrom(DateTime start, {int? days}) => [
    for (var i = 0; i < (days ?? rule.horizon); i++)
      if (occursOn(DateTime(start.year, start.month, start.day + i))) DateTime(start.year, start.month, start.day + i),
  ];

  /// La repetición de ese día.
  Task taskOn(DateTime day) {
    final start = timed ? DateTime(day.year, day.month, day.day, template.scheduledHour!, template.scheduledMinute ?? 0) : null;
    return template.copyWith(id: taskId(day), scheduledDate: day, routineId: id, originalScheduledStart: start, generatedByAlgorithm: false);
  }

  Routine copyWith({Task? template, RoutineRule? rule, DateTime? from, Set<String>? skipped}) =>
      Routine(id: id, template: template ?? this.template, rule: rule ?? this.rule, from: from ?? this.from, skipped: skipped ?? this.skipped);

  Routine at(int minute) => copyWith(template: template.copyWith(scheduledHour: minute ~/ 60, scheduledMinute: minute % 60));

  Map<String, Object?> toJson() => {
    'id': id,
    'template': template.toJson(),
    'rule': rule.toJson(),
    'from': dayKey(from),
    'skipped': skipped.toList()..sort(),
  };

  static Routine? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'], template = json['template'];
    final from = DateTime.tryParse('${json['from']}');
    if (id is! String || template is! Map<String, dynamic> || from == null) return null;
    return Routine(
      id: id,
      template: Task.fromJson(template),
      rule: RoutineRule.fromJson(json['rule']),
      from: from,
      skipped: [for (final v in (json['skipped'] as List?) ?? const []) if (v is String) v],
    );
  }
}
