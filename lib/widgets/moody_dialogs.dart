// Qué hace: Diálogos breves: qué pasó con una atrasada, bajar el ritmo cerca de
//   dormir, la escala de color de la energía y el panel de energía (curva del día,
//   modo Focus, cuánto baja por hora, lo gastado hoy y descansos).
// Usado por: screens/flows.dart, screens/tutorial_screen.dart,
//   widgets/energy_ring.dart
// Depende de: algorithm/algorithm_topics.dart, algorithm/energy_curve.dart,
//   models/category.dart, models/task.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/moody_badge.dart, widgets/moody_leaf.dart,
//   widgets/sheets.dart, paquete provider
// Notas: Solo preguntan o informan; flows.dart aplica el resultado.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/algorithm_topics.dart';
import '../algorithm/energy_curve.dart';
import '../models/category.dart';
import '../models/task.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_leaf.dart';
import 'moody_badge.dart';
import 'sheets.dart';

/// Marco común: esfera, mensaje breve y contenido.
class _OrbDialog extends StatelessWidget {
  const _OrbDialog({required this.message, required this.children, this.subtitle});

  final String message;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: MoodyLeaf(size: 64)),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 18),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: moody.textSecondary),
            ),
          ],
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({super.key, required this.icon, required this.color, required this.label, required this.onTap});

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: AppText.body.copyWith(color: context.moody.textPrimary))),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "¿Llegaste a realizarla?". Si ya se había reagendado, lo recuerda sin culpar.
Future<OverdueAnswer?> showOverdueDialog(BuildContext context, Task task) =>
    showMoodyDialog<OverdueAnswer>(
      context,
      maxWidth: 420,
      builder: (dialogContext) => _OrbDialog(
        message: '¿Llegaste a realizarla?',
        subtitle: task.reagendaCount > 0
            ? 'Ya la habías movido antes. Decide lo que hoy te sirva.'
            : task.title,
        children: [
          _ChoiceButton(
            key: const ValueKey('overdue-done'),
            icon: Icons.check_circle_rounded,
            color: AppColors.leafDeep,
            label: 'Sí, la hice, pero olvidé marcarla',
            onTap: () => Navigator.pop(dialogContext, OverdueAnswer.done),
          ),
          _ChoiceButton(
            key: const ValueKey('overdue-not-done'),
            icon: Icons.event_repeat_rounded,
            color: AppColors.electricBlue,
            label: 'No la hice, quiero reagendarla',
            onTap: () => Navigator.pop(dialogContext, OverdueAnswer.notDone),
          ),
          _ChoiceButton(
            key: const ValueKey('overdue-cancel'),
            icon: Icons.cancel_rounded,
            color: AppColors.moodNeutral,
            label: 'Ya no necesito hacerla, quiero cancelarla',
            onTap: () => Navigator.pop(dialogContext, OverdueAnswer.cancelled),
          ),
          const Center(child: MoodyBadge(topic: AlgorithmTopic.overdue)),
        ],
      ),
    );

/// Qué hacer si queda poca energía cerca de dormir y aún hay pendientes.
enum SlowDownChoice { rest, reorganize }

Future<SlowDownChoice?> showSlowDownDialog(BuildContext context, Task next, {required double energy}) =>
    showMoodyDialog<SlowDownChoice>(
      context,
      maxWidth: 420,
      builder: (dialogContext) => _OrbDialog(
        message: 'Te queda poca energía. ¿Movemos algo para mañana y descansas?',
        subtitle: 'Tu energía es ${EnergyCurve.levelWord(energy)} (${energy.round()} %) y aún tienes «${next.title}».',
        children: [
          _ChoiceButton(
            key: const ValueKey('slow-rest'),
            icon: Icons.self_improvement_rounded,
            color: AppColors.leafDeep,
            label: 'Tomar un descanso',
            onTap: () => Navigator.pop(dialogContext, SlowDownChoice.rest),
          ),
          _ChoiceButton(
            key: const ValueKey('slow-reorganize'),
            icon: Icons.event_repeat_rounded,
            color: AppColors.electricBlue,
            label: 'Mover «${next.title}»',
            onTap: () => Navigator.pop(dialogContext, SlowDownChoice.reorganize),
          ),
          TextButton(
            key: const ValueKey('slow-continue'),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Sigo como voy'),
          ),
        ],
      ),
    );

class RestChoice {
  const RestChoice(this.kind, this.minutes);

  final RestKind kind;
  final int minutes;
}

/// Café anaranjado de la escala de energía (hacia el 35 %).
const kEnergyBrown = Color(0xFFC9752E);

