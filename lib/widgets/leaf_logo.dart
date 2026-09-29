import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Logo de la app: dos hojitas desvanecidas en degradado verde -> azul.
/// No es un emoji: se dibuja a mano con CustomPainter para poder controlar
/// el desvanecido y reutilizarlo como marca de "Moody" (el asistente/IA)
/// en cualquier tamaño.
class LeafLogo extends StatelessWidget {
  const LeafLogo({
    super.key,
    this.size = 34,
    this.mirrored = false,
    this.opacity = 1.0,
  });

  final double size;
  final bool mirrored;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Transform.flip(
        flipX: mirrored,
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(painter: _LeafPainter()),
        ),
      ),
    );
  }
}

class _LeafPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    void drawLeaf({
      required Offset origin,
      required double rotation,
      required double scale,
      required List<Color> colors,
      required double fade,
    }) {
      final path = Path();
      path.moveTo(0, 0);
      path.quadraticBezierTo(w * 0.62, -h * 0.10, w * 0.66, h * 0.36);
      path.quadraticBezierTo(w * 0.60, h * 0.74, 0, h * 0.02);
      path.close();

      final rect = Rect.fromLTWH(0, -h * 0.2, w * 0.7, h * 0.9);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.rotate(rotation);
      canvas.scale(scale);
      canvas.drawPath(path, paint);

      // vena central, muy sutil, para dar textura de hoja
      final veinPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.35 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1;
      final vein = Path()
        ..moveTo(w * 0.04, h * 0.02)
        ..quadraticBezierTo(w * 0.30, h * 0.20, w * 0.42, h * 0.42);
      canvas.drawPath(vein, veinPaint);
      canvas.restore();
    }

    // Hoja trasera, más pequeña y más desvanecida -> sensación de "vida".
    drawLeaf(
      origin: Offset(w * 0.30, h * 0.10),
      rotation: -0.35,
      scale: 0.66,
      colors: [
        AppColors.blue.withValues(alpha: 0.55),
        AppColors.green.withValues(alpha: 0.15),
      ],
      fade: 0.5,
    );

    // Hoja delantera, definida.
    drawLeaf(
      origin: Offset(w * 0.08, h * 0.20),
      rotation: -0.08,
      scale: 0.92,
      colors: [
        AppColors.green,
        AppColors.blue.withValues(alpha: 0.85),
      ],
      fade: 1,
    );
  }

  @override
  bool shouldRepaint(covariant _LeafPainter oldDelegate) => false;
}
