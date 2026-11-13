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
import 'moody_leaf.dart';
import 'sheets.dart';

/// Lo que respondió al completar.
class FeelingResult {
  const FeelingResult(this.feedback, {this.actualMinutes, this.actualSatisfaction}) : cancelled = false;

  /// «No he terminado»: vuelve a quedar pendiente.
  const FeelingResult.cancel()
      : feedback = TaskEnergyFeedback.normal,
        actualMinutes = null,
        actualSatisfaction = null,
        cancelled = true;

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
  ('feeling-good', TaskEnergyFeedback.good, 5, Icons.sentiment_very_satisfied_rounded, AppColors.leafDeep, 'Superfeliz'),
  ('feeling-same', TaskEnergyFeedback.normal, 3, Icons.sentiment_satisfied_rounded, AppColors.electricBlue, 'Normal'),
  ('feeling-tired', TaskEnergyFeedback.tired, 1, Icons.sentiment_dissatisfied_rounded, AppColors.flame, 'Aburrida'),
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
  const _CompletionDialog({required this.task});

  final Task task;

  @override
  State<_CompletionDialog> createState() => _CompletionDialogState();
}

class _CompletionDialogState extends State<_CompletionDialog> {
  CompletionFace? _face;
  int _minutesIndex = 0;

  int? get _minutes => kActualMinutes[_minutesIndex];

  void _finish() {
    final face = _face;
    if (face == null) return;
    Navigator.pop(context, FeelingResult(face.$2, actualMinutes: _minutes, actualSatisfaction: face.$3));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = widget.task;
    final face = _face;
    final spend = face == null ? null : EnergyCurve.spend(task, face.$2, actualMinutes: _minutes);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: MoodyLeaf(size: 52, mood: LeafMood.good)),
          const SizedBox(height: 6),
          Text(
            task.isEvent ? 'Asististe a «${task.title}»' : '¡Bien hecho! «${task.title}» está lista',
            key: const ValueKey('feeling-message'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(color: AppColors.leafDeep, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '¿Cómo te fue?',
            textAlign: TextAlign.center,
            style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 19),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (i, option) in kCompletionFaces.indexed)
                Expanded(
                  child: FloatingFace(
                    key: ValueKey(option.$1),
                    icon: option.$4,
                    color: option.$5,
                    label: option.$6,
                    phase: i / 3,
                    selected: face?.$1 == option.$1,
                    onTap: () {
                      Haptics.selection();
                      setState(() => _face = option);
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            task.isEvent ? '¿Cuánto duró?' : '¿Cuánto te tomó?',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800),
          ),
          SizedBox(
            height: 110,
            child: CupertinoPicker(
              key: const ValueKey('actual-duration'),
              itemExtent: 32,
              scrollController: FixedExtentScrollController(initialItem: _minutesIndex),
              selectionOverlay: CupertinoPickerDefaultSelectionOverlay(background: AppColors.cyan.withValues(alpha: 0.12)),
              onSelectedItemChanged: (index) {
                Haptics.selection();
                setState(() => _minutesIndex = index);
              },
              children: [
                for (final minutes in kActualMinutes)
                  Center(
                    child: Text(
                      actualMinutesLabel(minutes),
                      style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 17),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            _minutes == null ? 'Si no lo sabes, no se registra.' : 'Queda como tiempo real.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Flexible(
                child: TextButton(
                  key: const ValueKey('feeling-cancel'),
                  onPressed: () => Navigator.pop(context, const FeelingResult.cancel()),
                  child: Text(task.isEvent ? 'No asistí' : 'No he terminado', maxLines: 2, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: 8),
              const Spacer(),
              FilledButton(
                key: const ValueKey('feeling-done'),
                onPressed: face == null ? null : _finish,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Terminada'),
                    if (spend != null)
                      Text(
                        '⚡ Gasto ${EnergyCurve.spendWord(spend)}',
                        key: const ValueKey('feeling-spend'),
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// La ventana de completar: caritas, tiempo real y el gasto en palabras.
Future<FeelingResult?> showFeelingDialog(BuildContext context, Task task) => showMoodyDialog<FeelingResult>(
  context,
  maxWidth: 420,
  barrierDismissible: false,
  builder: (_) => _CompletionDialog(task: task),
);
