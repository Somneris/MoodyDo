import 'dart:math' as math;

import 'package:flutter/material.dart';

class MoodyOrb extends StatefulWidget {
  const MoodyOrb({
    super.key,
    this.size = 112,
    this.offset = Offset.zero,
    this.scale = 1,
    this.rotationY = 0,
    this.isProcessing = false,
    this.animated = true,
  });

  final double size;
  final Offset offset;
  final double scale;
  final double rotationY;
  final bool isProcessing;
  final bool animated;

  @override
  State<MoodyOrb> createState() => _MoodyOrbState();
}

class _MoodyOrbState extends State<MoodyOrb> with TickerProviderStateMixin {
  late final AnimationController _glowController;
  late final AnimationController _rotationController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    );
    if (widget.animated) _glowController.repeat();
    if (widget.isProcessing) _rotationController.repeat();
  }

  @override
  void didUpdateWidget(covariant MoodyOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animated != oldWidget.animated) {
      if (widget.animated) {
        _glowController.repeat();
      } else {
        _glowController.stop();
      }
    }
    if (widget.isProcessing != oldWidget.isProcessing) {
      if (widget.isProcessing) {
        _rotationController.repeat();
      } else {
        _rotationController.stop();
        _rotationController.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Moody, esfera de energía',
      child: TickerMode(
        enabled: !MediaQuery.disableAnimationsOf(context),
        child: Transform.translate(
          offset: widget.offset,
          child: Transform.scale(
            scale: widget.scale,
            child: AnimatedBuilder(
              animation: Listenable.merge([
                if (widget.animated) _glowController,
                if (widget.isProcessing) _rotationController,
              ]),
              child: SizedBox.square(
                dimension: widget.size,
                child: const CustomPaint(),
              ),
              builder: (context, child) {
                final processingAngle = widget.isProcessing
                    ? math.sin(_rotationController.value * math.pi * 2) * 0.13
                    : 0.0;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateY(widget.rotationY + processingAngle),
                  child: CustomPaint(
                    painter: _MoodyOrbPainter(
                      phase: widget.animated ? _glowController.value : 0.25,
                    ),
                    child: child,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodyOrbPainter extends CustomPainter {
  const _MoodyOrbPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    final angle = phase * math.pi * 2;
    const liquidColors = [
      Color(0xFF48BFE0),
      Color(0xFF72D6A6),
      Color(0xFF48BFE0),
    ];
    final colorPosition = (phase % 1) * (liquidColors.length - 1);
    final colorIndex = colorPosition.floor().clamp(0, liquidColors.length - 2);
    final haloColor = Color.lerp(
      liquidColors[colorIndex],
      liquidColors[(colorIndex + 1) % liquidColors.length],
      Curves.easeInOut.transform(colorPosition - colorPosition.floor()),
    )!;

    canvas.drawCircle(
      center,
      radius * 0.76,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(
              haloColor,
              liquidColors[colorIndex + 1],
              (math.sin(angle) + 1) / 2,
            )!.withValues(alpha: 0.32),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    final orbBounds = Rect.fromCircle(center: center, radius: radius * 0.35);
    canvas.drawCircle(
      center,
      radius * 0.35,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(-0.32 + math.sin(angle) * 0.12, -0.38),
          colors: const [Color(0xFFFFFFFF), Color(0xFFEAF8F7)],
        ).createShader(orbBounds),
    );

    final ringRect = Rect.fromCircle(center: center, radius: radius * 0.4);
    final ringShader = SweepGradient(
      startAngle: angle,
      endAngle: angle + math.pi * 2,
      colors: [
        haloColor.withValues(alpha: 0.86),
        Color.lerp(haloColor, liquidColors[colorIndex + 1], 0.55)!,
        liquidColors[colorIndex + 1].withValues(alpha: 0.98),
        Color.lerp(haloColor, liquidColors[colorIndex], 0.65)!,
        haloColor.withValues(alpha: 0.86),
      ],
      stops: const [0, 0.25, 0.52, 0.77, 1],
    ).createShader(ringRect);
    canvas.drawCircle(
      center,
      radius * 0.39,
      Paint()
        ..shader = ringShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(4, radius * 0.105)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(
      center,
      radius * 0.4,
      Paint()
        ..shader = ringShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(3.2, radius * 0.078),
    );
    canvas.drawCircle(
      center,
      radius * 0.24,
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );
  }

  @override
  bool shouldRepaint(covariant _MoodyOrbPainter oldDelegate) =>
      phase != oldDelegate.phase;
}
