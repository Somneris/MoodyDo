// Qué hace: 9 · El icono y la cifra que brillan en los indicadores.
// Usado por: pantallas/progreso/componentes/ventana_racha_del_dia.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: comun/diseno/movimiento.dart, comun/diseno/tema.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../comun/diseno/movimiento.dart';
import '../../../comun/diseno/tema.dart';

/// Un icono grande que flota (como respirando) con un halo de su color. Con
/// [flame] el halo pulsa en ámbar y naranja y suben chispas, como una llama.
/// Con [dim] queda gris y quieto (la racha apagada).
class GlowingIcon extends StatefulWidget {
  const GlowingIcon({super.key, required this.icon, required this.color, this.size = 40, this.flame = false, this.dim = false, this.phase = 0});

  final IconData icon;
  final Color color;
  final double size;
  final bool flame;
  final bool dim;

  /// Desfase de la flotación (0–1).
  final double phase;

  @override
  State<GlowingIcon> createState() => _GlowingIconState();
}

class _GlowingIconState extends State<GlowingIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context) && !widget.dim) {
      if (!_time.isAnimating) _time.repeat();
    } else {
      _time
        ..stop()
        ..value = 0.25;
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return AnimatedBuilder(
      animation: _time,
      builder: (context, _) {
        final t = (_time.value + widget.phase) % 1;
        final wave = math.sin(t * 2 * math.pi);
        final float = widget.dim ? 0.0 : wave * size * 0.07;
        final glow = widget.dim ? 0.0 : (widget.flame ? 0.55 + 0.35 * (0.5 + 0.5 * math.sin(t * 4 * math.pi)) : 0.35 + 0.15 * wave);
        final color = widget.dim ? context.moody.textMuted : widget.color;
        return Transform.translate(
          offset: Offset(0, float),
          child: SizedBox.square(
            dimension: size * 1.7,
            child: CustomPaint(
              painter: _HaloPainter(color: color, glow: glow, flame: widget.flame && !widget.dim, t: t),
              child: Center(
                child: widget.flame && !widget.dim
                    ? ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (rect) => const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [AppColors.red, AppColors.flame, AppColors.amber, Color(0xFFFFF1B8)],
                        ).createShader(rect),
                        child: Icon(widget.icon, size: size),
                      )
                    : Icon(widget.icon, size: size, color: color),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.color, required this.glow, required this.flame, required this.t});

  final Color color;
  final double glow;
  final bool flame;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (glow <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final halo = flame ? AppColors.flame : color;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            halo.withValues(alpha: 0.42 * glow),
            halo.withValues(alpha: 0.12 * glow),
            halo.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    if (!flame) return;
    // Chispas que suben y se apagan.
    for (var i = 0; i < 6; i++) {
      final seed = (math.sin(i * 12.9898) * 43758.5453) % 1;
      final phase = (t * (0.8 + 0.3 * (i % 3)) + seed.abs()) % 1;
      final x = center.dx + (seed - 0.5) * radius * 0.9 + math.sin(phase * 6 + i) * 3;
      final y = center.dy + radius * 0.35 - phase * radius * 1.1;
      final fade = math.sin(phase * math.pi);
      canvas.drawCircle(Offset(x, y), 1.6 + (i % 2), Paint()..color = AppColors.amber.withValues(alpha: 0.8 * fade));
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.glow != glow || old.t != t || old.color != color || old.flame != flame;
}

/// Una cifra grande con un degradado de su color y un brillo suave.
class GlowingNumber extends StatelessWidget {
  const GlowingNumber({super.key, required this.value, required this.color, this.fontSize = 30, this.dim = false});

  final String value;
  final Color color;
  final double fontSize;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final base = dim ? context.moody.textMuted : color;
    final style = AppText.metric.copyWith(fontSize: fontSize, fontWeight: FontWeight.w900, color: Colors.white);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(base, Colors.white, 0.35)!, base]).createShader(rect),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, maxLines: 1, style: style),
      ),
    );
  }
}
