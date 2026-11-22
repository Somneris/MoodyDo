// Qué hace: 10 · Rutinas (C&A4): cada una con sus días y horas.
// Usado por: pantallas/s07_agenda/agenda.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/preferencias.dart
// Depende de: models/user_profile.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s00_lenguaje_visual/ventanas.dart,
//   pantallas/s02_escribir/campos.dart, services/time_format.dart
import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/time_format.dart';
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

/// Lista compacta de rutinas u horarios. Cada uno es una tarjeta pequeña; al
/// tocarla se edita en un panel, sin formularios siempre desplegados.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ranges.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(emptyLabel, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted)),
          ),
        for (final range in ranges)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: moody.surfaceSunken,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                key: ValueKey('range-${range.name.isEmpty ? range.hoursLabel : range.name}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => _edit(context, range),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              withName && range.name.trim().isNotEmpty ? range.name : range.daysLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 14),
                            ),
                            Text(
                              withName ? '${range.daysLabel} · ${range.hoursLabel}' : range.hoursLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 18, color: moody.textMuted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Center(
          child: TextButton.icon(
            key: const ValueKey('range-add'),
            onPressed: () => _edit(context, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(addLabel),
          ),
        ),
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
