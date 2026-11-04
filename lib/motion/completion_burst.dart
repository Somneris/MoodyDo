// Qué hace: animación breve al completar: un anillo verde y unas chispas salen
//   del punto tocado, en la capa superior y sin bloquear los toques.
// Usado por: widgets/home_components.dart
// Depende de: theme/app_theme.dart
// Notas: con "reducir movimiento" no se muestra.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

void showCompletionBurst(BuildContext context, Offset center) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          onEnd: () => entry.remove(),
          builder: (_, value, _) => CustomPaint(painter: _BurstPainter(center, value)),
        ),
      ),
    ),
  );
  overlay.insert(entry);
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.center, this.progress);

  final Offset center;
  final double progress;

  static const _colors = [AppColors.leaf, AppColors.electricBlue, AppColors.amber];

  @override
  void paint(Canvas canvas, Size size) {
    final fade = 1 - progress;
    canvas.drawCircle(
      center,
      16 + 26 * progress,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * fade
        ..color = AppColors.leaf.withValues(alpha: fade),
    );
    const count = 9;
    for (var i = 0; i < count; i++) {
      final angle = i / count * 2 * math.pi - math.pi / 2;
      final distance = 14 + 42 * progress;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * distance,
        3.4 * fade + 0.4,
        Paint()..color = _colors[i % _colors.length].withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.progress != progress;
}
