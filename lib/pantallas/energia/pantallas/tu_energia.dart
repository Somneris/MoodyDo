// Qué hace: 6 · «Tu energía»: cuánta queda, la curva del día, en qué se fue, los
//   descansos y cómo se calcula.
// Usado por: comun/navegacion/flujos.dart
// Depende de: algoritmo/curva_de_energia.dart,
//   comun/componentes/anillo_de_energia.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart,
//   modelos/categoria.dart, pantallas/energia/componentes/grafica_de_energia.dart,
//   servicios/formato_de_hora.dart, servicios/sonidos.dart,
//   servicios/vibracion.dart, paquete provider
import '../../../comun/componentes/anillo_de_energia.dart' show FocusBolt;
import 'dart:async';

import '../../../servicios/sonidos.dart';
import '../componentes/grafica_de_energia.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../algoritmo/curva_de_energia.dart';
import '../../../modelos/categoria.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/pagina_de_lista.dart';

/// «Tu energía»: cuánta queda, la curva del día con tus franjas productivas, en
/// qué se fue y qué tanto baja ahora. Desde aquí se registra un descanso.
class EnergyPage extends StatelessWidget {
  const EnergyPage({super.key});

  static String _rate(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final now = controller.now;
    final energy = controller.displayedEnergy;
    final curve = controller.energyCurve;
    final start = controller.morningEnergy;
    final focus = curve.inFocus(now);
    final rate = focus ? curve.focusRatePerHour(start: start) : curve.ratePerHour(start: start);
    final (wake, bed) = curve.awakeRange;
    final minute = now.hour * 60 + now.minute;
    final awake = minute >= wake && minute < bed;
    final rest = ((controller.todayLog?.restMinutes ?? 0) / 30 * EnergyCurve.restPer30).clamp(0, EnergyCurve.restMaxPerDay).toDouble();
    final spends = [...controller.spentTodayTasks]..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
    final tone = energy == null || energy >= 70
        ? StageTone.blue
        : energy >= 35
        ? StageTone.green
        : energy >= 15
        ? StageTone.orange
        : StageTone.red;
    Widget card(List<Widget> children, {Key? key}) => Container(
      key: key,
      margin: EdgeInsets.only(bottom: context.px(9)),
      padding: context.pad(13, 12, 13, 12),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: MoodySurface.shadow(context)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
    Text title(String text) => Text(text, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(13)));
    Text small(String text, {Key? key}) => Text(text, key: key, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10), height: 1.35));
    return ListPage(
      key: const ValueKey('energy-panel'),
      title: 'Tu energía',
      tone: tone,
      hero: awake && focus ? 190 : 168,
      children: [
        SizedBox(height: context.px(4)),
        Center(child: _EnergyDial(energy: energy)),
        SizedBox(height: context.px(8)),
        Text(
          energy == null ? 'Aún no tengo datos de hoy' : 'Energía ${EnergyCurve.levelWord(energy)}',
          textAlign: TextAlign.center,
          style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(17), fontWeight: FontWeight.w800),
        ),
        // El mismo rayo del encabezado: estás en tu franja productiva.
        if (awake && focus)
          Center(
            child: Container(
              key: const ValueKey('energy-focus-chip'),
              margin: EdgeInsets.only(top: context.px(5)),
              padding: context.pad(6, 3, 10, 3),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const FocusBolt(size: 15),
                  SizedBox(width: context.px(5)),
                  Text('Estás en tu franja productiva', style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(10))),
                ],
              ),
            ),
          ),
        SizedBox(height: context.px(3)),
        Text(
          !awake
              ? 'Estás en tu horario de sueño.'
              : focus
              ? 'Tu energía baja a la mitad: ${_rate(rate)} % por hora.'
              : 'Ahora baja ${_rate(rate)} % por hora.',
          key: const ValueKey('energy-rate'),
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: context.px(10.5)),
        ),
        SizedBox(height: context.px(16)),
        card([
          title('Cómo va tu día'),
          SizedBox(height: context.px(9)),
          EnergyDayCurve(curve: curve, now: now, start: start, current: energy),
          SizedBox(height: context.px(7)),
          Wrap(
            spacing: context.px(12),
            runSpacing: context.px(4),
            children: [
              _Legend(color: energyColor(energy), label: 'Ahora', round: true),
              if (controller.profile.productivePeriods.isNotEmpty) _Legend(color: AppColors.cyan.withValues(alpha: .45), label: 'Tus franjas productivas'),
            ],
          ),
        ]),
        card([
          Row(
            children: [
              Expanded(child: title('En qué se fue hoy')),
              Text(
                spends.isEmpty ? '' : '−${controller.spentToday.round()} %',
                key: const ValueKey('energy-spent'),
                style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(12)),
              ),
            ],
          ),
          SizedBox(height: context.px(5)),
          if (spends.isEmpty) small('Todavía nada. Al completar algo verás aquí cuánto gastó.'),
          for (final task in spends) _SpendRow(task: task),
          if (rest > 0) _EnergyRow(icon: Icons.self_improvement_rounded, color: AppColors.leaf, label: 'Descansos', value: '+${rest.round()} %'),
        ]),
        RestCard(recovered: rest),
        card(key: const ValueKey('energy-explanation'), [
          title('Cómo la calculo'),
          SizedBox(height: context.px(5)),
          _EnergyRow(icon: Icons.wb_sunny_rounded, color: AppColors.amber, label: 'Empezaste el día con', value: '${start.round()} %'),
          _EnergyRow(icon: Icons.bedtime_rounded, color: const Color(0xFF7A55E8), label: 'Al acostarte (${TimeFormat.clockMinutes(bed % (24 * 60))})', value: '${EnergyCurve.endOfDay.round()} %'),
          _EnergyRow(icon: Icons.check_rounded, color: AppColors.leafDeep, label: 'Cada tarea', value: '−${EnergyCurve.taskCost.round()} %'),
          _EnergyRow(icon: Icons.calendar_today_rounded, color: AppColors.electricBlue, label: 'Cada evento', value: '−${EnergyCurve.eventBase.round()} % y ${EnergyCurve.eventPerHour.round()} % por hora'),
          SizedBox(height: context.px(3)),
          small('Si al terminar dices que fue normal, gasta un 25 % más; si fue más o menos, un 50 % más.'),
        ]),
      ],
    );
  }
}

