// Qué hace: 10 · Editores de sueño (C&A3) y franjas productivas.
// Usado por: pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/preferencias.dart
// Depende de: models/user_profile.dart, pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/campos.dart,
//   services/time_format.dart
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/superficie.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../models/user_profile.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s02_escribir/campos.dart' show showTimeDialog;

/// Horario de una franja, para mostrarlo junto a su nombre.
String periodHours(ProductivePeriod period) => '${TimeFormat.clockMinutes(period.startHour * 60)} – ${TimeFormat.clockMinutes((period.endHour % 24) * 60)}';

IconData periodIcon(ProductivePeriod period) => switch (period) {
  ProductivePeriod.earlyMorning => Icons.wb_twilight_rounded,
  ProductivePeriod.morning => Icons.light_mode_rounded,
  ProductivePeriod.afterNoon => Icons.wb_sunny_rounded,
  ProductivePeriod.afternoon => Icons.sunny_snowing,
  ProductivePeriod.night => Icons.nightlight_round,
  ProductivePeriod.lateNight => Icons.bedtime_rounded,
};

/// Sueño con márgenes de media hora a cada lado de la hora de acostarse y
/// de levantarse.
SleepWindow sleepAt({required int bedMinute, required int wakeMinute, int margin = 30}) => SleepWindow(
  bedtimeEarliest: (bedMinute - margin) % (24 * 60),
  bedtimeLatest: (bedMinute + margin) % (24 * 60),
  wakeEarliest: (wakeMinute - margin) % (24 * 60),
  wakeLatest: (wakeMinute + margin) % (24 * 60),
);

/// Franjas elegidas que caen sobre todo (más de la mitad) en el sueño.
List<ProductivePeriod> periodsInSleep(Set<ProductivePeriod> periods, SleepWindow sleep) => [
  for (final period in ProductivePeriod.values)
    if (periods.contains(period) && [for (var hour = period.startHour; hour < period.endHour; hour++) hour * 60 + 30].where(sleep.sleepsAt).length * 2 > period.endHour - period.startHour) period,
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
/// Márgenes de sueño: «me acuesto entre … y …» y «me levanto entre … y …».
/// La energía empieza en 100 % a mitad del margen de levantarse y llega a
/// 5 % a mitad del de acostarse.
class SleepTimesEditor extends StatelessWidget {
  const SleepTimesEditor({super.key, required this.sleep, required this.onChanged});

  final SleepWindow sleep;
  final ValueChanged<SleepWindow> onChanged;

  SleepWindow _with({int? bedFrom, int? bedTo, int? wakeFrom, int? wakeTo}) =>
      SleepWindow(bedtimeEarliest: bedFrom ?? sleep.bedtimeEarliest, bedtimeLatest: bedTo ?? sleep.bedtimeLatest, wakeEarliest: wakeFrom ?? sleep.wakeEarliest, wakeLatest: wakeTo ?? sleep.wakeLatest);

  /// Al mover un extremo más allá del otro, el otro lo acompaña (un margen
  /// nunca queda al revés ni mayor de 3 horas).
  static (int, int) _ordered(int from, int to, {required bool movedFrom}) {
    final span = (to - from) % (24 * 60);
    if (span <= 180) return (from, to);
    return movedFrom ? (from, from) : (to, to);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final hours = sleep.midHours;
    String h(double value) => value.toStringAsFixed(value % 1 == 0 ? 0 : 1);
    Widget range({required String label, required IconData icon, required String keyPrefix, required int from, required int to, required void Function(int from, int to) onPick}) {
      // `.bigfield` (C&A3): la etiqueta pequeña y las dos horas grandes.
      Widget time(String key, String label, int minute, ValueChanged<int> onPicked) => InkWell(
        key: ValueKey(key),
        borderRadius: BorderRadius.circular(context.px(10)),
        onTap: () async {
          final picked = await showTimeDialog(context, title: label, hour: minute ~/ 60, minute: minute % 60);
          final value = picked?.time;
          if (value != null) onPicked(value.hour * 60 + value.minute);
        },
        child: Padding(
          padding: context.pad(6, 2, 6, 2),
          child: Text(
            TimeFormat.clockMinutes(minute),
            style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(24), decoration: TextDecoration.underline, decorationColor: moody.textMuted.withValues(alpha: .4)),
          ),
        ),
      );
      return Container(
        padding: context.pad(12, 12, 12, 12),
        decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: Superficie.sombra(context)),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: context.px(12), color: AppColors.electricBlue),
                SizedBox(width: context.px(4)),
                Text(
                  label,
                  style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(10)),
                ),
              ],
            ),
            SizedBox(height: context.px(4)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  time('$keyPrefix-from', 'Desde', from, (minute) {
                    final (a, b) = _ordered(minute, to, movedFrom: true);
                    onPick(a, b);
                  }),
                  Text(
                    ' y ',
                    style: AppText.headline.copyWith(color: moody.textSecondary, fontSize: context.px(18)),
                  ),
                  time('$keyPrefix-to', 'Hasta', to, (minute) {
                    final (a, b) = _ordered(from, minute, movedFrom: false);
                    onPick(a, b);
                  }),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        range(
          label: 'Me acuesto entre',
          icon: Icons.bedtime_rounded,
          keyPrefix: 'sleep-bed',
          from: sleep.bedtimeEarliest,
          to: sleep.bedtimeLatest,
          onPick: (from, to) => onChanged(_with(bedFrom: from, bedTo: to)),
        ),
        const SizedBox(height: 14),
        range(
          label: 'Me levanto entre',
          icon: Icons.wb_sunny_rounded,
          keyPrefix: 'sleep-wake',
          from: sleep.wakeEarliest,
          to: sleep.wakeLatest,
          onPick: (from, to) => onChanged(_with(wakeFrom: from, wakeTo: to)),
        ),
        const SizedBox(height: 14),
        Text(
          sleep.minHours == sleep.maxHours ? 'Duermes unas ${h(hours)} h.' : 'Duermes entre ${h(sleep.minHours)} y ${h(sleep.maxHours)} h.',
          key: const ValueKey('sleep-hours'),
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'Moody nunca te recomienda nada en este horario. Tu energía empieza en 100 % a las ${TimeFormat.clockMinutes(sleep.wakeMinute)} '
          'y llega a 5 % a las ${TimeFormat.clockMinutes(sleep.bedMinute)}.',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: moody.textSecondary),
        ),
      ],
    );
  }
}

/// Franjas de mayor rendimiento con su horario; hasta [UserProfile.maxProductivePeriods].
class PeriodPicker extends StatelessWidget {
  const PeriodPicker({super.key, required this.selected, required this.onChanged, this.suggested});

  final Set<ProductivePeriod> selected;

  /// PR4: la franja donde de verdad completas, resaltada.
  final ProductivePeriod? suggested;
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
                    border: Border.all(color: selected.contains(period) ? AppColors.leaf : moody.stroke, width: selected.contains(period) ? 1.5 : 1),
                  ),
                  child: Row(
                    children: [
                      Icon(periodIcon(period), color: selected.contains(period) ? AppColors.leaf : moody.textSecondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(child: Text(period.label, style: AppText.body.copyWith(color: moody.textPrimary))),
                                if (period == suggested)
                                  Container(
                                    key: const ValueKey('period-suggested'),
                                    margin: const EdgeInsets.only(left: 6),
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(color: AppColors.leaf, borderRadius: BorderRadius.circular(99)),
                                    child: Text('Sugerida', style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 10.5)),
                                  ),
                              ],
                            ),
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
