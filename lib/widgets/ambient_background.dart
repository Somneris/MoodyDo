// Qué hace: Fondo con luces muy tenues azul y verde, con degradados que se mueven
//   despacio.
// Usado por: screens/onboarding_screen.dart, screens/session_gate.dart,
//   screens/shell_screen.dart, screens/tutorial_screen.dart,
//   screens/welcome_screen.dart
// Depende de: motion/motion.dart, theme/app_theme.dart
// Notas: Sin shaders. Se pausa fuera de pantalla, en segundo plano y con reducir
//   movimiento.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../theme/app_theme.dart';

/// Fondo atmosférico de toda la aplicación: degradados, sin shaders, para que
/// se vea igual en cualquier GPU. Se repinta a ~15 fps porque se mueve muy
/// despacio, y se detiene con "reducir movimiento".
class AmbientBackground extends StatefulWidget {
  const AmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin {
  late final AmbientClock _clock = AmbientClock(
    this,
    frameInterval: const Duration(milliseconds: 66),
  );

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
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(painter: _AmbientPainter(clock: _clock, colors: context.moody)),
        ),
        widget.child,
      ],
    );
  }
}

List<Color> _palette(MoodyColors colors) => colors.isDark
    ? [
        const Color(0xFF07111F),
        colors.backgroundDeep,
        colors.glowBlue,
        colors.glowCyan,
      ]
    : [
        const Color(0xFFFFFFFF),
        colors.backgroundDeep,
        colors.glowBlue,
        colors.glowCyan,
      ];

/// Degradado vertical con tres luces suaves que se desplazan muy despacio.
class _AmbientPainter extends CustomPainter {
  _AmbientPainter({required this.clock, required this.colors})
    : super(repaint: clock);

  final AmbientClock clock;
  final MoodyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final palette = _palette(colors);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette[0], palette[1]],
        ).createShader(rect),
    );
    final t = clock.seconds;
    void glow(Color color, double x, double y, double radius, double alpha) {
      final center = Offset(size.width * x, size.height * y);
      final r = size.shortestSide * radius;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }

    final k = colors.isDark ? 1.0 : 0.42;
    glow(palette[2], 0.5 + 0.22 * math.sin(t * 0.05), 0.16 + 0.05 * math.sin(t * 0.07), 0.95, 0.45 * k);
    glow(palette[3], 0.15 + 0.18 * math.sin(t * 0.037 + 2), 0.55 + 0.12 * math.cos(t * 0.041), 0.8, 0.22 * k);
    glow(palette[2], 0.85 + 0.12 * math.cos(t * 0.029), 0.86 + 0.06 * math.sin(t * 0.053), 0.9, 0.22 * k);
  }

  @override
  bool shouldRepaint(_AmbientPainter old) => old.colors != colors;
}
