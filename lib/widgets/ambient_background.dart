// Qué hace: Fondo con luces muy tenues azul y verde, animado con un shader.
// Usado por: screens/onboarding_screen.dart, screens/session_gate.dart,
//   screens/shell_screen.dart, screens/welcome_screen.dart
// Depende de: motion/motion.dart, theme/app_theme.dart
// Notas: Se pausa fuera de pantalla y en segundo plano.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../theme/app_theme.dart';

/// Fondo atmosférico animado de toda la aplicación.
///
/// Se dibuja una sola vez detrás de todas las secciones, dentro de un
/// [RepaintBoundary], y se repinta a ~30 fps porque sus campos de luz se
/// mueven lentamente. Usa `shaders/ambient.frag`; si no está disponible, un
/// pintor de degradados radiales reproduce el mismo efecto.
class AmbientBackground extends StatefulWidget {
  const AmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin {
  static const _asset = 'shaders/ambient.frag';
  late final AmbientClock _clock = AmbientClock(
    this,
    frameInterval: const Duration(milliseconds: 33),
  );
  ui.FragmentShader? _shader;
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = MotionScope.ambientOf(context);
    _clock.setRunning(animate);
    if (animate && _shader == null && !_loading) {
      _loading = true;
      ShaderPrograms.load(_asset).then((program) {
        if (mounted && program != null) {
          setState(() => _shader = program.fragmentShader());
        }
      });
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final shader = _shader;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: shader == null
                ? _FallbackAmbientPainter(clock: _clock, colors: moody)
                : _ShaderAmbientPainter(
                    clock: _clock,
                    shader: shader,
                    colors: moody,
                  ),
          ),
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

class _ShaderAmbientPainter extends CustomPainter {
  _ShaderAmbientPainter({
    required this.clock,
    required this.shader,
    required this.colors,
  }) : super(repaint: clock);

  final AmbientClock clock;
  final ui.FragmentShader shader;
  final MoodyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final palette = _palette(colors);
    var i = 0;
    void color(Color c) {
      shader
        ..setFloat(i++, c.r)
        ..setFloat(i++, c.g)
        ..setFloat(i++, c.b);
    }

    shader
      ..setFloat(i++, size.width)
      ..setFloat(i++, size.height)
      ..setFloat(i++, clock.seconds);
    for (final c in palette) {
      color(c);
    }
    shader.setFloat(i++, colors.isDark ? 0.78 : 0.42);
    shader.setFloat(i++, colors.isDark ? 1 : 0); // viñeta solo en oscuro
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_ShaderAmbientPainter old) =>
      old.colors != colors || old.shader != shader;
}

/// Respaldo sin shaders: mismo movimiento con degradados radiales.
class _FallbackAmbientPainter extends CustomPainter {
  _FallbackAmbientPainter({required this.clock, required this.colors})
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
  bool shouldRepaint(_FallbackAmbientPainter old) => old.colors != colors;
}
