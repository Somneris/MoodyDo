// Qué hace: Editor de rangos semanales de disponibilidad y rutinas.
// Usado por: screens/flows.dart, screens/profile_screen.dart
// Depende de: models/user_profile.dart, theme/app_theme.dart, widgets/sheets.dart,
//   widgets/ui_kit.dart
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import 'routine_editor.dart';
import 'sheets.dart';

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
