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

/// Un botón pequeño bajo una rueda («Ahora», «No sé»): casi no resalta.
class _SmallChoice extends StatelessWidget {
  const _SmallChoice({super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: EdgeInsets.only(top: context.px(4)),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
          padding: context.pad(10, 4, 10, 4),
          decoration: BoxDecoration(color: on ? AppColors.electricBlue.withValues(alpha: .14) : Colors.transparent, borderRadius: BorderRadius.circular(99)),
          child: Text(label, style: AppText.caption.copyWith(color: on ? AppColors.electricBlue : moody.textMuted, fontWeight: on ? FontWeight.w800 : FontWeight.w600, fontSize: context.px(10))),
        ),
      ),
    );
  }
}

/// «¿En qué momento?»: en gris hasta que se elige; nunca después de ahora.
class MomentPicker extends StatefulWidget {
  const MomentPicker({super.key, required this.now, required this.onChanged, this.keyPrefix = 'done'});

  final DateTime now;

  /// Minutos desde medianoche.
  final ValueChanged<int> onChanged;
  final String keyPrefix;

  @override
  State<MomentPicker> createState() => _MomentPickerState();
}

class _MomentPickerState extends State<MomentPicker> {
  int _minute = 0;
  bool _chosen = false;
  bool _isNow = false;

  int get _max => widget.now.hour * 60 + widget.now.minute;

  void _set(int minute, {bool isNow = false}) {
    setState(() {
      _minute = minute.clamp(0, _max);
      _chosen = true;
      _isNow = isNow;
    });
    widget.onChanged(_minute);
  }

  @override
  Widget build(BuildContext context) => _WheelGroup(
    title: '¿En qué momento?',
    body: TimeWheels(keyPrefix: widget.keyPrefix, minute: _minute, step: 1, compact: true, dim: !_chosen, onChanged: _set),
    choice: _SmallChoice(key: ValueKey('${widget.keyPrefix}-now'), label: 'Ahora', on: _isNow, onTap: () => _set(_max, isNow: true)),
  );
}

/// «¿Cuánto tardaste?»: en gris hasta que se elige. «No sé» no registra nada.
class SpentPicker extends StatefulWidget {
  const SpentPicker({super.key, required this.onChanged, this.keyPrefix = 'actual'});

  /// El tiempo (`null` si no se sabe) y si ya se respondió.
  final void Function(int? minutes, bool answered) onChanged;
  final String keyPrefix;

  @override
  State<SpentPicker> createState() => _SpentPickerState();
}

class _SpentPickerState extends State<SpentPicker> {
  final _hoursWheel = FixedExtentScrollController();
  final _minutesWheel = FixedExtentScrollController();
  int _hours = 0;
  int _minutes = 0;
  bool _unknown = false;
  bool _quiet = false;

  int get _total => _hours * 60 + _minutes;

  @override
  void dispose() {
    _hoursWheel.dispose();
    _minutesWheel.dispose();
    super.dispose();
  }

  void _moved(VoidCallback change) {
    if (_quiet) return;
    setState(() {
      change();
      _unknown = false;
    });
    widget.onChanged(_total == 0 ? null : _total, _total > 0);
  }

  void _noIdea() {
    _quiet = true;
    setState(() {
      _unknown = true;
      _hours = _minutes = 0;
    });
    _hoursWheel.jumpToItem(0);
    _minutesWheel.jumpToItem(0);
    _quiet = false;
    widget.onChanged(null, true);
  }

  @override
  Widget build(BuildContext context) {
    final dim = _total == 0;
    return _WheelGroup(
      title: '¿Cuánto tardaste?',
      body: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MoodyWheel(key: ValueKey('${widget.keyPrefix}-duration'), width: 46, dim: dim, controller: _hoursWheel, items: [for (var h = 0; h <= 15; h++) '$h h'], fontSize: 13, onChanged: (i) => _moved(() => _hours = i)),
          SizedBox(width: context.px(3)),
          MoodyWheel(key: ValueKey('${widget.keyPrefix}-minutes'), width: 52, dim: dim, controller: _minutesWheel, items: [for (final m in minuteLabels(1)) '$m min'], fontSize: 12, onChanged: (i) => _moved(() => _minutes = i)),
        ],
      ),
      choice: _SmallChoice(key: ValueKey('${widget.keyPrefix}-unknown'), label: 'No sé', on: _unknown, onTap: _noIdea),
    );
  }
}

