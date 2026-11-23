// Qué hace: 10 · Rutinas (C&A4): cada una con sus días y horas.
// Usado por: pantallas/s07_agenda/agenda.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/preferencias.dart
// Depende de: models/user_profile.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s00_lenguaje_visual/ventanas.dart,
//   pantallas/s02_escribir/campos.dart, services/time_format.dart
import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/ventanas.dart';
import '../s02_escribir/campos.dart';
import '../s00_lenguaje_visual/componentes.dart';

/// Rango editable (días + inicio/fin) con un nombre opcional para rutinas.
class EditableRange {
  EditableRange({
    required this.days,
    required this.start,
    required this.end,
    this.name = '',
  });

  factory EditableRange.from(WeeklyTimeRange range, {String name = ''}) =>
      EditableRange(
        days: {...range.weekdays},
        start: TimeOfDay(hour: range.startMinuteOfDay ~/ 60, minute: range.startMinuteOfDay % 60),
        end: range.endMinuteOfDay == 1440
            ? const TimeOfDay(hour: 23, minute: 59)
            : TimeOfDay(hour: range.endMinuteOfDay ~/ 60, minute: range.endMinuteOfDay % 60),
        name: name,
      );

  Set<Weekday> days;
  TimeOfDay start;
  TimeOfDay end;
  String name;

  int get _startMinutes => start.hour * 60 + start.minute;
  int get _endMinutes {
    final minutes = end.hour * 60 + end.minute;
    return minutes == 23 * 60 + 59 ? 1440 : minutes;
  }

  String? get error {
    if (days.isEmpty) return 'Elige al menos un día.';
    if (_endMinutes <= _startMinutes) return 'La hora final debe ser posterior a la inicial.';
    return null;
  }

  WeeklyTimeRange toRange() => WeeklyTimeRange(
    weekdays: days,
    startMinuteOfDay: _startMinutes,
    endMinuteOfDay: _endMinutes,
  );

  /// `Lun a Vie`, `Todos los días` o `Lun, Mié`.
  String get daysLabel => describeDays(days);

  String get hoursLabel =>
      '${TimeFormat.parts(start.hour, start.minute)} – ${TimeFormat.parts(end.hour, end.minute)}';
}

/// Resume un conjunto de días de la semana.
String describeDays(Set<Weekday> days) {
  final ordered = Weekday.values.where(days.contains).toList();
  if (ordered.length == 7) return 'Todos los días';
  final consecutive = ordered.length >= 3 && ordered.last.index - ordered.first.index == ordered.length - 1;
  if (consecutive) {
    return '${TaskLabels.weekdaysShort[ordered.first.index]} a ${TaskLabels.weekdaysShort[ordered.last.index]}';
  }
  return ordered.map((day) => TaskLabels.weekdaysShort[day.index]).join(', ');
}

/// Las letras de los días, como en el artifact: «L–D», «L–V» o «L, X, V».
String compactDays(Set<Weekday> days) {
  const letters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  final ordered = Weekday.values.where(days.contains).toList();
  if (ordered.isEmpty) return '';
  final consecutive = ordered.length >= 3 && ordered.last.index - ordered.first.index == ordered.length - 1;
  if (consecutive) return '${letters[ordered.first.index]}–${letters[ordered.last.index]}';
  return ordered.map((day) => letters[day.index]).join(', ');
}

/// «L–D 12–13»: los días y las horas, cortos.
String compactRange(EditableRange range) {
  final end = range._endMinutes;
  final endText = end == 1440 ? '24' : TimeFormat.compact(end ~/ 60, end % 60);
  return '${compactDays(range.days)} ${TimeFormat.compact(range.start.hour, range.start.minute)}–$endText';
}