/// El anillo grande con el porcentaje: el color dice cuánta queda.
class _EnergyDial extends StatelessWidget {
  const _EnergyDial({required this.energy});

  final double? energy;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: (energy ?? 0) / 100),
    duration: AppMotion.duration(context, const Duration(milliseconds: 900)),
    curve: Curves.easeInOutCubic,
    builder: (context, value, _) {
      final dark = context.moody.isDark;
      final base = energyColor(energy == null ? null : value * 100);
      final color = dark ? Color.lerp(base, Colors.white, .12)! : base;
      return Container(
        width: context.px(112),
        height: context.px(112),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: dark ? const Color(0xFF0B111B) : Colors.white,
          boxShadow: [BoxShadow(color: color.withValues(alpha: dark ? .55 : .4), blurRadius: context.px(26), spreadRadius: -context.px(2))],
        ),
        padding: EdgeInsets.all(context.px(9)),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(value: value, strokeWidth: context.px(8), strokeCap: StrokeCap.round, color: color, backgroundColor: color.withValues(alpha: .16)),
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: energy == null ? '–' : '${(value * 100).round()}'),
                  if (energy != null) TextSpan(text: ' %', style: TextStyle(fontSize: context.px(14))),
                ],
              ),
              key: const ValueKey('energy-panel-value'),
              style: AppText.metric.copyWith(color: color, fontSize: context.px(32), fontWeight: FontWeight.w900, height: 1),
            ),
          ],
        ),
      );
    },
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.round = false});

  final Color color;
  final String label;
  final bool round;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: context.px(round ? 8 : 12),
        height: context.px(8),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(round ? 99 : context.px(2))),
      ),
      SizedBox(width: context.px(4)),
      Text(label, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: context.px(9.5))),
    ],
  );
}

