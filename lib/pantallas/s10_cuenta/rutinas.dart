// Qué hace: 10 · Rutinas (C&A4): cada una con sus días y horas.
// Usado por: pantallas/s07_agenda/agenda.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/preferencias.dart
// Depende de: models/user_profile.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/ruedas.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/time_format.dart
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/ruedas.dart';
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
                decoration: BoxDecoration(color: const Color(0xFF17A2B8).withValues(alpha: .15), borderRadius: BorderRadius.circular(context.px(7))),
                child: Icon(named ? routineIcon(range.name) : Icons.schedule_rounded, size: context.px(12), color: const Color(0xFF17A2B8)),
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
}) => showModalBottomSheet<RangeEditResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  backgroundColor: context.moody.background,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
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

  /// Las ruedas están siempre a la vista; una rutina nueva empieza al mediodía.
  late TimeOfDay _start = widget.range?.start ?? const TimeOfDay(hour: 12, minute: 0);
  late TimeOfDay _end = widget.range?.end ?? const TimeOfDay(hour: 13, minute: 0);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  EditableRange get _draft => EditableRange(days: {..._days}, start: _start, end: _end, name: _name.text.trim());

  String? get _problem => _days.isEmpty ? null : _draft.error;

  bool get _valid => _draft.error == null && (!widget.withName || _draft.name.isNotEmpty);

  bool get _changed {
    final old = widget.range;
    return old == null || old.name != _draft.name || old.start != _start || old.end != _end || !setEquals(old.days, _days);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final existing = widget.range != null;
    Widget label(String text) => Padding(
      padding: EdgeInsets.only(top: context.px(12), bottom: context.px(6)),
      child: Text(text, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
    );
    Widget time(String text, String prefix, TimeOfDay value, ValueChanged<TimeOfDay> onPick) => Column(
      children: [
        Text(text, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(9))),
        SizedBox(height: context.px(3)),
        TimeWheels(
          keyPrefix: prefix,
          minute: value.hour * 60 + value.minute,
          onChanged: (minute) => onPick(TimeOfDay(hour: minute ~/ 60, minute: minute % 60)),
        ),
      ],
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          key: const ValueKey('range-sheet'),
          padding: context.pad(14, 9, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.withName ? routineIcon(_name.text) : Icons.schedule_rounded, size: context.px(12), color: const Color(0xFF17A2B8)),
                  SizedBox(width: context.px(4)),
                  Text(
                    widget.withName ? (existing ? 'Rutina' : 'Nueva rutina') : (existing ? 'Horario' : 'Nuevo horario'),
                    style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9)),
                  ),
                ],
              ),
              if (widget.withName) ...[
                TextField(
                  key: const ValueKey('range-name'),
                  controller: _name,
                  onChanged: (_) => setState(() {}),
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(18)),
                  decoration: const InputDecoration(isDense: true, filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, hintText: '¿Qué actividad es?'),
                ),
                if (!existing)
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
              ],
              label('¿A qué hora?'),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    time('Empieza', 'range-start', _start, (value) => setState(() => _start = value)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.px(8)),
                      child: Icon(Icons.arrow_forward_rounded, size: context.px(12), color: moody.textMuted),
                    ),
                    time('Termina', 'range-end', _end, (value) => setState(() => _end = value)),
                  ],
                ),
              ),
              label('¿Qué días?'),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final day in Weekday.values)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.px(2.5)),
                      child: Semantics(
                        selected: _days.contains(day),
                        button: true,
                        child: InkResponse(
                          key: ValueKey('range-day-${day.name}'),
                          radius: context.px(16),
                          onTap: () => setState(() => _days.contains(day) ? _days.remove(day) : _days.add(day)),
                          child: AnimatedContainer(
                            duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
                            width: context.px(26),
                            height: context.px(26),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: _days.contains(day) ? const Color(0xFF1C8F66) : moody.surfaceSunken),
                            child: Text(
                              const ['L', 'M', 'X', 'J', 'V', 'S', 'D'][day.index],
                              style: AppText.pill.copyWith(color: _days.contains(day) ? Colors.white : moody.textSecondary, fontSize: context.px(10.5)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (_problem != null)
                Padding(
                  padding: EdgeInsets.only(top: context.px(6)),
                  child: Text(_problem!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
                ),
              SizedBox(height: context.px(14)),
              MoodyButton(
                key: const ValueKey('range-save'),
                label: 'Guardar',
                onPressed: _valid && _changed ? () => Navigator.pop(context, RangeEditResult.saved(_draft)) : null,
              ),
              if (existing)
                MoodyButton.link(key: const ValueKey('range-delete'), label: 'Eliminar', onPressed: () => Navigator.pop(context, const RangeEditResult.deleted())),
            ],
          ),
        ),
      ),
    );
  }
}
