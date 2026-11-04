// Qué hace: La esfera de MoodyDo: reacciona a la energía, el progreso, el análisis
//   y las confirmaciones.
// Usado por: screens/home_screen.dart, screens/onboarding_screen.dart,
//   screens/session_gate.dart, screens/welcome_screen.dart,
//   widgets/daily_check_in.dart, widgets/input_bar.dart,
//   widgets/moody_dialogs.dart, widgets/recommendation_panel.dart
// Depende de: motion/motion.dart, theme/app_theme.dart
// Notas: Usa un shader, con un pintor de respaldo si no carga.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../theme/app_theme.dart';

/// Esfera viva de MoodyDo.
///
/// Se renderiza con `shaders/orb.frag`: nebulosa animada, luz móvil,
/// especular, fresnel, halo, anillo y pedestal luminoso. Reacciona a:
/// - [energy] (0-1): matiz verde y brillo de la esfera;
/// - [progress] (0-1): intensidad del halo;
/// - [pulseToken]: cada cambio dispara un destello (completar una tarea,
///   aplicar una replanificación);
/// - toques: pulso breve y [onTap].
///
/// Los cambios de energía y progreso se interpolan para que las
/// transiciones sean continuas. Sin shaders se usa un pintor de respaldo
/// y, con el movimiento desactivado, un único fotograma estático.
class MoodyOrb extends StatefulWidget {
  const MoodyOrb({
    super.key,
    this.size = 150,
    this.energy,
    this.progress = 0,
    this.pulseToken = 0,
    this.onTap,
    this.thinking = false,
    this.semanticLabel = 'Esfera de MoodyDo',
  });

  final double size;
  final double? energy;
  final double progress;
  final int pulseToken;
  final VoidCallback? onTap;

  /// Planificando: giro más rápido, ondas y partículas más intensas. Cambia
  /// de forma interpolada para que entrar y salir del estado sea suave.
  final bool thinking;
  final String semanticLabel;

  @override
  State<MoodyOrb> createState() => _MoodyOrbState();
}

class _MoodyOrbState extends State<MoodyOrb> with TickerProviderStateMixin {
  static const _asset = 'shaders/orb.frag';
  late final AmbientClock _clock = AmbientClock(this);
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _levels = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _thinking = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    value: widget.thinking ? 1 : 0,
  );
  late final Listenable _repaint = Listenable.merge([_clock, _pulse, _levels, _thinking]);

  ui.FragmentShader? _shader;
  bool _loading = false;
  double _energyFrom = 0.6;
  double _energyTo = 0.6;
  double _progressFrom = 0;
  double _progressTo = 0;

  @override
  void initState() {
    super.initState();
    _energyFrom = _energyTo = widget.energy ?? 0.6;
    _progressFrom = _progressTo = widget.progress;
    _levels.value = 1;
  }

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
  void didUpdateWidget(MoodyOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    final energy = widget.energy ?? 0.6;
    if (energy != _energyTo || widget.progress != _progressTo) {
      _energyFrom = _currentEnergy;
      _progressFrom = _currentProgress;
      _energyTo = energy;
      _progressTo = widget.progress;
      _levels.forward(from: 0);
    }
    if (widget.pulseToken != oldWidget.pulseToken) _triggerPulse();
    if (widget.thinking != oldWidget.thinking) {
      widget.thinking ? _thinking.forward() : _thinking.reverse();
    }
  }

  double get _t => Curves.easeInOutCubic.transform(_levels.value);
  double get _currentEnergy => ui.lerpDouble(_energyFrom, _energyTo, _t)!;
  double get _currentProgress => ui.lerpDouble(_progressFrom, _progressTo, _t)!;
  double get _pulseValue {
    final v = _pulse.value;
    return v == 0 ? 0 : math.sin(v * math.pi) * (1 - v * 0.35);
  }

  void _triggerPulse() {
    if (!MotionScope.ambientOf(context)) return;
    _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _shader?.dispose();
    _clock.dispose();
    _pulse.dispose();
    _levels.dispose();
    _thinking.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.moody.isDark;
    final painter = _shader == null
        ? _FallbackOrbPainter(state: this, repaint: _repaint, dark: dark)
        : _ShaderOrbPainter(
            state: this,
            repaint: _repaint,
            shader: _shader!,
            dark: dark,
          );
    final orb = RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(painter: painter),
      ),
    );
    return Semantics(
      label: widget.semanticLabel,
      button: widget.onTap != null,
      child: widget.onTap == null
          ? orb
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _triggerPulse();
                widget.onTap!();
              },
              child: orb,
            ),
    );
  }
}