class _CompletionDialogState extends State<_CompletionDialog> {
  CompletionFace? _face;

  late final DateTime _now = widget.now ?? DateTime.now();

  /// En qué momento la hizo (solo sin hora), en minutos desde medianoche.
  int? _moment;

  int? _minutes;

  /// Ya dijo cuánto tardó, o que no sabe.
  bool _answered = false;

  bool get _untimed => widget.askHour && (widget.task.scheduledStart == null || widget.task.allDay);

  bool get _ready => _face != null && (!_untimed || _moment != null) && (widget.task.isEvent || _answered);

  /// Lo que falta para terminar.
  String? get _missing {
    final moment = _untimed && _moment == null, spent = !widget.task.isEvent && !_answered;
    if (_face == null) return 'Elige cómo te fue.';
    if (moment && spent) return 'Dime en qué momento y cuánto tardaste.';
    if (moment) return 'Dime en qué momento, o toca **Ahora**.';
    if (spent) return 'Dime cuánto tardaste, o toca **No sé**.';
    return null;
  }

  void _finish() {
    final face = _face;
    if (face == null || !_ready) return;
    final moment = _moment;
    final done = _untimed && moment != null ? DateTime(_now.year, _now.month, _now.day, moment ~/ 60, moment % 60) : null;
    Navigator.pop(context, FeelingResult(face.$2, actualMinutes: _minutes, actualSatisfaction: face.$3, doneAt: done));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = widget.task;
    final face = _face;
    final spend = EnergyCurve.spend(task, face?.$2 ?? TaskEnergyFeedback.good, actualMinutes: _minutes);
    final spent = SpentPicker(
      onChanged: (minutes, answered) => setState(() {
        _minutes = minutes;
        _answered = answered;
      }),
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
                  Expanded(child: MomentPicker(now: _now, onChanged: (minute) => setState(() => _moment = minute))),
                  if (!task.isEvent) ...[SizedBox(width: context.px(6)), Expanded(child: spent)],
                ],
              )
            // Un evento ya dice cuánto dura.
            else if (!task.isEvent)
              spent,
            if (_missing != null)
              Padding(
                padding: EdgeInsets.only(top: context.px(4)),
                child: Text.rich(
                  boldSpan(_missing!, AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5)), color: moody.textSecondary),
                  key: const ValueKey('feeling-missing'),
                  textAlign: TextAlign.center,
                ),
              ),
            SizedBox(height: context.px(10)),
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: () {
                    final colors = reliefPlain(context);
                    return ReliefButton(
                      key: const ValueKey('feeling-cancel'),
                      onPressed: () => Navigator.pop(context, const FeelingResult.cancel()),
                      face: colors.face,
                      lip: colors.lip,
                      border: colors.border,
                      padding: context.pad(6, 8, 6, 8),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(task.isEvent ? 'Cancelar' : 'No he terminado', textAlign: TextAlign.center, maxLines: 1, style: AppText.pill.copyWith(color: colors.ink, fontSize: context.px(11)))),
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
                      onPressed: _ready ? _finish : null,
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
                        style: AppText.pill.copyWith(fontSize: context.px(11.5), fontWeight: FontWeight.w800, color: _ready ? colors.ink : moody.textMuted),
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

/// Un título pequeño, sus ruedas y, debajo, el botón que casi no resalta.
class _WheelGroup extends StatelessWidget {
  const _WheelGroup({required this.title, required this.body, required this.choice});

  final String title;
  final Widget body;
  final Widget choice;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(title, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10))),
      const SizedBox(height: 4),
      FittedBox(fit: BoxFit.scaleDown, child: body),
      choice,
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
