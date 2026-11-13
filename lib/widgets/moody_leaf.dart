// Qué hace: La hoja viva de MoodyDo: cambia de aura según el estado (azul, verde,
//   naranja, rojo), gira sus aros mientras planifica y puede transformarse en el
//   icono de lo que dice.
// Usado por: screens/home_screen.dart, screens/onboarding_screen.dart,
//   screens/profile_screen.dart, screens/session_gate.dart,
//   screens/tutorial_screen.dart, screens/welcome_screen.dart,
//   widgets/completion_dialog.dart, widgets/daily_check_in.dart,
//   widgets/moody_dialogs.dart, widgets/plan_conversation.dart
// Depende de: motion/motion.dart, theme/app_theme.dart
// Notas: Solo trazos y degradados, sin shaders ni desenfoque, para verse igual en
//   cualquier GPU.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../theme/app_theme.dart';

/// Estado que transmite la hoja con el color de su aura.
enum LeafMood {
  /// Situación normal: azul.
  calm,

  /// Algo positivo: verde.
  good,

  /// Conviene prestar atención: naranja.
  warning,

  /// Situación desfavorable: rojo.
  bad;

  Color get color => switch (this) {
    LeafMood.calm => AppColors.electricBlue,
    LeafMood.good => AppColors.leaf,
    LeafMood.warning => AppColors.amber,
    LeafMood.bad => AppColors.red,
  };
}

/// La hoja viva de MoodyDo, rodeada de aros decorativos.
///
/// Se dibuja solo con trazos y degradados, sin shaders ni filtros de
/// desenfoque, para que se vea igual en cualquier GPU. Reacciona a:
/// - [mood]: color del aura (azul, verde, naranja o rojo);
/// - [energy] (0-1): intensidad del brillo;
/// - [progress] (0-1): arco de avance alrededor de la hoja;
/// - [thinking]: los aros giran más rápido mientras planifica;
/// - [pulseToken]: cada cambio dispara un destello.
///
/// Con el movimiento desactivado se dibuja un único fotograma estático.
/// Gesto de la hoja: una burbuja pequeña con un icono que dice qué está
/// haciendo o cómo ve la situación.
enum LeafExpression {
  thinking(Icons.more_horiz_rounded, AppColors.electricBlue),
  happy(Icons.check_rounded, AppColors.leafDeep),
  question(Icons.question_mark_rounded, AppColors.electricBlue),
  worried(Icons.priority_high_rounded, AppColors.amber),
  sad(Icons.sentiment_dissatisfied_rounded, AppColors.red);

  const LeafExpression(this.icon, this.color);

  final IconData icon;
  final Color color;
}

class MoodyLeaf extends StatefulWidget {
  const MoodyLeaf({
    super.key,
    this.size = 150,
    this.mood = LeafMood.calm,
    this.energy,
    this.progress,
    this.pulseToken = 0,
    this.onTap,
    this.thinking = false,
    this.ambient = false,
    this.expression,
    this.morph,
    this.rings = true,
    this.semanticLabel = 'Hoja de MoodyDo',
  });

  /// La hoja se transforma en este icono (mientras habla en un globo) y
  /// vuelve a ser hoja cuando es `null`.
  final LeafExpression? morph;

  /// Los aros finos que giran alrededor. El Home los reemplaza por luces.
  final bool rings;

  /// Icono que acompaña a la hoja; `null` sin burbuja.
  final LeafExpression? expression;

  /// Partículas que flotan alrededor y balanceo de viento más marcado. Se usa
  /// en el Home, donde la hoja «está viva».
  final bool ambient;

  final double size;
  final LeafMood mood;
  final double? energy;

  /// `null`: no se dibuja el arco de avance.
  final double? progress;
  final int pulseToken;
  final VoidCallback? onTap;
  final bool thinking;
  final String semanticLabel;

  @override
  State<MoodyLeaf> createState() => _MoodyLeafState();
}

