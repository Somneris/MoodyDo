// Qué hace: 10b · Los dibujos animados de cada sección y la introducción que se
//   reproduce sola.
// Usado por: pantallas/como_funciona/pantallas/como_funciona_moody.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/movimiento.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/movimiento.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// Un reloj de 0 a 1 que se repite; quieto al final si no hay animaciones.
class LoopTime extends StatefulWidget {
  const LoopTime({super.key, required this.builder, this.seconds = 6});

  final Widget Function(BuildContext context, double t) builder;
  final double seconds;

  @override
  State<LoopTime> createState() => _LoopTimeState();
}

class _LoopTimeState extends State<LoopTime> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: Duration(milliseconds: (widget.seconds * 1000).round()), value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _controller, builder: (context, _) => widget.builder(context, _controller.value));
}

double _phase(double t, double from, double to) => Curves.easeOutCubic.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

/// Un paso del camino: su icono, su frase y su color.
typedef FlowStep = (IconData, String, Color);

/// El camino de una decisión: los pasos se encienden uno por uno y una luz
/// baja por la línea.
class FlowDrawing extends StatelessWidget {
  const FlowDrawing({super.key, required this.steps});

  final List<FlowStep> steps;

  @override
  Widget build(BuildContext context) => LoopTime(
    seconds: 1.5 * steps.length + 1.5,
    builder: (context, t) {
      final moody = context.moody;
      final slot = .82 / steps.length;
      return Column(
        children: [
          for (final (i, (icon, text, color)) in steps.indexed) ...[
            if (i > 0)
              SizedBox(
                height: context.px(14),
                width: 3,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: _phase(t, slot * i - slot * .4, slot * i),
                    child: DecoratedBox(decoration: BoxDecoration(color: color.withValues(alpha: .7), borderRadius: BorderRadius.circular(3))),
                  ),
                ),
              ),
            () {
              final on = _phase(t, slot * i, slot * i + slot * .5);
              return Opacity(
                opacity: .3 + .7 * on,
                child: Transform.scale(
                  scale: .96 + .04 * on,
                  child: Container(
                    padding: context.pad(10, 8, 10, 8),
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(color.withValues(alpha: .13 * on), MoodySurface.card(context)),
                      borderRadius: BorderRadius.circular(context.px(14)),
                      border: Border.all(color: color.withValues(alpha: .15 + .45 * on)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: context.px(26),
                          height: context.px(26),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .18)),
                          child: Icon(icon, size: context.px(14), color: color),
                        ),
                        SizedBox(width: context.px(9)),
                        Expanded(
                          child: Text(text, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11))),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }(),
          ],
        ],
      );
    },
  );
}

/// Barras que crecen hasta su valor; la mayor brilla. Sirve para comparar
/// huecos y para los pilares.
class BarsDrawing extends StatelessWidget {
  const BarsDrawing({super.key, required this.bars, this.max = 10, this.decimals = 1});

  /// (nombre, valor, color)
  final List<(String, double, Color)> bars;
  final double max;
  final int decimals;

  @override
  Widget build(BuildContext context) => LoopTime(
    builder: (context, t) {
      final moody = context.moody;
      final best = bars.map((b) => b.$2).reduce(math.max);
      return Column(
        children: [
          for (final (i, (name, value, color)) in bars.indexed)
            () {
              final grow = _phase(t, .08 * i, .08 * i + .3);
              final win = value == best ? _phase(t, .6, .75) : 0.0;
              return Padding(
                padding: EdgeInsets.symmetric(vertical: context.px(3)),
                child: Row(
                  children: [
                    SizedBox(
                      width: context.px(86),
                      child: Text(name, maxLines: 2, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.5), height: 1.15)),
                    ),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          Container(
                            height: context.px(10),
                            decoration: BoxDecoration(color: moody.textPrimary.withValues(alpha: .07), borderRadius: BorderRadius.circular(99)),
                          ),
                          FractionallySizedBox(
                            widthFactor: (value / max * grow).clamp(.02, 1.0),
                            child: Container(
                              height: context.px(10),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(99),
                                boxShadow: win == 0 ? null : [BoxShadow(color: color.withValues(alpha: .6 * win), blurRadius: 12)],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: context.px(32),
                      child: Text(
                        (value * grow).toStringAsFixed(decimals).replaceAll('.', ','),
                        textAlign: TextAlign.right,
                        style: AppText.pill.copyWith(color: win > 0 ? color : moody.textSecondary, fontSize: context.px(10.5)),
                      ),
                    ),
                  ],
                ),
              );
            }(),
        ],
      );
    },
  );
}

/// La energía del día bajando; más despacio en la franja productiva.
class EnergyDrawing extends StatelessWidget {
  const EnergyDrawing({super.key});