/// El icono de una rutina según su nombre (🍽 Almuerzo, 🚌 Transporte…).
IconData routineIcon(String name) {
  final n = name.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);
  if (has(['almuerzo', 'comida', 'cena', 'desayuno', 'comer', 'merienda'])) return Icons.restaurant_rounded;
  if (has(['transporte', 'bus', 'viaje', 'camino', 'traslado', 'metro', 'carro'])) return Icons.directions_bus_rounded;
  if (has(['clase', 'universidad', 'colegio', 'estudio', 'curso'])) return Icons.school_rounded;
  if (has(['trabajo', 'oficina', 'turno'])) return Icons.work_rounded;
  if (has(['gimnasio', 'deporte', 'entren', 'correr', 'fútbol', 'futbol'])) return Icons.fitness_center_rounded;
  if (has(['descanso', 'siesta', 'dormir'])) return Icons.bedtime_rounded;
  if (has(['misa', 'iglesia', 'medita', 'yoga'])) return Icons.self_improvement_rounded;
  return Icons.repeat_rounded;
}

/// Rutinas (C&A4) u horarios: un grupo con una fila por cada uno (icono,
/// nombre, «L–D 12–13» y ›) y, abajo, «Agregar rutina». Al tocar una fila se
/// edita en una ventana, sin formularios siempre desplegados.
class RangeListEditor extends StatelessWidget {
  const RangeListEditor({
    super.key,
    required this.ranges,
    required this.onChanged,
    this.withName = false,
    this.addLabel = 'Añadir horario',
    this.emptyLabel = 'Sin horarios.',
  });

  final List<EditableRange> ranges;
  final VoidCallback onChanged;

  /// Las rutinas llevan nombre; los horarios de disponibilidad, no.
  final bool withName;
  final String addLabel;
  final String emptyLabel;

  Future<void> _edit(BuildContext context, EditableRange? range) async {
    final result = await showRangeEditor(context, range: range, withName: withName);
    if (result == null) return;
    if (result.delete) {
      ranges.remove(range);
    } else if (range == null) {
      ranges.add(result.range!);
    } else {
      ranges[ranges.indexOf(range)] = result.range!;
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget row(EditableRange range, bool first) {
      final named = withName && range.name.trim().isNotEmpty;
      return InkWell(
        key: ValueKey('range-${range.name.isEmpty ? range.hoursLabel : range.name}'),
        onTap: () => _edit(context, range),
        child: Container(
          padding: context.pad(11, 8, 11, 8),
          decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: moody.stroke))),
          child: Row(
            children: [
              Container(
                width: context.px(22),
                height: context.px(22),
                decoration: BoxDecoration(color: moody.surfaceSunken, borderRadius: BorderRadius.circular(context.px(7))),
                child: Icon(named ? routineIcon(range.name) : Icons.schedule_rounded, size: context.px(12), color: moody.textSecondary),
              ),
              SizedBox(width: context.px(9)),
              Expanded(
                child: Text(
                  named ? range.name : range.daysLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)),
                ),
              ),
              SizedBox(width: context.px(9)),
              Text(
                named ? compactRange(range) : range.hoursLabel,
                style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(10.5)),
              ),
              SizedBox(width: context.px(6)),
              Icon(Icons.chevron_right_rounded, size: context.px(14), color: moody.textMuted),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ranges.isEmpty)
          Padding(
            padding: context.pad(8, 10, 8, 10),
            child: Text(emptyLabel, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10.5))),
          )
        else
          // `.group`: una tarjeta blanca y flotante con filas finas.
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: Superficie.sombra(context)),
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: [for (final (i, range) in ranges.indexed) row(range, i == 0)]),
            ),
          ),
        SizedBox(height: context.px(12)),
        MoodyButton.secondary(key: const ValueKey('range-add'), label: addLabel, onPressed: () => _edit(context, null)),
      ],
    );
  }
}

/// Resultado del panel: el rango guardado o la orden de eliminarlo.
class RangeEditResult {
  const RangeEditResult.saved(EditableRange this.range) : delete = false;
  const RangeEditResult.deleted() : range = null, delete = true;

  final EditableRange? range;
  final bool delete;
}

Future<RangeEditResult?> showRangeEditor(
  BuildContext context, {
  EditableRange? range,
  bool withName = true,
}) => showMoodyDialog<RangeEditResult>(
  context,
  maxWidth: 440,
  builder: (_) => _RangeEditor(range: range, withName: withName),
);

