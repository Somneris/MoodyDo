// Qué hace: Editor de rangos semanales de disponibilidad y rutinas.
// Usado por: screens/flows.dart, screens/profile_screen.dart
// Depende de: models/user_profile.dart, theme/app_theme.dart, widgets/sheets.dart,
//   widgets/ui_kit.dart
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import 'sheets.dart';
import 'ui_kit.dart';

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
}

/// Lista de rangos semanales con alta, baja y edición en línea.
class RangeListEditor extends StatefulWidget {
  const RangeListEditor({
    super.key,
    required this.ranges,
    required this.onChanged,
    this.withName = false,
    this.addLabel = 'Añadir horario',
    this.emptyLabel = 'Sin horarios.',
    this.defaultStart = const TimeOfDay(hour: 9, minute: 0),
    this.defaultEnd = const TimeOfDay(hour: 17, minute: 0),
  });

  final List<EditableRange> ranges;
  final VoidCallback onChanged;
  final bool withName;
  final String addLabel;
  final String emptyLabel;
  final TimeOfDay defaultStart;
  final TimeOfDay defaultEnd;

  @override
  State<RangeListEditor> createState() => _RangeListEditorState();
}

class _RangeListEditorState extends State<RangeListEditor> {
  void _changed() {
    setState(() {});
    widget.onChanged();
  }

  Future<void> _pick(EditableRange range, {required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? range.start : range.end,
    );
    if (picked == null) return;
    if (start) {
      range.start = picked;
    } else {
      range.end = picked;
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.ranges.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(widget.emptyLabel, style: AppText.body.copyWith(color: moody.textMuted)),
          ),
        for (final range in widget.ranges) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: AppSurfaces.sunken(context, radius: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.withName)
                  Padding(
                    padding: const EdgeInsets.only(right: 6, bottom: 8),
                    child: TextFormField(
                      initialValue: range.name,
                      decoration: const InputDecoration(labelText: 'Nombre', isDense: true),
                      onChanged: (value) {
                        range.name = value;
                        widget.onChanged();
                      },
                    ),
                  ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final day in Weekday.values)
                      FilterChip(
                        label: Text(TaskLabels.weekdaysShort[day.index]),
                        selected: range.days.contains(day),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (selected) {
                          selected ? range.days.add(day) : range.days.remove(day);
                          _changed();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        children: [
                          TextButton.icon(
                            onPressed: () => _pick(range, start: true),
                            icon: const Icon(Icons.schedule_rounded, size: 18),
                            label: Text('Desde ${range.start.format(context)}'),
                          ),
                          TextButton.icon(
                            onPressed: () => _pick(range, start: false),
                            icon: const Icon(Icons.schedule_rounded, size: 18),
                            label: Text('Hasta ${range.end.format(context)}'),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: () {
                        widget.ranges.remove(range);
                        _changed();
                      },
                      icon: Icon(Icons.delete_outline_rounded, color: moody.textMuted),
                    ),
                  ],
                ),
                if (range.error != null)
                  Text(range.error!, style: AppText.caption.copyWith(color: AppColors.red)),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              widget.ranges.add(
                EditableRange(
                  days: {
                    Weekday.monday,
                    Weekday.tuesday,
                    Weekday.wednesday,
                    Weekday.thursday,
                    Weekday.friday,
                  },
                  start: widget.defaultStart,
                  end: widget.defaultEnd,
                ),
              );
              _changed();
            },
            icon: const Icon(Icons.add_rounded),
            label: Text(widget.addLabel),
          ),
        ),
      ],
    );
  }
}

/// Configuración rápida de la disponibilidad habitual, usada cuando se piden
/// recomendaciones sin disponibilidad configurada.
class AvailabilitySetupSheet extends StatefulWidget {
  const AvailabilitySetupSheet({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<AvailabilitySetupSheet> createState() => _AvailabilitySetupSheetState();
}

class _AvailabilitySetupSheetState extends State<AvailabilitySetupSheet> {
  late final List<EditableRange> _ranges = widget.profile.usualAvailability.isEmpty
      ? [
          EditableRange(
            days: {
              Weekday.monday,
              Weekday.tuesday,
              Weekday.wednesday,
              Weekday.thursday,
              Weekday.friday,
            },
            start: const TimeOfDay(hour: 9, minute: 0),
            end: const TimeOfDay(hour: 17, minute: 0),
          ),
        ]
      : widget.profile.usualAvailability.map(EditableRange.from).toList();

  bool get _valid => _ranges.isNotEmpty && _ranges.every((range) => range.error == null);

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Disponibilidad habitual',
      subtitle: 'Días y horas en las que puedes hacer tareas.',
      icon: Icons.event_available_rounded,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(
                  context,
                  widget.profile.copyWith(
                    usualAvailability: _ranges.map((range) => range.toRange()).toList(),
                  ),
                )
              : null,
          child: const Text('Guardar disponibilidad'),
        ),
      ],
      children: [
        RangeListEditor(
          ranges: _ranges,
          onChanged: () => setState(() {}),
          emptyLabel: 'Añade al menos un horario para recibir recomendaciones.',
        ),
      ],
    );
  }
}