/// Un renglón: icono, qué es y cuánto.
class _EnergyRow extends StatelessWidget {
  const _EnergyRow({required this.icon, required this.color, required this.label, required this.value});

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: context.px(4)),
    child: Row(
      children: [
        Container(
          width: context.px(22),
          height: context.px(22),
          decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(context.px(7))),
          child: Icon(icon, size: context.px(12), color: color),
        ),
        SizedBox(width: context.px(8)),
        Expanded(
          child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(color: context.moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11))),
        ),
        SizedBox(width: context.px(6)),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: context.px(96)),
          child: Text(value, textAlign: TextAlign.right, style: AppText.pill.copyWith(color: context.moody.textSecondary, fontSize: context.px(10.5))),
        ),
      ],
    ),
  );
}

class _SpendRow extends StatelessWidget {
  const _SpendRow({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final amount = (task.energyBeforeTask ?? 0) - (task.energyAfterTask ?? 0);
    return InkWell(
      onTap: () => AppFlows.openTask(context, task),
      child: _EnergyRow(
        icon: TaskLabels.categoryIcon(task.category),
        color: TaskLabels.categoryColor(task.category),
        label: task.title,
        value: '−${amount.round()} %',
      ),
    );
  }
}

/// Registrar un descanso con un toque: cuánto duró y cuánto recupera.
class RestCard extends StatelessWidget {
  const RestCard({super.key, required this.recovered, this.onRested});

  /// Después de registrar uno.
  final VoidCallback? onRested;

  final double recovered;

  static const options = [
    (RestKind.pause, 15, 'Pausa corta'),
    (RestKind.pause, 30, 'Pausa larga'),
    (RestKind.nap, 30, 'Siesta'),
    (RestKind.nap, 60, 'Siesta larga'),
  ];

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final left = EnergyCurve.restMaxPerDay - recovered;
    return Container(
      key: const ValueKey('energy-rest'),
      margin: EdgeInsets.only(bottom: context.px(9)),
      padding: context.pad(13, 12, 13, 12),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('¿Descansaste?', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(13))),
          SizedBox(height: context.px(2)),
          Text(
            left < 1
                ? 'Ya recuperaste lo máximo de hoy (${EnergyCurve.restMaxPerDay.round()} %).'
                : 'Dímelo y te devuelvo energía: hoy puedes recuperar hasta ${left.round()} % más.',
            style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10), height: 1.35),
          ),
          if (left >= 1) ...[
            SizedBox(height: context.px(9)),
            for (var i = 0; i < options.length; i += 2)
              Padding(
                padding: EdgeInsets.only(bottom: i == 0 ? context.px(6) : 0),
                child: Row(
                  children: [
                    for (final (j, (kind, minutes, label)) in options.skip(i).take(2).indexed) ...[
                      if (j > 0) SizedBox(width: context.px(6)),
                      Expanded(
                        child: Material(
                          color: moody.surfaceSunken,
                          borderRadius: BorderRadius.circular(context.px(13)),
                          child: InkWell(
                            key: ValueKey('rest-${kind.name}-$minutes'),
                            borderRadius: BorderRadius.circular(context.px(13)),
                            onTap: () async {
                              Haptics.success();
                              unawaited(Sounds.play(AppSound.energyUp));
                              final controller = context.read<AppController>();
                              await controller.registerRest(kind, minutes);
                              onRested?.call();
                              if (context.mounted) AppFlows.showResult(context, const ActionResult('Descanso registrado.'));
                            },
                            child: Padding(
                              padding: context.pad(9, 8, 9, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(label, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11))),
                                  Text(
                                    '${minutes >= 60 ? '${minutes ~/ 60} h' : '$minutes min'} · +${(minutes / 30 * EnergyCurve.restPer30).clamp(0, left).round()} %',
                                    style: AppText.caption.copyWith(color: AppColors.leafDeep, fontWeight: FontWeight.w800, fontSize: context.px(9.5)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
