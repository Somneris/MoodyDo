// Qué hace: 6 · Completar (AG6, AG6b, MK2): la hoja con caritas, cuánto tardó y a
//   qué hora, y el gasto de energía.
// Usado por: pantallas/flujos.dart
// Depende de: algorithm/energy_curve.dart, models/task.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/movimiento.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/haptics.dart
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../algorithm/energy_curve.dart';
import '../../models/task.dart';
import '../s00_lenguaje_visual/movimiento.dart';
import '../../services/haptics.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';

/// Lo que respondió al completar.
class FeelingResult {
  const FeelingResult(this.feedback, {this.actualMinutes, this.actualSatisfaction, this.doneAt}) : cancelled = false;

  /// «No he terminado»: vuelve a quedar pendiente.
  const FeelingResult.cancel()
      : feedback = TaskEnergyFeedback.normal,
        actualMinutes = null,
        actualSatisfaction = null,
        doneAt = null,
        cancelled = true;

  /// A qué hora se hizo, más o menos (solo si no tenía hora).
  final DateTime? doneAt;

  final bool cancelled;
  final TaskEnergyFeedback feedback;

  /// La carita como satisfacción real (escala 1–5).
  final int? actualSatisfaction;

  /// Tiempo real; con «No sé» queda vacío y no se registra.
  final int? actualMinutes;
}

/// Una carita: cómo quedó al terminar, su satisfacción y su color.
typedef CompletionFace = (String key, TaskEnergyFeedback feedback, int satisfaction, IconData icon, Color color, String label);

const List<CompletionFace> kCompletionFaces = [
  ('feeling-good', TaskEnergyFeedback.good, 5, Icons.sentiment_very_satisfied_rounded, AppColors.leafDeep, 'Bien'),
  ('feeling-same', TaskEnergyFeedback.normal, 3, Icons.sentiment_satisfied_rounded, AppColors.electricBlue, 'Normal'),
  ('feeling-tired', TaskEnergyFeedback.tired, 1, Icons.sentiment_dissatisfied_rounded, AppColors.flame, 'Más o menos'),
];

/// Una carita grande que flota (sube y baja como respirando). La elegida
/// crece y brilla.
class FloatingFace extends StatefulWidget {
  const FloatingFace({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.phase = 0,
    this.size = 46,
  });

  final IconData icon;
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Desfase de la flotación (0–1), para que no suban todas a la vez.
  final double phase;
  final double size;

  @override
  State<FloatingFace> createState() => _FloatingFaceState();
}

class _FloatingFaceState extends State<FloatingFace> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_float.isAnimating) _float.repeat();
    } else {
      _float
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final selected = widget.selected;
    final color = widget.color;
    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _float,
          builder: (context, child) {
            final t = (_float.value + widget.phase) * 2 * math.pi;
            return Transform.translate(offset: Offset(0, math.sin(t) * 4), child: child);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.18 : 1,
                duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: selected ? 0.18 : 0.08),
                    border: Border.all(color: color.withValues(alpha: selected ? 0.9 : 0.25), width: selected ? 2 : 1),
                    boxShadow: [
                      if (selected) BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: 1),
                    ],
                  ),
                  child: Icon(widget.icon, color: color, size: widget.size),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: selected ? moody.textPrimary : moody.textSecondary,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletionDialog extends StatefulWidget {
  const _CompletionDialog({required this.task, this.now});

  final Task task;
  final DateTime? now;

  @override
  State<_CompletionDialog> createState() => _CompletionDialogState();
}

/// Minutos que se pueden elegir en la rueda de minutos.
const List<int> kMinuteSteps = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55];

class _CompletionDialogState extends State<_CompletionDialog> {
  CompletionFace? _face;

  /// Horas tardadas: `null` es «No sé».
  int? _hours;
  int _minuteIndex = 0;
  final _hoursWheel = FixedExtentScrollController();
  final _minutesWheel = FixedExtentScrollController();
  late final _doneHourWheel = FixedExtentScrollController(initialItem: _doneHour);
  late final _doneMinuteWheel = FixedExtentScrollController(initialItem: _doneMinuteIndex);

  @override
  void dispose() {
    _hoursWheel.dispose();
    _minutesWheel.dispose();
    if (_untimed) {
      _doneHourWheel.dispose();
      _doneMinuteWheel.dispose();
    }
    super.dispose();
  }

  /// A qué hora la hizo (solo sin hora): empieza en la hora actual.
  late final DateTime _now = widget.now ?? DateTime.now();
  late int _doneHour = _now.hour;
  late int _doneMinuteIndex = (_now.minute ~/ 5).clamp(0, 11);

  bool get _untimed => widget.task.scheduledStart == null || widget.task.allDay;

  int? get _minutes {
    final hours = _hours;
    if (hours == null) return null;
    final total = hours * 60 + kMinuteSteps[_minuteIndex];
    return total == 0 ? null : total;
  }