class _ShaderOrbPainter extends CustomPainter {
  _ShaderOrbPainter({
    required this.state,
    required Listenable repaint,
    required this.shader,
    required this.dark,
  }) : super(repaint: repaint);

  final _MoodyOrbState state;
  final ui.FragmentShader shader;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, state._clock.seconds)
      ..setFloat(3, state._currentEnergy)
      ..setFloat(4, state._currentProgress)
      ..setFloat(5, state._pulseValue)
      ..setFloat(6, dark ? 1 : 0)
      ..setFloat(7, Curves.easeInOut.transform(state._thinking.value));
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_ShaderOrbPainter old) =>
      old.shader != shader || old.dark != dark;
}

/// Respaldo sin shaders con la misma composición: halo, anillo, pedestal,
/// cuerpo con degradados y reflejos que giran lentamente.
class _FallbackOrbPainter extends CustomPainter {
  _FallbackOrbPainter({
    required this.state,
    required Listenable repaint,
    required this.dark,
  }) : super(repaint: repaint);

  final _MoodyOrbState state;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final t = state._clock.seconds;
    final pulse = state._pulseValue;
    final energy = state._currentEnergy;
    final center = size.center(Offset.zero);
    final half = size.shortestSide / 2;
    final r = half * (0.56 + 0.012 * (0.5 + 0.5 * math.sin(t * 0.6)) + 0.03 * pulse);

    final thinking = state._thinking.value;
    for (var k = 0; k < 3; k++) {
      final phase = (t * 0.55 + k / 3) % 1.0;
      canvas.drawCircle(
        center,
        r * (1.02 + 0.85 * phase),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = AppColors.cyan.withValues(alpha: 0.5 * (1 - phase) * thinking),
      );
    }
    for (var i = 0; i < 6; i++) {
      final angle = t * (0.35 + 0.07 * i) * (1 + 2 * thinking) + i * 1.047;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * r * 1.32,
        1.6,
        Paint()..color = AppColors.cyan.withValues(alpha: 0.35 + 0.65 * thinking),
      );
    }
    final haloR = r * 1.9;
    canvas.drawCircle(
      center,
      haloR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.cyan.withValues(alpha: (0.30 + 0.25 * pulse) * (dark ? 1 : 0.6)),
            AppColors.electricBlue.withValues(alpha: 0),
          ],
          stops: const [0.45, 1],
        ).createShader(Rect.fromCircle(center: center, radius: haloR)),
    );

    final pedestal = Rect.fromCenter(
      center: center.translate(0, r * 1.18),
      width: r * 2.6,
      height: r * 0.34,
    );
    canvas.drawOval(
      pedestal,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.cyan.withValues(alpha: 0.45),
            AppColors.cyan.withValues(alpha: 0),
          ],
        ).createShader(pedestal),
    );

    canvas.drawCircle(
      center,
      r * 1.32,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = AppColors.cyan.withValues(alpha: 0.18 + 0.1 * pulse),
    );

    final body = Rect.fromCircle(center: center, radius: r);
    final green = Color.lerp(AppColors.cyan, AppColors.leaf, energy)!;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(-0.35 + 0.1 * math.sin(t * 0.17), -0.4),
          radius: 1.05,
          colors: [
            const Color(0xFF9FE9FF),
            AppColors.electricBlue,
            const Color(0xFF0B2A78),
            const Color(0xFF061440),
          ],
          stops: const [0, 0.35, 0.78, 1],
        ).createShader(body),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * 0.15);
    canvas.drawCircle(
      Offset(r * 0.25, r * 0.3),
      r * 0.7,
      Paint()
        ..shader = RadialGradient(
          colors: [green.withValues(alpha: 0.55), green.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: Offset(r * 0.25, r * 0.3), radius: r * 0.7)),
    );
    canvas.restore();
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.transparent, AppColors.cyan.withValues(alpha: 0.55)],
          stops: const [0.72, 1],
        ).createShader(body),
    );
    canvas.drawCircle(
      center.translate(-r * 0.32, -r * 0.38),
      r * 0.16,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: 0.85), Colors.white.withValues(alpha: 0)],
        ).createShader(
          Rect.fromCircle(center: center.translate(-r * 0.32, -r * 0.38), radius: r * 0.16),
        ),
    );
  }

  @override
  bool shouldRepaint(_FallbackOrbPainter old) => old.dark != dark;
}
