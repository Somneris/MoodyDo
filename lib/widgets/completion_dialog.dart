// Qué hace: Ventana de completar: tres caritas que flotan, la rueda del tiempo real
//   (empieza en «No sé») y «Terminada» con el gasto en palabras.
// Usado por: screens/flows.dart, widgets/daily_check_in.dart
// Depende de: algorithm/energy_curve.dart, models/task.dart, motion/motion.dart,
//   services/haptics.dart, theme/app_theme.dart, widgets/moody_leaf.dart,
//   widgets/sheets.dart
// Notas: La carita es la satisfacción real y multiplica el gasto; con «No sé» el
//   tiempo no se registra.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../algorithm/energy_curve.dart';
import '../models/task.dart';
import '../motion/motion.dart';
import '../services/haptics.dart';
import '../theme/app_theme.dart';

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

/// Tiempo real que se puede elegir: «No sé», de 5 en 5 hasta la hora, de 15
/// en 15 hasta las 2 h y luego por horas hasta las 15 h.
const List<int?> kActualMinutes = [
  null, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, //
  60, 75, 90, 105, 120, 150, 180, //
  240, 300, 360, 420, 480, 540, 600, 660, 720, 780, 840, 900,
];

String actualMinutesLabel(int? minutes) {
  if (minutes == null) return 'No sé';
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}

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
      items: ['No sé', for (var h = 0; h <= 12; h++) '$h h'],
      initial: 0,
      onChanged: (i) => setState(() => _hours = i == 0 ? null : i - 1),
    );
    final minutesWheel = _Wheel(
      key: const ValueKey('actual-minutes'),
      label: 'Minutos',
      items: [for (final m in kMinuteSteps) m.toString().padLeft(2, '0')],
      initial: 0,
      enabled: _hours != null,
      onChanged: (i) => setState(() => _minuteIndex = i),
    );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(width: 38, height: 4, decoration: BoxDecoration(color: moody.stroke, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 10),
            Text(
              task.isEvent ? 'Asististe a «${task.title}»' : '¡Bien hecho! ${task.title} está lista',
              key: const ValueKey('feeling-message'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text('¿Cómo te fue?', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: 21)),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, option) in kCompletionFaces.indexed)
                  SizedBox(
                    width: 96,
                    child: FloatingFace(
                      key: ValueKey(option.$1),
                      icon: option.$4,
                      color: option.$5,
                      label: option.$6,
                      phase: i / 3,
                      size: 36,
                      selected: face?.$1 == option.$1,
                      onTap: () {
                        Haptics.selection();
                        setState(() => _face = option);
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
                          initial: _doneHour,
                          onChanged: (i) => setState(() => _doneHour = i),
                        ),
                        _Wheel(
                          key: const ValueKey('done-minute'),
                          items: [for (final m in kMinuteSteps) m.toString().padLeft(2, '0')],
                          initial: _doneMinuteIndex,
                          onChanged: (i) => setState(() => _doneMinuteIndex = i),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: _WheelGroup(title: '¿Cuánto tardaste?', wheels: [hoursWheel, minutesWheel])),
                ],
              )
            else
              _WheelGroup(title: '¿Cuánto tardaste, aprox.?', wheels: [hoursWheel, minutesWheel], labels: true),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Si me dices cuánto tardaste, te aconsejo mejor.',
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: OutlinedButton(
                    key: const ValueKey('feeling-cancel'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: moody.stroke),
                      backgroundColor: moody.surfaceSunken,
                    ),
                    onPressed: () => Navigator.pop(context, const FeelingResult.cancel()),
                    child: Text(task.isEvent ? 'Cancelar' : 'No he terminado', style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 14)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: FilledButton(
                    key: const ValueKey('feeling-done'),
                    onPressed: face == null ? null : _finish,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: const StadiumBorder(),
                      backgroundColor: moody.textPrimary,
                      foregroundColor: moody.background,
                    ),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: task.isEvent ? 'Asistí' : 'Terminada'),
                        if (face != null)
                          TextSpan(text: ' · ⚡ −${spend.round()} %', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                      key: const ValueKey('feeling-spend'),
                      style: AppText.pill.copyWith(fontSize: 14, color: face == null ? null : moody.background),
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
      Text(title, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontWeight: FontWeight.w800, fontSize: 12)),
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
                    Text(wheel.label!, style: AppText.caption.copyWith(color: context.moody.textMuted, fontSize: 10, fontWeight: FontWeight.w800)),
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
  const _Wheel({super.key, required this.items, required this.initial, required this.onChanged, this.label, this.enabled = true});

  final List<String> items;
  final int initial;
  final ValueChanged<int> onChanged;
  final String? label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Opacity(
      opacity: enabled ? 1 : .4,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Container(
          width: 66,
          height: 86,
          decoration: BoxDecoration(color: moody.surfaceSunken, borderRadius: BorderRadius.circular(14)),
          child: CupertinoPicker(
            itemExtent: 26,
            scrollController: FixedExtentScrollController(initialItem: initial),
            selectionOverlay: Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(color: moody.stroke.withValues(alpha: .6), borderRadius: BorderRadius.circular(8)),
            ),
            onSelectedItemChanged: (index) {
              Haptics.selection();
              onChanged(index);
            },
            children: [
              for (final item in items)
                Center(child: Text(item, style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 15))),
            ],
          ),
        ),
      ),
    );
  }
}

/// La hoja de completar, que sube desde abajo: caritas, tiempo real y el
/// gasto de energía.
Future<FeelingResult?> showFeelingDialog(BuildContext context, Task task, {DateTime? now}) => showModalBottomSheet<FeelingResult>(
  context: context,
  isScrollControlled: true,
  isDismissible: false,
  enableDrag: false,
  useSafeArea: true,
  backgroundColor: context.moody.background,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
  builder: (_) => _CompletionDialog(task: task, now: now),
);
