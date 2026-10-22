import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../theme/app_theme.dart';

class AvailabilitySetupSheet extends StatefulWidget {
  const AvailabilitySetupSheet({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<AvailabilitySetupSheet> createState() => _AvailabilitySetupSheetState();
}

class _AvailabilitySetupSheetState extends State<AvailabilitySetupSheet> {
  late final WeeklyTimeRange? _editingRange =
      widget.profile.usualAvailability.isEmpty
      ? null
      : widget.profile.usualAvailability.first;
  late final Set<Weekday> _selectedDays = _editingRange == null
      ? {}
      : Set.of(_editingRange.weekdays);
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 17, minute: 0);

  @override
  void initState() {
    super.initState();
    final range = _editingRange;
    if (range != null) {
      _start = _timeOfDay(range.startMinuteOfDay);
      _end = _timeOfDay(range.endMinuteOfDay);
    }
  }

  static const _dayLabels = {
    Weekday.monday: 'Lun',
    Weekday.tuesday: 'Mar',
    Weekday.wednesday: 'Mié',
    Weekday.thursday: 'Jue',
    Weekday.friday: 'Vie',
    Weekday.saturday: 'Sáb',
    Weekday.sunday: 'Dom',
  };

  Future<void> _chooseTime({required bool start}) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (start) {
        _start = selected;
      } else {
        _end = selected;
      }
    });
  }

  void _save() {
    if (_selectedDays.isEmpty || _minuteOfDay(_end) <= _minuteOfDay(_start)) {
      return;
    }
    final nextRange = WeeklyTimeRange(
      weekdays: _selectedDays,
      startMinuteOfDay: _minuteOfDay(_start),
      endMinuteOfDay: _minuteOfDay(_end),
    );
    final ranges =
        widget.profile.usualAvailability
            .where((range) => !identical(range, _editingRange))
            .toList()
          ..add(nextRange);
    Navigator.of(
      context,
    ).pop(widget.profile.copyWith(usualAvailability: ranges));
  }

  @override
  Widget build(BuildContext context) {
    final validRange = _minuteOfDay(_end) > _minuteOfDay(_start);
    return SingleChildScrollView(
      key: const ValueKey('availability-scroll-view'),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Disponibilidad habitual', style: AppText.cardTitle),
            const SizedBox(height: 5),
            const Text(
              'Selecciona los días y el intervalo en que normalmente puedes trabajar.',
              style: AppText.body,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: Weekday.values.map((day) {
                final selected = _selectedDays.contains(day);
                return FilterChip(
                  label: Text(_dayLabels[day]!),
                  selected: selected,
                  onSelected: (value) => setState(() {
                    if (value) {
                      _selectedDays.add(day);
                    } else {
                      _selectedDays.remove(day);
                    }
                  }),
                  showCheckmark: false,
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _chooseTime(start: true),
                    icon: const Icon(Icons.login_rounded),
                    label: Text('Desde ${_start.format(context)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _chooseTime(start: false),
                    icon: const Icon(Icons.logout_rounded),
                    label: Text('Hasta ${_end.format(context)}'),
                  ),
                ),
              ],
            ),
            if (_selectedDays.isEmpty || !validRange)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _selectedDays.isEmpty
                      ? 'Selecciona al menos un día.'
                      : 'La hora final debe ser posterior a la inicial.',
                  style: const TextStyle(color: AppColors.priorityRed),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              runAlignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: _selectedDays.isNotEmpty && validRange
                      ? _save
                      : null,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Guardar disponibilidad'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  int _minuteOfDay(TimeOfDay time) => time.hour * 60 + time.minute;

  TimeOfDay _timeOfDay(int minuteOfDay) =>
      TimeOfDay(hour: minuteOfDay ~/ 60, minute: minuteOfDay % 60);
}