class _RangeEditor extends StatefulWidget {
  const _RangeEditor({required this.range, required this.withName});

  final EditableRange? range;
  final bool withName;

  @override
  State<_RangeEditor> createState() => _RangeEditorState();
}

class _RangeEditorState extends State<_RangeEditor> {
  static const _suggestions = ['Almuerzo', 'Cena', 'Clases', 'Trabajo', 'Descanso'];

  late final _name = TextEditingController(text: widget.range?.name ?? '');
  late final Set<Weekday> _days = {...?widget.range?.days};

  /// Una rutina nueva no trae horas: nadie almuerza a una hora impuesta.
  late TimeOfDay? _start = widget.range?.start;
  late TimeOfDay? _end = widget.range?.end;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  EditableRange? get _draft {
    final start = _start;
    final end = _end;
    if (start == null || end == null) return null;
    return EditableRange(days: {..._days}, start: start, end: end, name: _name.text.trim());
  }

  String? get _problem {
    if (widget.withName && _name.text.trim().isEmpty) return null;
    if (_start == null || _end == null || _days.isEmpty) return null;
    return _draft?.error;
  }

  bool get _valid {
    final draft = _draft;
    if (draft == null || draft.error != null) return false;
    return !widget.withName || draft.name.isNotEmpty;
  }

  /// La rueda del fin arranca una hora después del inicio; no es un valor elegido.
  int? get _suggestedEndHour => _start == null ? null : (_start!.hour + 1) % 24;

  /// Qué hora se está eligiendo: el selector se contrae al confirmar.
  bool? _pickingStart;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final existing = widget.range != null;
    return SheetScaffold(
      title: widget.withName
          ? (existing ? 'Rutina' : 'Nueva rutina')
          : (existing ? 'Horario' : 'Nuevo horario'),
      actions: [
        if (existing)
          TextButton(
            key: const ValueKey('range-delete'),
            onPressed: () => Navigator.pop(context, const RangeEditResult.deleted()),
            child: const Text('Eliminar', style: TextStyle(color: AppColors.red)),
          ),
        FilledButton(
          key: const ValueKey('range-save'),
          onPressed: _valid ? () => Navigator.pop(context, RangeEditResult.saved(_draft!)) : null,
          child: const Text('Guardar'),
        ),
      ],
      children: [
        if (widget.withName) ...[
          TextField(
            key: const ValueKey('range-name'),
            controller: _name,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(isDense: true, hintText: '¿Qué actividad es?'),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final name in _suggestions)
                ActionChip(
                  key: ValueKey('range-name-$name'),
                  visualDensity: VisualDensity.compact,
                  label: Text(name),
                  onPressed: () => setState(() => _name.text = name),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('range-start'),
                onPressed: () => setState(() => _pickingStart = _pickingStart == true ? null : true),
                child: Text(_start == null ? 'Inicio' : TimeFormat.parts(_start!.hour, _start!.minute)),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded, size: 16, color: moody.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('range-end'),
                onPressed: () => setState(() => _pickingStart = _pickingStart == false ? null : false),
                child: Text(_end == null ? 'Fin' : TimeFormat.parts(_end!.hour, _end!.minute)),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _pickingStart == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TimeWheel(
                    key: ValueKey('range-wheel-$_pickingStart'),
                    hour: _pickingStart! ? _start?.hour : (_end?.hour ?? _suggestedEndHour),
                    minute: _pickingStart! ? _start?.minute : (_end?.minute ?? _start?.minute),
                    allowNone: false,
                    onChanged: (time) => setState(() {
                      if (_pickingStart!) {
                        _start = time;
                      } else {
                        _end = time;
                      }
                      _pickingStart = null;
                    }),
                  ),
                ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final day in Weekday.values)
              FilterChip(
                key: ValueKey('range-day-${day.name}'),
                label: Text(TaskLabels.weekdaysShort[day.index]),
                selected: _days.contains(day),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (selected) => setState(() => selected ? _days.add(day) : _days.remove(day)),
              ),
          ],
        ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_problem!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
          ),
      ],
    );
  }
}
