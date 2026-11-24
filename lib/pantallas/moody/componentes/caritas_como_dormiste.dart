// Qué hace: 1 · Las tres caritas de «¿Qué tal dormiste?» (R1).
// Usado por: pantallas/moody/pantallas/pantalla_moody.dart
// Depende de: algoritmo/curva_de_energia.dart, comun/componentes/emoji.dart,
//   comun/diseno/escala.dart, comun/diseno/tema.dart, modelos/registro_diario.dart
import '../../../comun/componentes/emoji.dart';
import 'package:flutter/material.dart';
import '../../../algoritmo/curva_de_energia.dart';
import '../../../modelos/registro_diario.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/escala.dart';

/// R1 · Las caritas de «¿Qué tal dormiste?»: fijan la energía de partida.
const kWakeFaces = [
  ('wake-great', DailyMood.great, EnergyCurve.morningGreat, Icons.sentiment_very_satisfied_rounded, AppColors.electricBlue, 'Superbién'),
  ('wake-normal', DailyMood.neutral, EnergyCurve.morningNormal, Icons.sentiment_satisfied_rounded, AppColors.leafDeep, 'Normal'),
  ('wake-tired', DailyMood.tired, EnergyCurve.morningTired, Icons.bedtime_rounded, kWakeTired, 'Cansado'),
];

const kWakeTired = Color(0xFFFF9A3D);

/// «¿Qué tal dormiste?»: tres caritas que flotan.
class SleepFaces extends StatelessWidget {
  const SleepFaces({super.key, required this.onAnswer});

  final void Function(DailyMood mood, double energy) onAnswer;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final (i, (key, mood, energy, icon, _, label)) in kWakeFaces.indexed)
        Flexible(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.px(7)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _FloatingFace(key: ValueKey(key), icon: icon, label: label, phase: i / 3, onTap: () => onAnswer(mood, energy)),
            ),
          ),
        ),
    ],
  );
}

class _FloatingFace extends StatefulWidget {
  const _FloatingFace({super.key, required this.icon, required this.label, required this.phase, required this.onTap});

  final IconData icon;
  final String label;
  final double phase;
  final VoidCallback onTap;

  @override
  State<_FloatingFace> createState() => _FloatingFaceState();
}

class _FloatingFaceState extends State<_FloatingFace> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.valuesOf(context).enabled) return;
    if (!_float.isAnimating) _float.repeat(reverse: true);
    _float.value = widget.phase;
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: widget.onTap,
    radius: 40,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _float,
          builder: (context, child) => Transform.translate(offset: Offset(0, -4 * Curves.easeInOut.transform(_float.value)), child: child),
          child: Container(
            width: context.px(44),
            height: context.px(44),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: .22),
              border: Border.all(color: Colors.white.withValues(alpha: .35)),
            ),
            alignment: Alignment.center,
            child: MoodyEmoji(widget.icon, color: Colors.white, size: context.px(30)),
          ),
        ),
        SizedBox(height: context.px(4)),
        Text(
          widget.label,
          style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: context.px(10)),
        ),
      ],
    ),
  );
}
