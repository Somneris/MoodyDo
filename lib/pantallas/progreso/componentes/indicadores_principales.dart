// Qué hace: 9 · Piezas de Progreso: periodo, indicador principal y laterales,
//   partículas, hallazgos y logros.
// Usado por: pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: comun/componentes/emoji.dart, comun/diseno/escala.dart,
//   comun/diseno/movimiento.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, pantallas/progreso/componentes/icono_brillante.dart,
//   servicios/vibracion.dart
import '../../../comun/componentes/emoji.dart';
import 'icono_brillante.dart';
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';

import '../../../comun/diseno/movimiento.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// La carita de la calidad según su palabra.
IconData qualityFace(String? label) => switch (label) {
  'Muy bien' => Icons.mood_rounded,
  'Bien' => Icons.sentiment_very_satisfied_rounded,
  'Mejorable' => Icons.sentiment_dissatisfied_rounded,
  'Regular' => Icons.mood_bad_rounded,
  'No muy bien' => Icons.sentiment_very_dissatisfied_rounded,
  _ => Icons.spa_rounded,
};

/// La palabra de un porcentaje (los mismos cortes que la calidad).
String rateWord(double? rate) {
  if (rate == null) return '—';
  if (rate >= .85) return 'Muy bien';
  if (rate >= .70) return 'Bien';
  if (rate >= .55) return 'Mejorable';
  if (rate >= .40) return 'Regular';
  return 'No muy bien';
}

/// Esta semana | Últimos 30 días.
class PeriodChips extends StatelessWidget {
  const PeriodChips({super.key, required this.month, required this.onChanged});

  final bool month;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, bool on, bool value, Key key) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: on ? Colors.white : Colors.white.withValues(alpha: .18),
        shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: on ? 1 : .32))),
        child: InkWell(
          key: key,
          customBorder: const StadiumBorder(),
          onTap: () {
            Haptics.selection();
            onChanged(value);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            child: Text(label, style: AppText.pill.copyWith(fontSize: context.px(8.2), color: on ? const Color(0xFF10141C) : Colors.white)),
          ),
        ),
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chip('Esta semana', !month, false, const ValueKey('period-week')),
          chip('Últimos 30 días', month, true, const ValueKey('period-month')),
        ],
      ),
    );
  }
}

/// El indicador principal: la carita animada, la palabra, su nombre pequeño y
/// el veredicto.
class MainIndicator extends StatefulWidget {
  const MainIndicator({super.key, required this.label, required this.verdict, required this.onTap});

  final String? label;
  final InlineSpan verdict;
  final VoidCallback onTap;

  @override
  State<MainIndicator> createState() => _MainIndicatorState();
}

class _MainIndicatorState extends State<MainIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_float.isAnimating) _float.repeat(reverse: true);
    } else {
      _float.stop();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InkWell(
    key: const ValueKey('indicator-quality'),
    borderRadius: BorderRadius.circular(24),
    onTap: widget.onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _float,
            // Sube, se inclina un poco y crece: que se note vivo.
            builder: (context, child) {
              final t = Curves.easeInOut.transform(_float.value);
              return Transform.translate(
                offset: Offset(0, -context.px(7) * t),
                child: Transform.rotate(angle: (t - .5) * .16, child: Transform.scale(scale: 1 + .06 * t, child: child)),
              );
            },
            child: MoodyEmoji(qualityFace(widget.label), size: context.px(62), color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(widget.label ?? 'Conociéndote', style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(30), fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(
            'CALIDAD DE PLANIFICACIÓN',
            style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .8), fontWeight: FontWeight.w800, letterSpacing: 1.3, fontSize: context.px(6.6)),
          ),
          const SizedBox(height: 10),
          Text.rich(
            widget.verdict,
            key: const ValueKey('quality-verdict'),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: Colors.white, fontSize: context.px(9.5)),
          ),
        ],
      ),
    ),
  );
}

/// El color de cada nivel: tiñe la luz de Progreso y la tarjeta de la semana.
Color qualityColor(String? label, bool dark) => switch (label) {
  'Muy bien' => dark ? const Color(0xFF1FD394) : const Color(0xFF12A872),
  'Bien' => dark ? const Color(0xFF4AA0FF) : const Color(0xFF2D8CFF),
  'Mejorable' => dark ? const Color(0xFFFFB347) : const Color(0xFFFFA23D),
  'Regular' => dark ? const Color(0xFFFF8F2E) : const Color(0xFFFF8A1F),
  'No muy bien' => dark ? const Color(0xFFFF5F86) : const Color(0xFFFF5C80),
  _ => dark ? const Color(0xFF7A55E8) : const Color(0xFF8660EE),
};

/// Un indicador secundario: la palabra y el icono, del color de su estado, que
/// también ilumina la tarjeta por fuera.
class SideIndicator extends StatelessWidget {
  const SideIndicator({super.key, required this.icon, required this.color, required this.word, required this.detail, required this.label, required this.onTap, this.off = false, this.flame = false});

  final bool flame;
  final IconData icon;
  final Color color;
  final String word;
  final String detail;
  final String label;
  final VoidCallback onTap;

  /// Apagada: un brillo azul grisáceo.
  final bool off;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final shown = off ? const Color(0xFF8FA6CC) : color;
    final radius = BorderRadius.circular(context.px(18));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [BoxShadow(color: shown.withValues(alpha: off ? .34 : .72), blurRadius: context.px(24), spreadRadius: -context.px(3), offset: Offset(0, context.px(2)))],
      ),
      child: Material(
        color: MoodySurface.card(context),
        shape: RoundedRectangleBorder(borderRadius: radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: context.pad(8, 10, 8, 9),
            child: Column(
              children: [
                const SizedBox(width: double.infinity),
                // La racha viva, con la misma llama y chispas de «Tu racha».
                if (flame && !off)
                  SizedBox(
                    height: context.px(34),
                    child: OverflowBox(maxHeight: double.infinity, maxWidth: double.infinity, child: GlowingIcon(icon: icon, color: shown, size: context.px(30), flame: true)),
                  )
                else
                  SizedBox(height: context.px(34), child: Center(child: MoodyEmoji(icon, color: shown, size: context.px(29), dim: off))),
                SizedBox(height: context.px(3)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(word, maxLines: 1, style: AppText.headline.copyWith(color: off ? moody.textPrimary : shown, fontSize: context.px(14), fontWeight: FontWeight.w900)),
                ),
                Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(9))),
                SizedBox(height: context.px(2)),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(8.5), height: 1.15),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