class _MoodyLeafState extends State<MoodyLeaf> with TickerProviderStateMixin {
  late final AmbientClock _clock = AmbientClock(this);
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _thinking = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
    value: widget.thinking ? 1 : 0,
  );
  late final AnimationController _blend = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  late final AnimationController _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.morph == null ? 0 : 1,
  );
  late LeafExpression? _morphShown = widget.morph;
  late final Listenable _repaint = Listenable.merge([_clock, _pulse, _thinking, _blend, _morph]);

  late Color _colorFrom = widget.mood.color;
  late Color _colorTo = widget.mood.color;
  late double _progressFrom = widget.progress ?? 0;
  late double _progressTo = widget.progress ?? 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.setRunning(MotionScope.ambientOf(context));
  }

  @override
  void didUpdateWidget(MoodyLeaf old) {
    super.didUpdateWidget(old);
    if (widget.mood != old.mood || widget.progress != old.progress) {
      _colorFrom = _color;
      _progressFrom = _progress;
      _colorTo = widget.mood.color;
      _progressTo = widget.progress ?? 0;
      _blend.forward(from: 0);
    }
    if (widget.pulseToken != old.pulseToken && MotionScope.ambientOf(context)) {
      _pulse.forward(from: 0);
    }
    if (widget.thinking != old.thinking) {
      widget.thinking ? _thinking.forward() : _thinking.reverse();
    }
    if (widget.morph != old.morph) {
      if (widget.morph != null) {
        _morphShown = widget.morph;
        if (MediaQuery.disableAnimationsOf(context)) {
          _morph.value = 1;
        } else {
          _morph.forward();
        }
      } else if (MediaQuery.disableAnimationsOf(context)) {
        _morph.value = 0;
      } else {
        _morph.reverse();
      }
    }
  }

  double get _t => Curves.easeInOutCubic.transform(_blend.value);
  Color get _color => Color.lerp(_colorFrom, _colorTo, _t)!;
  double get _progress => ui.lerpDouble(_progressFrom, _progressTo, _t)!;
  double get _pulseValue => _pulse.value == 0 ? 0 : math.sin(_pulse.value * math.pi);

  @override
  void dispose() {
    _clock.dispose();
    _pulse.dispose();
    _thinking.dispose();
    _blend.dispose();
    _morph.dispose();
    super.dispose();
  }

  void _tap() {
    if (MotionScope.ambientOf(context)) _pulse.forward(from: 0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final leaf = RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _LeafScenePainter(
            state: this,
            repaint: _repaint,
            dark: context.moody.isDark,
            showProgress: widget.progress != null,
            ambient: widget.ambient,
            rings: widget.rings,
            energy: (widget.energy ?? 0.6).clamp(0.0, 1.0),
          ),
        ),
      ),
    );
    // El icono en que se transforma: crece mientras la hoja se encoge.
    final morphed = AnimatedBuilder(
      animation: _morph,
      builder: (context, _) {
        final shown = _morphShown;
        final v = Curves.easeOutBack.transform(_morph.value.clamp(0.0, 1.0));
        if (shown == null || _morph.value == 0) return leaf;
        final iconBox = widget.size * 0.5;
        return Stack(
          alignment: Alignment.center,
          children: [
            leaf,
            Opacity(
              opacity: _morph.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.4 + 0.6 * v,
                child: Container(
                  key: ValueKey('leaf-morph-${shown.name}'),
                  width: iconBox,
                  height: iconBox,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: context.moody.surface,
                    border: Border.all(color: shown.color.withValues(alpha: 0.55), width: 2),
                    boxShadow: [BoxShadow(color: shown.color.withValues(alpha: 0.35), blurRadius: 18)],
                  ),
                  child: Icon(shown.icon, size: iconBox * 0.58, color: shown.color),
                ),
              ),
            ),
          ],
        );
      },
    );
    final bubble = widget.size * 0.3;
    final expression = widget.expression;
    final withExpression = Stack(
      clipBehavior: Clip.none,
      children: [
        morphed,
        Positioned(
          right: widget.size * 0.04,
          bottom: widget.size * 0.06,
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
              child: child,
            ),
            child: expression == null
                ? const SizedBox.shrink(key: ValueKey('no-expression'))
                : Container(
                    key: ValueKey('leaf-expression-${expression.name}'),
                    width: bubble.clamp(16.0, 34.0),
                    height: bubble.clamp(16.0, 34.0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.moody.surface,
                      border: Border.all(color: expression.color.withValues(alpha: 0.5), width: 1.4),
                      boxShadow: [BoxShadow(color: expression.color.withValues(alpha: 0.25), blurRadius: 8)],
                    ),
                    child: Icon(expression.icon, size: (bubble * 0.6).clamp(10.0, 20.0), color: expression.color),
                  ),
          ),
        ),
      ],
    );
    return Semantics(
      label: widget.semanticLabel,
      button: widget.onTap != null,
      child: widget.onTap == null ? withExpression : GestureDetector(onTap: _tap, child: withExpression),
    );
  }
}

