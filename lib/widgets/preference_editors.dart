// Qué hace: Editores compartidos de sueño y momentos de rendimiento, y el aviso
//   cuando una franja cae en el sueño.
// Usado por: screens/onboarding_screen.dart, screens/profile_screen.dart
// Depende de: models/user_profile.dart, services/time_format.dart,
//   theme/app_theme.dart, widgets/task_fields.dart, widgets/ui_kit.dart
// Notas: Los usan la configuración inicial y el Perfil.
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'task_fields.dart' show showTimeDialog;
import 'ui_kit.dart';

/// Horario de una franja, para mostrarlo junto a su nombre.
String periodHours(ProductivePeriod period) =>
    '${TimeFormat.clockMinutes(period.startHour * 60)} – ${TimeFormat.clockMinutes((period.endHour % 24) * 60)}';

IconData periodIcon(ProductivePeriod period) => switch (period) {
  ProductivePeriod.earlyMorning => Icons.wb_twilight_rounded,
  ProductivePeriod.morning => Icons.light_mode_rounded,
  ProductivePeriod.afterNoon => Icons.wb_sunny_rounded,
  ProductivePeriod.afternoon => Icons.sunny_snowing,
  ProductivePeriod.night => Icons.nightlight_round,
  ProductivePeriod.lateNight => Icons.bedtime_rounded,
};

/// Sueño con una sola hora de acostarse y de levantarse.
SleepWindow sleepAt({required int bedMinute, required int wakeMinute}) => SleepWindow(
  bedtimeEarliest: bedMinute,
  bedtimeLatest: bedMinute,
  wakeEarliest: wakeMinute,
  wakeLatest: wakeMinute,
);

/// Franjas elegidas que caen sobre todo (más de la mitad) en el sueño.
List<ProductivePeriod> periodsInSleep(Set<ProductivePeriod> periods, SleepWindow sleep) => [
  for (final period in ProductivePeriod.values)
    if (periods.contains(period) &&
        [for (var hour = period.startHour; hour < period.endHour; hour++) hour * 60 + 30].where(sleep.sleepsAt).length * 2 >
            period.endHour - period.startHour)
      period,
];

/// Pregunta qué corregir si una franja cae en el sueño. Devuelve `keep`,
/// `sleep` o `periods` (o `null` si no hay contradicción o se cerró).
Future<String?> askPeriodConflict(BuildContext context, Set<ProductivePeriod> periods, SleepWindow sleep) async {
  final clash = periodsInSleep(periods, sleep);
  if (clash.isEmpty) return 'keep';
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('period-conflict'),
      title: const Text('Esto no coincide'),
      content: Text(
        '${clash.map((p) => '${p.label} (${periodHours(p)})').join(' y ')} cae en tu horario de sueño '
        '(${TimeFormat.clockMinutes(sleep.bedMinute)} a ${TimeFormat.clockMinutes(sleep.wakeMinute)}). ¿Quieres corregirlo?',
      ),
      actions: [
        TextButton(key: const ValueKey('conflict-keep'), onPressed: () => Navigator.pop(context, 'keep'), child: const Text('Así está bien')),
        TextButton(key: const ValueKey('conflict-fix-sleep'), onPressed: () => Navigator.pop(context, 'sleep'), child: const Text('Ajustar sueño')),
        FilledButton(key: const ValueKey('conflict-fix-periods'), onPressed: () => Navigator.pop(context, 'periods'), child: const Text('Cambiar franjas')),
      ],
    ),
  );
}

/// Horas de acostarse y levantarse, cada una con una ventana pequeña.
class SleepTimesEditor extends StatelessWidget {
  const SleepTimesEditor({super.key, required this.bedMinute, required this.wakeMinute, required this.onChanged});

  final int bedMinute;
  final int wakeMinute;
  final void Function(int bedMinute, int wakeMinute) onChanged;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final hours = ((wakeMinute - bedMinute) % (24 * 60)) / 60;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _TimeTile(
                key: const ValueKey('sleep-bed'),
                icon: Icons.bedtime_rounded,
                label: 'Me acuesto',
                minute: bedMinute,
                onPick: (minute) => onChanged(minute, wakeMinute),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TimeTile(
                key: const ValueKey('sleep-wake'),
                icon: Icons.wb_sunny_rounded,
                label: 'Me levanto',
                minute: wakeMinute,
                onPick: (minute) => onChanged(bedMinute, minute),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Duermes unas ${hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1)} h.',
          key: const ValueKey('sleep-hours'),
          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'Te propondré actividades de ${TimeFormat.clockMinutes(wakeMinute)} a ${TimeFormat.clockMinutes(bedMinute)}.',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: moody.textSecondary),
        ),
      ],
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({super.key, required this.icon, required this.label, required this.minute, required this.onPick});

  final IconData icon;
  final String label;
  final int minute;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return MoodyCard(
      depth: 2,
      padding: const EdgeInsets.symmetric(vertical: 14),
      onTap: () async {
        final picked = await showTimeDialog(context, title: label, hour: minute ~/ 60, minute: minute % 60);
        final time = picked?.time;
        if (time != null) onPick(time.hour * 60 + time.minute);
      },
      child: Column(
        children: [
          Icon(icon, color: AppColors.electricBlue),
          const SizedBox(height: 4),
          Text(label, style: AppText.caption.copyWith(color: moody.textSecondary)),
          Text(TimeFormat.clockMinutes(minute), style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: 24)),
        ],
      ),
    );
  }
}

/// Franjas de mayor rendimiento con su horario; hasta [UserProfile.maxProductivePeriods].
class PeriodPicker extends StatelessWidget {
  const PeriodPicker({super.key, required this.selected, required this.onChanged});

  final Set<ProductivePeriod> selected;
  final ValueChanged<Set<ProductivePeriod>> onChanged;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      children: [
        for (final period in ProductivePeriod.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              selected: selected.contains(period),
              button: true,
              child: InkWell(
                key: ValueKey('period-${period.name}'),
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  if (selected.contains(period)) {
                    onChanged({...selected}..remove(period));
                  } else if (selected.length < UserProfile.maxProductivePeriods) {
                    onChanged({...selected, period});
                  }
                },
                child: AnimatedContainer(
                  duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(
                    color: selected.contains(period) ? AppColors.leaf.withValues(alpha: 0.14) : moody.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected.contains(period) ? AppColors.leaf : moody.stroke,
                      width: selected.contains(period) ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(periodIcon(period), color: selected.contains(period) ? AppColors.leaf : moody.textSecondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(period.label, style: AppText.body.copyWith(color: moody.textPrimary)),
                            Text(periodHours(period), style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12)),
                          ],
                        ),
                      ),
                      AnimatedScale(
                        scale: selected.contains(period) ? 1 : 0,
                        duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                        child: const Icon(Icons.check_circle_rounded, color: AppColors.leaf, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
