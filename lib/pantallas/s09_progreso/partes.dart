// Qué hace: 9 · Piezas de Progreso: periodo, indicador principal y laterales,
//   partículas, hallazgos y logros.
// Usado por: pantallas/s09_progreso/progreso.dart
// Depende de: algorithm/insights.dart, pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/movimiento.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/haptics.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../algorithm/insights.dart';
import '../s00_lenguaje_visual/movimiento.dart';
import '../../services/haptics.dart';
import '../s00_lenguaje_visual/tema.dart';

/// La carita de la calidad según su palabra.
IconData qualityFace(String? label) => switch (label) {
  'Muy bien' => Icons.sentiment_very_satisfied_rounded,
  'Bien' => Icons.sentiment_satisfied_alt_rounded,
  'Mejorable' => Icons.sentiment_neutral_rounded,
  'Regular' => Icons.sentiment_dissatisfied_rounded,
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
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));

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
            builder: (context, child) => Transform.translate(offset: Offset(0, -5 * Curves.easeInOut.transform(_float.value)), child: child),
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(colors: [Color(0xFFFFE7A3), Color(0xFFFFC43D)], center: Alignment(-.3, -.35)),
                boxShadow: [BoxShadow(color: const Color(0xFFFFC43D).withValues(alpha: .55), blurRadius: 26, spreadRadius: -4)],
              ),
              child: Icon(qualityFace(widget.label), size: 62, color: const Color(0xFF5B3A00)),
            ),
          ),
          const SizedBox(height: 10),
          Text(widget.label ?? 'Aún te conozco', style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(30), fontWeight: FontWeight.w900)),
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

/// Un indicador secundario: palabra grande, cifra pequeña debajo y su nombre,
/// con brillo y partículas propias.
class SideIndicator extends StatelessWidget {
  const SideIndicator({
    super.key,
    required this.icon,
    required this.color,
    required this.word,
    required this.detail,
    required this.label,
    required this.onTap,
    this.off = false,
  });

  final IconData icon;
  final Color color;
  final String word;
  final String detail;
  final String label;
  final VoidCallback onTap;
  final bool off;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final shown = off ? moody.textMuted : color;
    return Material(
      color: moody.isDark ? const Color(0xFF10141C) : const Color(0xFFF2F4F8),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            if (!off) Positioned.fill(child: Particles(color: color)),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: off ? null : [BoxShadow(color: color.withValues(alpha: .55), blurRadius: 22, spreadRadius: -2)],
                    ),
                    child: Icon(icon, color: shown, size: 32),
                  ),
                  const SizedBox(height: 4),
                  Text(word, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(12.5), fontWeight: FontWeight.w900)),
                  Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9))),
                  const SizedBox(height: 3),
                  Text(
                    label.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w900, fontSize: context.px(6.2), letterSpacing: .8, height: 1.15),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chispas que suben despacio detrás de un indicador.
class Particles extends StatefulWidget {
  const Particles({super.key, required this.color});

  final Color color;

  @override
  State<Particles> createState() => _ParticlesState();
}

class _ParticlesState extends State<Particles> with SingleTickerProviderStateMixin {
  late final AmbientClock _clock = AmbientClock(this, frameInterval: const Duration(milliseconds: 40));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.setRunning(MotionScope.ambientOf(context));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(child: CustomPaint(painter: _SparkPainter(_clock, widget.color))),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.clock, this.color) : super(repaint: clock);

  final AmbientClock clock;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.seconds;
    final glow = Offset(size.width / 2, 30);
    canvas.drawCircle(
      glow,
      44,
      Paint()..shader = RadialGradient(colors: [color.withValues(alpha: .28), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: glow, radius: 44)),
    );
    final paint = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < 7; i++) {
      final phase = (t / 2.5 + i / 7) % 1;
      final x = size.width * (.18 + .64 * ((i * 37) % 7) / 6) + math.sin(t * 1.3 + i) * 4;
      final y = 48 - phase * 34;
      final a = phase < .2 ? phase / .2 : 1 - (phase - .2) / .8;
      paint.color = color.withValues(alpha: .85 * a);
      canvas.drawCircle(Offset(x, y), 1.6, paint);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.color != color;
}

/// Lo que conviene mejorar: un carrusel de tarjetas cortas con su dato.
class FindingsCarousel extends StatefulWidget {
  const FindingsCarousel({super.key, required this.findings});

  final List<Insight> findings;

  @override
  State<FindingsCarousel> createState() => _FindingsCarouselState();
}

class _FindingsCarouselState extends State<FindingsCarousel> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final items = widget.findings;
    if (items.isEmpty) return const SizedBox.shrink();
    final page = _page % items.length;
    final current = items[page];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Lo que encontré', style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: context.px(10.5)))),
            Text('${page + 1} de ${items.length}', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onHorizontalDragEnd: items.length < 2
              ? null
              : (details) {
                  final v = details.primaryVelocity ?? 0;
                  if (v.abs() < 120) return;
                  Haptics.selection();
                  setState(() => _page = (page + (v < 0 ? 1 : -1)) % items.length);
                },
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
            child: Container(
              key: ValueKey('finding-$page'),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: moody.isDark ? const Color(0xFF10141C) : const Color(0xFFF2F4F8),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.amber.withValues(alpha: .45)),
                boxShadow: [BoxShadow(color: const Color(0xFFEE8516).withValues(alpha: .35), blurRadius: 26, spreadRadius: -10, offset: const Offset(0, 10))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('MEJORAR', style: AppText.caption.copyWith(color: const Color(0xFFC46A00), fontWeight: FontWeight.w900, letterSpacing: 1.1, fontSize: context.px(6.6))),
                  const SizedBox(height: 4),
                  Text(current.text, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(10.2), height: 1.25)),
                  const SizedBox(height: 4),
                  Text(current.evidence, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(8.2))),
                ],
              ),
            ),
          ),
        ),
        if (items.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  AnimatedContainer(
                    duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    width: i == page ? 16 : 6,
                    height: 6,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: AppColors.amber.withValues(alpha: i == page ? 1 : .45)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Los logros: una tarjeta que felicita y nombra cada logro con su dato.
class AchievementsCard extends StatelessWidget {
  const AchievementsCard({super.key, required this.items, this.allGood = false});

  /// (icono, frase).
  final List<(IconData, String)> items;
  final bool allGood;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('progress-achievements'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(AppColors.leaf.withValues(alpha: .12), moody.isDark ? const Color(0xFF10141C) : const Color(0xFFF2F4F8)),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.leaf.withValues(alpha: .4)),
        boxShadow: [BoxShadow(color: AppColors.leaf.withValues(alpha: .3), blurRadius: 26, spreadRadius: -10, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFB020), size: 30, shadows: [Shadow(color: Color(0x99FFC43D), blurRadius: 12)]),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(allGood ? '¡Semana de logros!' : '¡Vas muy bien en esto!', style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(10.2))),
                    Text(allGood ? 'Todo va bien: sigue así' : 'Sigue así', style: AppText.caption.copyWith(color: AppColors.leafDeep, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (icon, text) in items)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: moody.background),
                    child: Icon(icon, size: 15, color: AppColors.leafDeep),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(8.9)))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
