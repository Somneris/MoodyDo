// Qué hace: Hoja de la marca, dibujada con código.
// Usado por: screens/algorithm_tour_screen.dart, widgets/app_header.dart,
//   widgets/bottom_nav.dart, widgets/moody_badge.dart
// Depende de: theme/app_theme.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Hoja de MoodyDo: una forma vectorial con degradado verde y nervadura.
/// Se dibuja con [CustomPainter] para escalarla sin pérdida y reutilizarla
/// como marca en el header, la navegación y los botones de ánimo.
class LeafLogo extends StatelessWidget {
  const LeafLogo({
    super.key,
    this.size = 34,
    this.mirrored = false,
    this.opacity = 1.0,
    this.color,
  });

  final double size;
  final bool mirrored;
  final double opacity;

  /// Color sólido opcional (por ejemplo, blanco sobre un botón verde).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Transform.flip(
        flipX: mirrored,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _LeafPainter(color)),
        ),
      ),
    );
  }
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter(this.color);

  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(math.pi / 5);
    canvas.translate(-w / 2, -h / 2);

    final leaf = Path()
      ..moveTo(w * 0.5, h * 0.04)
      ..cubicTo(w * 0.86, h * 0.22, w * 0.88, h * 0.66, w * 0.5, h * 0.90)
      ..cubicTo(w * 0.12, h * 0.66, w * 0.14, h * 0.22, w * 0.5, h * 0.04)
      ..close();
    final bounds = Offset.zero & size;
    final fill = Paint();
    if (color != null) {
      fill.color = color!;
    } else {
      fill.shader = AppGradients.leaf.createShader(bounds);
    }
    canvas.drawPath(leaf, fill);

    final vein = Paint()
      ..color = (color == null ? Colors.white : Colors.black).withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1, w * 0.045);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.5, h * 0.16)
        ..lineTo(w * 0.5, h * 0.98),
      vein,
    );
    final side = vein..strokeWidth = math.max(0.8, w * 0.03);
    for (final y in [0.36, 0.52, 0.68]) {
      canvas.drawLine(Offset(w * 0.5, h * (y + 0.08)), Offset(w * 0.68, h * y), side);
      canvas.drawLine(Offset(w * 0.5, h * (y + 0.08)), Offset(w * 0.32, h * y), side);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LeafPainter oldDelegate) =>
      oldDelegate.color != color;
}
