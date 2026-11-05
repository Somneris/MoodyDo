// Qué hace: Rango de horas y editor de los horarios de descanso.
// Usado por: screens/onboarding_screen.dart, screens/profile_screen.dart
// Depende de: models/user_profile.dart, services/time_format.dart,
//   theme/app_theme.dart, widgets/ui_kit.dart
// Notas: Lo comparten el cuestionario y el Perfil.
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Rango de horas con su valor escrito. Las horas mayores a 24 son del día
/// siguiente (acostarse a las 25 es a la 1:00).
class HourRangeCard extends StatelessWidget {
  const HourRangeCard({
    super.key,
    required this.values,
    required this.onChanged,
    this.min = 5,
    this.max = 24,
  });

  final RangeValues values;
  final ValueChanged<RangeValues> onChanged;
  final double min;
  final double max;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return MoodyCard(
      depth: 0,
      color: moody.surfaceSunken,
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 2),
      child: Column(
        children: [
          Text(
            '${TimeFormat.hour(values.start.round())} – ${TimeFormat.hour(values.end.round())}',
            style: AppText.metric.copyWith(fontSize: 18, color: moody.textPrimary),
          ),
          RangeSlider(
            values: values,
            min: min,
            max: max,
            divisions: (max - min).round(),
            labels: RangeLabels(TimeFormat.hour(values.start.round()), TimeFormat.hour(values.end.round())),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Editor de los horarios de descanso, con rangos.
class SleepEditor extends StatelessWidget {
  const SleepEditor({super.key, required this.value, required this.onChanged});

  static const defaultWindow = SleepWindow(
    bedtimeEarliest: 22 * 60,
    bedtimeLatest: 1 * 60,
    wakeEarliest: 6 * 60,
    wakeLatest: 9 * 60,
  );

  final SleepWindow value;
  final ValueChanged<SleepWindow> onChanged;

  /// Las madrugadas se representan después de las 24 para que el rango sea continuo.
  static double bedHour(int minutes) => minutes / 60 < 12 ? minutes / 60 + 24 : minutes / 60;

  static int _minutes(double hour) => (hour.round() % 24) * 60;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Me acuesto entre', style: AppText.caption.copyWith(color: moody.textSecondary)),
        const SizedBox(height: 4),
        HourRangeCard(
          key: const ValueKey('sleep-bedtime'),
          values: RangeValues(bedHour(value.bedtimeEarliest), bedHour(value.bedtimeLatest)),
          min: 19,
          max: 30,
          onChanged: (range) => onChanged(SleepWindow(
            bedtimeEarliest: _minutes(range.start),
            bedtimeLatest: _minutes(range.end),
            wakeEarliest: value.wakeEarliest,
            wakeLatest: value.wakeLatest,
          )),
        ),
        const SizedBox(height: 8),
        Text('Me levanto entre', style: AppText.caption.copyWith(color: moody.textSecondary)),
        const SizedBox(height: 4),
        HourRangeCard(
          key: const ValueKey('sleep-wake'),
          values: RangeValues(value.wakeEarliest / 60, value.wakeLatest / 60),
          min: 3,
          max: 14,
          onChanged: (range) => onChanged(SleepWindow(
            bedtimeEarliest: value.bedtimeEarliest,
            bedtimeLatest: value.bedtimeLatest,
            wakeEarliest: _minutes(range.start),
            wakeLatest: _minutes(range.end),
          )),
        ),
      ],
    );
  }
}