class _LeafScenePainter extends CustomPainter {
  _LeafScenePainter({
    required this.state,
    required Listenable repaint,
    required this.dark,
    required this.showProgress,
    required this.ambient,
    required this.rings,
    required this.energy,
  }) : super(repaint: repaint);

  final _MoodyLeafState state;
  final bool dark;
  final bool showProgress;
  final bool ambient;
  final bool rings;
  final double energy;

  /// Partículas fijas por índice: ángulo inicial, distancia, velocidad y
  /// tamaño. Sin aleatoriedad, para que sean estables entre cuadros.
  static const _particles = 14;
  static double _seed(int i, int k) {
    final x = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = state._clock.seconds;
    final thinking = state._thinking.value;
    final pulse = state._pulseValue;
    final color = state._color;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    // Aura: degradado radial que respira. Sin desenfoque para evitar
    // artefactos en GPUs con poca precisión.
    final breath = 0.5 + 0.5 * math.sin(t * 1.4);
    final auraAlpha = (0.20 + 0.12 * energy + 0.08 * breath + 0.18 * pulse).clamp(0.0, 0.6);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: auraAlpha),
            color.withValues(alpha: auraAlpha * 0.35),
            color.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Aros decorativos: dos arcos finos que giran en sentidos opuestos.
    final speed = 0.25 + 1.6 * thinking;
    void ring(double r, double width, double alpha, double rotation, double sweep) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = color.withValues(alpha: alpha);
      final rect = Rect.fromCircle(center: center, radius: r);
      for (var i = 0; i < 3; i++) {
        canvas.drawArc(rect, rotation + i * 2 * math.pi / 3, sweep, false, paint);
      }
    }

    final ringWidth = math.max(1.2, radius * 0.025);
    if (rings) {
      ring(radius * 0.86, ringWidth, dark ? 0.55 : 0.45, t * speed, 1.5);
      ring(radius * 0.74, ringWidth, dark ? 0.35 : 0.28, -t * speed * 1.3 + 1, 1.1);
    }

    // Arco de avance del día.
    if (showProgress) {
      final rect = Rect.fromCircle(center: center, radius: radius * 0.97);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth * 1.4
          ..color = color.withValues(alpha: 0.12),
      );
      final value = state._progress.clamp(0.0, 1.0);
      if (value > 0) {
        canvas.drawArc(
          rect,
          -math.pi / 2,
          2 * math.pi * value,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = ringWidth * 1.6
            ..color = color.withValues(alpha: 0.85),
        );
      }
    }

    // Partículas que flotan alrededor: suben despacio, se desvanecen y
    // vuelven a aparecer, como polen alrededor de la hoja.
    if (ambient) {
      for (var i = 0; i < _particles; i++) {
        final speed = 0.05 + 0.07 * _seed(i, 1);
        final phase = (t * speed + _seed(i, 2)) % 1.0;
        final angle = _seed(i, 3) * 2 * math.pi + t * 0.12 * (i.isEven ? 1 : -1);
        final distance = radius * (0.42 + 0.5 * _seed(i, 4));
        final rise = radius * 0.35 * phase;
        final sway = math.sin(t * (0.8 + _seed(i, 5)) + i) * radius * 0.05;
        final position = center + Offset(math.cos(angle) * distance + sway, math.sin(angle) * distance * 0.8 - rise);
        final fade = math.sin(phase * math.pi);
        final dot = radius * (0.012 + 0.022 * _seed(i, 6));
        canvas.drawCircle(position, dot * 2.2, Paint()..color = color.withValues(alpha: 0.10 * fade));
        canvas.drawCircle(
          position,
          dot,
          Paint()..color = Color.lerp(color, Colors.white, 0.35)!.withValues(alpha: (dark ? 0.75 : 0.6) * fade),
        );
      }
    }

    // Partículas que orbitan mientras planifica.
    if (thinking > 0.01) {
      for (var i = 0; i < 5; i++) {
        final angle = t * 2.2 + i * 2 * math.pi / 5;
        final r = radius * (0.62 + 0.05 * math.sin(t * 3 + i));
        canvas.drawCircle(
          center + Offset(math.cos(angle), math.sin(angle)) * r,
          radius * 0.025 * (1 + i % 2),
          Paint()..color = color.withValues(alpha: 0.7 * thinking),
        );
      }
    }

    // La hoja: se mece y late.
    final morph = state._morph.value.clamp(0.0, 1.0);
    if (morph >= 1) return;
    final leafSize = radius * 1.05 * (1 + 0.05 * pulse + 0.015 * breath) * (1 - morph);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    // Viento: dos ondas lentas sumadas, con alguna ráfaga suave.
    final gust = ambient ? 0.05 * math.pow(math.sin(t * 0.23), 8) * math.sin(t * 3.1) : 0.0;
    final wind = 0.07 * math.sin(t * 0.9) + (ambient ? 0.035 * math.sin(t * 1.7 + 1.3) : 0) + gust;
    canvas.rotate(math.pi / 5 + wind + 0.25 * thinking * math.sin(t * 2.4));
    final w = leafSize;
    final h = leafSize;
    canvas.translate(-w / 2, -h / 2);
    final leaf = Path()
      ..moveTo(w * 0.5, h * 0.04)
      ..cubicTo(w * 0.88, h * 0.22, w * 0.9, h * 0.66, w * 0.5, h * 0.92)
      ..cubicTo(w * 0.1, h * 0.66, w * 0.12, h * 0.22, w * 0.5, h * 0.04)
      ..close();
    final bounds = Offset.zero & Size(w, h);
    // Tallo corto que sale de la base.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.5, h * 0.9)
        ..quadraticBezierTo(w * 0.49, h * 0.98, w * 0.44, h * 1.04),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.2, w * 0.035)
        ..color = AppColors.leafDeep,
    );
    canvas.drawPath(
      leaf.shift(Offset(0, h * 0.03)),
      Paint()..color = Colors.black.withValues(alpha: dark ? 0.25 : 0.10),
    );
    canvas.drawPath(
      leaf,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color.lerp(AppColors.leaf, Colors.white, 0.25 + 0.1 * energy)!,
            AppColors.leaf,
            AppColors.leafDeep,
          ],
        ).createShader(bounds),
    );
    // Brillo suave sobre la mitad de la hoja.
    canvas.save();
    canvas.clipPath(leaf);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w * 0.5, h),
      Paint()..color = Colors.white.withValues(alpha: 0.10 + 0.08 * breath),
    );
    canvas.restore();
    final vein = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1, w * 0.03);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.5, h * 0.14)
        ..quadraticBezierTo(w * 0.52, h * 0.5, w * 0.5, h * 0.86),
      vein,
    );
    final side = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(0.8, w * 0.02);
    // Nervaduras laterales curvas, más cortas hacia la punta.
    for (final (y, reach) in const [(0.28, 0.12), (0.4, 0.17), (0.53, 0.19), (0.66, 0.17), (0.77, 0.12)]) {
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * (y + 0.05))
          ..quadraticBezierTo(w * (0.5 - reach * 0.5), h * (y + 0.01), w * (0.5 - reach), h * (y - 0.05)),
        side,
      );
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * (y + 0.07))
          ..quadraticBezierTo(w * (0.5 + reach * 0.5), h * (y + 0.03), w * (0.5 + reach), h * (y - 0.03)),
        side,
      );
    }
    // Borde con un brillo fino del lado de la luz.
    canvas.drawPath(
      leaf,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, w * 0.015)
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)],
        ).createShader(bounds),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LeafScenePainter old) =>
      old.dark != dark || old.showProgress != showProgress || old.energy != energy || old.ambient != ambient || old.rings != rings;
}