  @override
  Widget build(BuildContext context) => LoopTime(
    seconds: 5,
    builder: (context, t) => SizedBox(
      height: context.px(96),
      width: double.infinity,
      child: CustomPaint(painter: _EnergyPainter(t, context.moody.textMuted, AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: context.px(8.5)))),
    ),
  );
}

class _EnergyPainter extends CustomPainter {
  _EnergyPainter(this.t, this.ink, this.style);

  final double t;
  final Color ink;
  final TextStyle style;

  static double _energy(double x) => x < .3 ? 1 - x * 1.1 : (x < .55 ? .67 - (x - .3) * .5 : .545 - (x - .55) * 1.1);

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - 16;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(size.width * .3, 0, size.width * .55, h), const Radius.circular(8)), Paint()..color = AppColors.cyan.withValues(alpha: .16));
    void write(String text, double x) {
      final p = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      p.paint(canvas, Offset((x - p.width / 2).clamp(0, size.width - p.width), h + 3));
    }

    write('despiertas', 0);
    write('tu franja', size.width * .425);
    write('duermes', size.width);
    final end = Curves.easeInOut.transform((t / .8).clamp(0.0, 1.0));
    final path = Path();
    for (var i = 0; i <= 60; i++) {
      final x = i / 60 * end;
      final p = Offset(x * size.width, h * (1 - _energy(x)));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(colors: [AppColors.electricBlue, AppColors.leaf, Color(0xFFC9752E), AppColors.red]).createShader(Offset.zero & size),
    );
    final head = Offset(end * size.width, h * (1 - _energy(end)));
    canvas.drawCircle(head, 9, Paint()..color = AppColors.leaf.withValues(alpha: .25));
    canvas.drawCircle(head, 5, Paint()..color = AppColors.leaf);
  }

  @override
  bool shouldRepaint(_EnergyPainter old) => old.t != t || old.ink != ink;
}

/// Dos cosas a la misma hora: chocan, y una pasa a otro hueco.
class CrossingDrawing extends StatelessWidget {
  const CrossingDrawing({super.key});

  @override
  Widget build(BuildContext context) => LoopTime(
    builder: (context, t) {
      final moody = context.moody;
      final hit = _phase(t, .1, .28);
      final move = _phase(t, .5, .72);
      Widget block(String text, Color color) => Container(
        height: context.px(26),
        padding: EdgeInsets.symmetric(horizontal: context.px(8)),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: Color.alphaBlend(color.withValues(alpha: .2), MoodySurface.card(context)),
          borderRadius: BorderRadius.circular(context.px(9)),
          border: Border.all(color: color, width: 1.4),
        ),
        child: Text(text, maxLines: 1, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
      );
      return LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return SizedBox(
            height: context.px(70),
            child: Stack(
              children: [
                Positioned(left: 0, right: 0, top: context.px(34), child: Container(height: 1, color: moody.stroke)),
                Positioned(left: w * .12, width: w * .4, top: context.px(4), child: block('Clase · fija', AppColors.electricBlue)),
                Positioned(
                  left: w * (.28 + .34 * move),
                  width: w * .36,
                  top: context.px(80 - 40 * hit),
                  child: block('Estudiar', hit > .9 && move < .1 ? const Color(0xFFEE8516) : AppColors.leaf),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// El anillo de calidad llenándose, con su palabra.
class RingDrawing extends StatelessWidget {
  const RingDrawing({super.key});

  @override
  Widget build(BuildContext context) => LoopTime(
    seconds: 5,
    builder: (context, t) {
      final value = .86 * _phase(t, 0, .55);
      final (word, color) = value >= .85
          ? ('Muy bien', AppColors.leaf)
          : value >= .7
          ? ('Bien', AppColors.electricBlue)
          : value >= .55
          ? ('Mejorable', const Color(0xFFD29A0E))
          : value >= .4
          ? ('Regular', const Color(0xFFEE8516))
          : ('No muy bien', const Color(0xFFDC5656));
      return Center(
        child: SizedBox.square(
          dimension: context.px(96),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(value: value, strokeWidth: context.px(8), strokeCap: StrokeCap.round, color: color, backgroundColor: context.moody.textPrimary.withValues(alpha: .08)),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${(value * 100).round()} %', style: AppText.headline.copyWith(color: color, fontSize: context.px(17), fontWeight: FontWeight.w900)),
                  Text(word, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(9))),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Aparece subiendo un poco, en orden.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.order, required this.child});

  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.duration(context, Duration(milliseconds: 420 + 130 * order)),
    curve: Interval((130 * order) / (420 + 130 * order), 1, curve: Curves.easeOutCubic),
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
    ),
    child: child,
  );
}