  void _finish() {
    final face = _face;
    if (face == null) return;
    final done = _untimed ? DateTime(_now.year, _now.month, _now.day, _doneHour, kMinuteSteps[_doneMinuteIndex]) : null;
    Navigator.pop(context, FeelingResult(face.$2, actualMinutes: _minutes, actualSatisfaction: face.$3, doneAt: done));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = widget.task;
    final face = _face;
    final spend = EnergyCurve.spend(task, face?.$2 ?? TaskEnergyFeedback.good, actualMinutes: _minutes);
    final hoursWheel = _Wheel(
      key: const ValueKey('actual-duration'),
      label: 'Horas',
      items: ['No sé', for (var h = 0; h <= 12; h++) '$h'],
      controller: _hoursWheel,
      onChanged: (i) => setState(() => _hours = i == 0 ? null : i - 1),
    );
    final minutesWheel = _Wheel(
      key: const ValueKey('actual-minutes'),
      label: 'Minutos',
      items: [for (final m in kMinuteSteps) m.toString().padLeft(2, '0')],
      controller: _minutesWheel,
      // Mover los minutos ya dice algo: «No sé» pasa a 0 horas.
      onChanged: (i) {
        final unknown = _hours == null && i > 0;
        setState(() {
          _minuteIndex = i;
          if (unknown) _hours = 0;
        });
        if (unknown) _hoursWheel.animateToItem(1, duration: AppMotion.duration(context, const Duration(milliseconds: 260)), curve: Curves.easeOutCubic);
      },
    );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: context.pad(14, 0, 14, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              task.isEvent ? 'Asististe a «${task.title}»' : '¡Bien hecho! ${task.title} está lista',
              key: const ValueKey('feeling-message'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: context.px(2)),
            Text('¿Cómo te fue?', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(16))),
            SizedBox(height: context.px(10)),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, option) in kCompletionFaces.indexed)
                  SizedBox(
                    width: context.px(64),
                    child: FloatingFace(
                      key: ValueKey(option.$1),
                      icon: option.$4,
                      color: option.$5,
                      label: option.$6,
                      phase: i / 3,
                      size: context.px(36),
                      selected: face?.$1 == option.$1,
                      onTap: () {
                        Haptics.selection();
                        setState(() => _face = option);
                      },
                    ),
                  ),
              ],
            ),
            SizedBox(height: context.px(8)),
            if (_untimed)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _WheelGroup(
                      title: '¿A qué hora?',
                      wheels: [
                        _Wheel(
                          key: const ValueKey('done-hour'),
                          items: [for (var h = 0; h < 24; h++) '$h'],
                          controller: _doneHourWheel,
                          onChanged: (i) => setState(() => _doneHour = i),
                        ),
                        _Wheel(
                          key: const ValueKey('done-minute'),
                          items: [for (final m in kMinuteSteps) m.toString().padLeft(2, '0')],
                          controller: _doneMinuteWheel,
                          onChanged: (i) => setState(() => _doneMinuteIndex = i),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: _WheelGroup(title: '¿Cuánto tardaste?', wheels: [hoursWheel, minutesWheel], labels: true)),
                ],
              )
            else
              _WheelGroup(title: '¿Cuánto tardaste, aprox.?', wheels: [hoursWheel, minutesWheel], labels: true),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Si me dices cuánto tardaste, te aconsejo mejor.',
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5)),
              ),
            ),
            SizedBox(height: context.px(10)),
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: OutlinedButton(
                    key: const ValueKey('feeling-cancel'),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: context.px(10)),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: moody.stroke),
                      backgroundColor: moody.surfaceSunken,
                    ),
                    onPressed: () => Navigator.pop(context, const FeelingResult.cancel()),
                    child: Text(task.isEvent ? 'Cancelar' : 'No he terminado', style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(11))),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: FilledButton(
                    key: const ValueKey('feeling-done'),
                    onPressed: face == null ? null : _finish,
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: context.px(10)),
                      shape: const StadiumBorder(),
                      backgroundColor: AppColors.leafDeep,
                      foregroundColor: Colors.white,
                    ),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: task.isEvent ? 'Asistí' : 'Terminada'),
                        if (face != null)
                          TextSpan(text: ' · ⚡ −${spend.round()} %', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                      key: const ValueKey('feeling-spend'),
                      style: AppText.pill.copyWith(fontSize: context.px(11), color: face == null ? null : Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Un título pequeño y una o dos ruedas pequeñas, una al lado de la otra.
class _WheelGroup extends StatelessWidget {
  const _WheelGroup({required this.title, required this.wheels, this.labels = false});

  final String title;
  final List<_Wheel> wheels;
  final bool labels;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(title, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10))),
      const SizedBox(height: 4),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final wheel in wheels)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                children: [
                  if (labels && wheel.label != null)
                    Text(wheel.label!, style: AppText.caption.copyWith(color: context.moody.textMuted, fontSize: context.px(7.5), fontWeight: FontWeight.w800)),
                  wheel,
                ],
              ),
            ),
        ],
      ),
    ],
  );
}

/// Una rueda pequeña, como la del reloj del teléfono.
class _Wheel extends StatelessWidget {
  const _Wheel({super.key, required this.items, required this.controller, required this.onChanged, this.label});

  final List<String> items;
  final FixedExtentScrollController controller;
  final ValueChanged<int> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
          width: context.px(58),
          height: context.px(62),
          decoration: BoxDecoration(color: Superficie.de(context), boxShadow: Superficie.sombra(context), borderRadius: BorderRadius.circular(context.px(12))),
          child: CupertinoPicker(
            itemExtent: context.px(19),
            scrollController: controller,
            selectionOverlay: Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(color: moody.textPrimary.withValues(alpha: .07), borderRadius: BorderRadius.circular(context.px(8))),
            ),
            onSelectedItemChanged: (index) {
              Haptics.selection();
              onChanged(index);
            },
            children: [
              for (final item in items)
                Center(child: Text(item, style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(12.5), fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily))),
            ],
          ),
    );
  }
}

/// La hoja de completar, que sube desde abajo: caritas, tiempo real y el
/// gasto de energía.
Future<FeelingResult?> showFeelingDialog(BuildContext context, Task task, {DateTime? now}) => showModalBottomSheet<FeelingResult>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  // Tocar fuera cancela: la actividad vuelve a estar pendiente.
  useSafeArea: true,
  backgroundColor: context.moody.background,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
  builder: (_) => _CompletionDialog(task: task, now: now),
);
