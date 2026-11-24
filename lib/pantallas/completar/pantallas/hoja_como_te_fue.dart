// Qué hace: 6 · Completar (AG6, AG6b, MK2): la hoja con caritas, cuánto tardó y a
//   qué hora, y el gasto de energía.
// Usado por: comun/navegacion/flujos.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/planificar/pantallas/conversacion.dart
// Depende de: algoritmo/curva_de_energia.dart,
//   comun/componentes/boton_con_relieve.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/emoji.dart,
//   comun/componentes/ruedas_de_hora.dart, comun/diseno/escala.dart,
//   comun/diseno/movimiento.dart, comun/diseno/tema.dart, modelos/actividad.dart,
//   servicios/vibracion.dart
import '../../../comun/componentes/boton_con_relieve.dart';
import '../../../comun/componentes/emoji.dart';
import '../../../comun/componentes/cambio_rodante.dart' show boldSpan;
import '../../../comun/componentes/ruedas_de_hora.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../algoritmo/curva_de_energia.dart';
import '../../../modelos/actividad.dart';
import '../../../comun/diseno/movimiento.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';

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
                  child: MoodyEmoji(widget.icon, color: color, size: widget.size),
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
  const _CompletionDialog({required this.task, this.now, this.askHour = true});

  /// Preguntar la hora si no tenía.
  final bool askHour;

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

  bool get _untimed => widget.askHour && (widget.task.scheduledStart == null || widget.task.allDay);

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
    final hoursWheel = MoodyWheel(
      key: const ValueKey('actual-duration'),
      label: 'Horas',
      fontSize: 13,
      items: ['No sé', for (var h = 0; h <= 12; h++) '$h'],
      controller: _hoursWheel,
      onChanged: (i) => setState(() => _hours = i == 0 ? null : i - 1),
    );
    final minutesWheel = MoodyWheel(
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
            Text.rich(
              boldSpan(task.isEvent ? 'Asististe a **${task.title}**' : '¡Bien hecho! **${task.title}** está lista', const TextStyle(), color: moody.textPrimary),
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
                        MoodyWheel(
                          key: const ValueKey('done-hour'),
                          items: [for (var h = 0; h < 24; h++) '$h'],
                          controller: _doneHourWheel,
                          onChanged: (i) => setState(() => _doneHour = i),
                        ),
                        MoodyWheel(
                          key: const ValueKey('done-minute'),
                          items: [for (final m in kMinuteSteps) m.toString().padLeft(2, '0')],
                          controller: _doneMinuteWheel,
                          onChanged: (i) => setState(() => _doneMinuteIndex = i),
                        ),
                      ],
                    ),
                  ),
                  if (!task.isEvent) Expanded(child: _WheelGroup(title: '¿Cuánto tardaste?', wheels: [hoursWheel, minutesWheel])),
                ],
              )
            else if (!task.isEvent)
              _WheelGroup(title: '¿Cuánto tardaste, aprox.?', wheels: [hoursWheel, minutesWheel]),
            // Un evento ya dice cuánto dura.
            if (!task.isEvent) Padding(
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
                  child: () {
                    final colors = reliefPlain(context);
                    return ReliefButton(
                      key: const ValueKey('feeling-cancel'),
                      onPressed: () => Navigator.pop(context, const FeelingResult.cancel()),
                      face: colors.face,
                      lip: colors.lip,
                      border: colors.border,
                      padding: context.pad(6, 8, 6, 8),
                      child: Text(task.isEvent ? 'Cancelar' : 'No he terminado', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.pill.copyWith(color: colors.ink, fontSize: context.px(11))),
                    );
                  }(),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: () {
                    // Asistir es azul; completar, verde.
                    final colors = task.isEvent ? reliefOf(context, reliefBlue) : reliefGreen(context);
                    return ReliefButton(
                      key: const ValueKey('feeling-done'),
                      onPressed: face == null ? null : _finish,
                      face: colors.face,
                      lip: colors.lip,
                      border: colors.border,
                      padding: context.pad(6, 8, 6, 8),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: task.isEvent ? 'Asistí' : 'Terminada'),
                            if (face != null) TextSpan(text: ' · ⚡ −${spend.round()} %', style: const TextStyle(fontWeight: FontWeight.w800)),
                          ],
                        ),
                        key: const ValueKey('feeling-spend'),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: AppText.pill.copyWith(fontSize: context.px(11.5), fontWeight: FontWeight.w800, color: face == null ? moody.textMuted : colors.ink),
                      ),
                    );
                  }(),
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
  const _WheelGroup({required this.title, required this.wheels});

  final String title;
  final List<MoodyWheel> wheels;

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
                  wheel,
                ],
              ),
            ),
        ],
      ),
    ],
  );
}

/// La hoja de completar, que sube desde abajo: caritas, tiempo real y el
/// gasto de energía.
Future<FeelingResult?> showFeelingDialog(BuildContext context, Task task, {DateTime? now, bool askHour = true}) => showModalBottomSheet<FeelingResult>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  // Tocar fuera cancela: la actividad vuelve a estar pendiente.
  useSafeArea: true,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
  builder: (_) => _CompletionDialog(task: task, now: now, askHour: askHour),
);