/// Color de un nivel de energía, en escala continua y sin alarmas: azul
/// (100 %) → verde (65 %) → café anaranjado (35 %) → rojo solo cerca del 15 %.
Color energyColor(double? energy) {
  if (energy == null) return AppColors.moodNeutral;
  const stops = [
    (100.0, AppColors.electricBlue),
    (65.0, AppColors.leaf),
    (35.0, kEnergyBrown),
    (15.0, AppColors.red),
  ];
  if (energy >= stops.first.$1) return stops.first.$2;
  for (var i = 0; i < stops.length - 1; i++) {
    final (high, highColor) = stops[i];
    final (low, lowColor) = stops[i + 1];
    if (energy >= low) return Color.lerp(lowColor, highColor, (energy - low) / (high - low))!;
  }
  return stops.last.$2;
}

/// «6,6»: los decimales con coma.
String _rate(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

/// La curva del día: de despertar a dormir, con las franjas Focus sombreadas
/// y un punto en la hora actual.
class EnergyDayCurve extends StatelessWidget {
  const EnergyDayCurve({super.key, required this.curve, required this.now, required this.start, required this.current});

  final EnergyCurve curve;
  final DateTime now;
  final double start;
  final double? current;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final (wake, bed) = curve.awakeRange;
    String hour(int minute) => '${(minute ~/ 60) % 24}:${(minute % 60).toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 74,
          child: CustomPaint(
            key: const ValueKey('energy-curve'),
            painter: _CurvePainter(
              curve: curve,
              day: DateTime(now.year, now.month, now.day),
              nowMinute: now.hour * 60 + now.minute,
              start: start,
              current: current,
              grid: moody.surfaceSunken,
              focusColor: AppColors.cyan.withValues(alpha: 0.12),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Text(hour(wake), style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 10.5)),
            const Spacer(),
            Text(hour(bed), style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 10.5)),
          ],
        ),
      ],
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter({
    required this.curve,
    required this.day,
    required this.nowMinute,
    required this.start,
    required this.current,
    required this.grid,
    required this.focusColor,
  });

  final EnergyCurve curve;
  final DateTime day;
  final int nowMinute;
  final double start;
  final double? current;
  final Color grid;
  final Color focusColor;

  @override
  void paint(Canvas canvas, Size size) {
    final (wake, bed) = curve.awakeRange;
    final span = (bed - wake).clamp(1, 24 * 60);
    double x(int minute) => (minute - wake) / span * size.width;
    double y(double energy) => size.height - energy / 100 * size.height;

    // Franjas Focus.
    for (final period in curve.profile.productivePeriods) {
      final from = (period.startHour * 60).clamp(wake, bed);
      final to = (period.endHour * 60).clamp(wake, bed);
      if (to > from) canvas.drawRect(Rect.fromLTRB(x(from), 0, x(to), size.height), Paint()..color = focusColor);
    }
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = grid
        ..strokeWidth = 1,
    );

    // La curva sin gastos, coloreada por tramos con la escala de energía.
    const step = 15;
    Offset? previous;
    var previousEnergy = start;
    for (var minute = wake; minute <= bed; minute += step) {
      // El último punto un minuto antes de dormir (si es medianoche, no salta al día siguiente).
      final energy = curve.at(day.add(Duration(minutes: minute.clamp(wake, bed - 1))), start: start);
      final point = Offset(x(minute), y(energy));
      if (previous != null) {
        canvas.drawLine(
          previous,
          point,
          Paint()
            ..color = energyColor((energy + previousEnergy) / 2)
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      }
      previous = point;
      previousEnergy = energy;
    }

    final value = current;
    if (value != null && nowMinute >= wake && nowMinute <= bed) {
      final point = Offset(x(nowMinute), y(value));
      final color = energyColor(value);
      canvas.drawCircle(point, 9, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(point, 5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.current != current || old.nowMinute != nowMinute || old.start != start;
}

/// Panel de energía (informativo), bajo el encabezado del Home: la curva del
/// día, cuánto baja por hora (normal y en Focus), lo gastado hoy y las reglas.
/// La energía no se pregunta; solo se pueden registrar descansos.
class _EnergyPanel extends StatefulWidget {
  const _EnergyPanel();

  @override
  State<_EnergyPanel> createState() => _EnergyPanelState();
}

class _EnergyPanelState extends State<_EnergyPanel> {
  RestKind? _kind;
  bool _resting = false;
  bool _info = false;

  static const _labels = {
    RestKind.nap: 'Siesta',
    RestKind.pause: 'Pausa',
  };

  static const _minutes = {
    RestKind.sleep: [30, 60],
    RestKind.nap: [15, 20, 30, 45, 60],
    RestKind.pause: [10, 15, 20, 30],
  };

  String _duration(int minutes) => minutes >= 60
      ? '${minutes ~/ 60} h${minutes % 60 == 0 ? '' : ' ${minutes % 60} min'}'
      : '$minutes min';

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final controller = context.watch<AppController>();
    final now = controller.now;
    final energy = controller.displayedEnergy;
    final curve = controller.energyCurve;
    final start = controller.morningEnergy;
    final focus = curve.inFocus(now);
    final normalRate = curve.ratePerHour(start: start);
    final focusRate = curve.focusRatePerHour(start: start);
    final spent = controller.spentToday;
    final done = controller.spentTodayTasks.length;
    final rest = ((controller.todayLog?.restMinutes ?? 0) / 30 * EnergyCurve.restPer30).clamp(0, EnergyCurve.restMaxPerDay);
    final color = energyColor(energy);
    final kind = _kind;
    final caption = AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5);
    return Material(
      key: const ValueKey('energy-panel'),
      color: moody.surface,
      elevation: 10,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: color),
                const SizedBox(width: 4),
                Text(
                  energy == null ? 'Sin datos' : '${energy.round()} %',
                  key: const ValueKey('energy-panel-value'),
                  style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: 24),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    energy == null ? 'de energía' : 'energía ${EnergyCurve.levelWord(energy)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w700),
                  ),
                ),
                const MoodyBadge(topic: AlgorithmTopic.energy, compact: true),
                IconButton(
                  key: const ValueKey('energy-info'),
                  tooltip: 'Las reglas',
                  onPressed: () => setState(() => _info = !_info),
                  icon: Icon(Icons.info_outline_rounded, color: moody.textMuted, size: 20),
                ),
              ],
            ),
            if (focus)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, right: 8),
                child: Container(
                  key: const ValueKey('energy-focus'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.cyan.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.center_focus_strong_rounded, size: 16, color: AppColors.cyan),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Modo Focus: es una de tus franjas productivas y la energía baja a la mitad.',
                          style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: EnergyDayCurve(curve: curve, now: now, start: start, current: energy),
            ),
            const SizedBox(height: 8),
            Text(
              focus
                  ? 'Ahora baja ${_rate(focusRate)} % por hora (Focus). Fuera de Focus, ${_rate(normalRate)} %.'
                  : 'Ahora baja ${_rate(normalRate)} % por hora. En Focus, ${_rate(focusRate)} %.',
              key: const ValueKey('energy-rate'),
              style: caption,
            ),
            const SizedBox(height: 2),
            Text(
              done == 0
                  ? 'Hoy aún no has gastado energía en actividades.'
                  : 'Hoy gastaste ${spent.round()} % en $done ${done == 1 ? 'actividad' : 'actividades'}'
                      '${rest > 0 ? ' y recuperaste ${rest.round()} % descansando' : ''}.',
              key: const ValueKey('energy-spent'),
              style: caption,
            ),
            if (_info)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 8, 0),
                child: Text(
                  'Empiezas el día con ${EnergyCurve.morningGreat.round()} % (o lo que digas en «¿Cómo amaneciste?») y llegas a '
                  '${EnergyCurve.endOfDay.round()} % a la hora de dormir. En tus franjas productivas baja a la mitad. '
                  'Completar una tarea gasta ${EnergyCurve.taskCost.round()} %; un evento ${EnergyCurve.eventBase.round()} % '
                  'más ${EnergyCurve.eventPerHour.round()} % por hora (hasta ${EnergyCurve.eventMax.round()} %). '
                  'Si terminas «normal» el gasto sube un 25 % y si terminas aburrido, un 50 %. '
                  'Descansar suma ${EnergyCurve.restPer30.round()} % cada 30 minutos, hasta ${EnergyCurve.restMaxPerDay.round()} % al día.',
                  key: const ValueKey('energy-explanation'),
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
                ),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('energy-rest'),
                onPressed: () => setState(() => _resting = !_resting),
                icon: const Icon(Icons.self_improvement_rounded, size: 18),
                label: const Text('Registrar un descanso'),
              ),
            ),
            if (_resting) ...[
              Wrap(
                spacing: 6,
                children: [
                  for (final entry in _labels.entries)
                    ChoiceChip(
                      key: ValueKey('rest-${entry.key.name}'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      label: Text(entry.value),
                      selected: kind == entry.key,
                      onSelected: (_) => setState(() => _kind = entry.key),
                    ),
                ],
              ),
              if (kind != null) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final minutes in _minutes[kind]!)
                      ActionChip(
                        key: ValueKey('rest-minutes-$minutes'),
                        visualDensity: VisualDensity.compact,
                        label: Text('${_duration(minutes)} · +${(minutes / 30 * EnergyCurve.restPer30).round()} %'),
                        onPressed: () => Navigator.pop(context, RestChoice(kind, minutes)),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Abre el panel de energía bajo el encabezado, sin oscurecer la pantalla.
/// Devuelve un [RestChoice] o `null`.
Future<RestChoice?> showEnergyPanel(BuildContext context) => showGeneralDialog<RestChoice>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Cerrar',
  barrierColor: Colors.black.withValues(alpha: 0.08),
  transitionDuration: AppMotion.duration(context, const Duration(milliseconds: 220)),
  pageBuilder: (dialogContext, _, _) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 64, 16, 0),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 380), child: const _EnergyPanel()),
      ),
    ),
  ),
  transitionBuilder: (context, animation, _, child) => FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween(begin: const Offset(0, -0.04), end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  ),
);
