// Qué hace: 10 · Editores de sueño (C&A3) y franjas productivas.
// Usado por: pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/hojas_y_ventanas.dart, comun/componentes/ruedas_de_hora.dart,
//   comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, modelos/perfil.dart, servicios/formato_de_hora.dart
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/hojas_y_ventanas.dart';
import 'package:flutter/material.dart';

import '../../../comun/componentes/ruedas_de_hora.dart';
import '../../../comun/diseno/superficies.dart';

import '../../../comun/diseno/escala.dart';

import '../../../modelos/perfil.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';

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
  return showMoodyDialog<String>(
    context,
    maxWidth: 380,
    builder: (context) {
      final moody = context.moody;
      return SingleChildScrollView(
        key: const ValueKey('period-conflict'),
        padding: context.pad(18, 8, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: context.px(42),
                height: context.px(42),
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF7A55E8).withValues(alpha: .15)),
                child: Icon(Icons.bedtime_rounded, color: const Color(0xFF7A55E8), size: context.px(22)),
              ),
            ),
            SizedBox(height: context.px(9)),
            Text('Esto no coincide', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(16))),
            SizedBox(height: context.px(5)),
            Text(
              '${clash.map((p) => p.label).join(' y ')} (${clash.map(periodHours).join(' y ')}) cae en tu horario de sueño, de ${TimeFormat.clockMinutes(sleep.bedMinute)} a ${TimeFormat.clockMinutes(sleep.wakeMinute)}.',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11)),
            ),
            SizedBox(height: context.px(14)),
            MoodyButton(key: const ValueKey('conflict-fix-periods'), label: 'Cambiar mis franjas', onPressed: () => Navigator.pop(context, 'periods')),
            SizedBox(height: context.px(6)),
            MoodyButton.secondary(key: const ValueKey('conflict-fix-sleep'), label: 'Ajustar mi sueño', onPressed: () => Navigator.pop(context, 'sleep')),
            MoodyButton.link(key: const ValueKey('conflict-keep'), label: 'Así está bien', onPressed: () => Navigator.pop(context, 'keep')),
          ],
        ),
      );
    },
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
    final valid = hours >= 3 && hours <= 14;
    String h(double value) => value.toStringAsFixed(value % 1 == 0 ? 0 : 1);
    Widget range({required String label, required IconData icon, required Color color, required String keyPrefix, required int from, required int to, required void Function(int from, int to) onPick}) {
      // La etiqueta y las ruedas, siempre a la vista: se mueven y ya.
      return Container(
        padding: context.pad(8, 12, 8, 12),
        decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: MoodySurface.shadow(context)),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: context.px(13), color: color),
                SizedBox(width: context.px(4)),
                Text(
                  label,
                  style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(11.5)),
                ),
              ],
            ),
            SizedBox(height: context.px(8)),
            () {
              Widget wheels(String which, int minute, ValueChanged<int> onMove) => TimeWheels(keyPrefix: '$keyPrefix-$which', minute: minute, compact: TimeFormat.use24Hours, onChanged: onMove);
              final first = wheels('from', from, (minute) {
                final (a, b) = _ordered(minute, to, movedFrom: true);
                onPick(a, b);
              });
              final second = wheels('to', to, (minute) {
                final (a, b) = _ordered(from, minute, movedFrom: false);
                onPick(a, b);
              });
              final and = Padding(
                padding: context.pad(6, 2, 6, 2),
                child: Text('y', style: AppText.body.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(12))),
              );
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: TimeFormat.use24Hours ? Row(mainAxisSize: MainAxisSize.min, children: [first, and, second]) : Column(mainAxisSize: MainAxisSize.min, children: [first, and, second]),
              );
            }(),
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
          color: const Color(0xFF7A55E8),
          keyPrefix: 'sleep-bed',
          from: sleep.bedtimeEarliest,
          to: sleep.bedtimeLatest,
          onPick: (from, to) => onChanged(_with(bedFrom: from, bedTo: to)),
        ),
        SizedBox(height: context.px(8)),
        range(
          label: 'Me levanto entre',
          icon: Icons.wb_sunny_rounded,
          color: AppColors.amber,
          keyPrefix: 'sleep-wake',
          from: sleep.wakeEarliest,
          to: sleep.wakeLatest,
          onPick: (from, to) => onChanged(_with(wakeFrom: from, wakeTo: to)),
        ),
        SizedBox(height: context.px(10)),
        // Una sola línea: cuánto duerme, o por qué no puede ser.
        AnimatedContainer(
          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
          padding: context.pad(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: valid ? MoodySurface.card(context) : Color.alphaBlend(AppColors.red.withValues(alpha: .12), MoodySurface.card(context)),
            borderRadius: BorderRadius.circular(context.px(13)),
            boxShadow: MoodySurface.shadow(context),
          ),
          child: Text(
            !valid
                ? 'Revisa tus horas: deben quedar entre 3 y 14 horas de sueño.'
                : sleep.minHours == sleep.maxHours
                ? 'Duermes unas ${h(hours)} h.'
                : 'Duermes entre ${h(sleep.minHours)} y ${h(sleep.maxHours)} h.',
            key: const ValueKey('sleep-hours'),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: valid ? moody.textPrimary : AppColors.red, fontWeight: FontWeight.w800, fontSize: context.px(11)),
          ),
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
                    // Opaca: sobre el azul se sigue leyendo.
                    color: selected.contains(period) ? Color.alphaBlend(AppColors.leaf.withValues(alpha: 0.16), MoodySurface.card(context)) : MoodySurface.card(context),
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
