// Qué hace: 0 · El anillo de energía del encabezado y su panel.
// Usado por: comun/componentes/encabezado.dart, comun/navegacion/flujos.dart
// Depende de: algoritmo/curva_de_energia.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   pantallas/energia/componentes/grafica_de_energia.dart, servicios/sonidos.dart
import '../../servicios/sonidos.dart';
import '../../pantallas/energia/componentes/grafica_de_energia.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../algoritmo/curva_de_energia.dart';
import '../../estado/controlador_de_la_app.dart' show EnergySpend;
import '../diseno/escala.dart';
import '../diseno/tema.dart';

/// La energía en el encabezado: un anillo que se llena con el color de la
/// escala, el rayo dentro y el número al lado. En modo Focus brilla en cian.
///
/// Al completar algo ([spend] cambia), primero el número crece y brilla,
/// luego baja hasta el valor nuevo y todo vuelve a su tamaño.
class EnergyRing extends StatefulWidget {
  const EnergyRing({
    super.key,
    required this.energy,
    required this.onTap,
    this.focus = false,
    this.spend,
    this.ringKey,
    this.onBand = false,
  });

  /// Sobre la franja de color: pista y número en blanco.
  final bool onBand;

  final double? energy;
  final bool focus;
  final VoidCallback onTap;
  final ValueListenable<EnergySpend?>? spend;

  /// Destino de la ficha de gasto que vuela al completar.
  final GlobalKey? ringKey;

  @override
  State<EnergyRing> createState() => _EnergyRingState();
}

class _EnergyRingState extends State<EnergyRing> with SingleTickerProviderStateMixin {
  /// 0–0.3 espera la ficha; 0.3–0.5 crece y brilla; 0.5–0.85 baja; 0.85–1 vuelve.
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  Timer? _sound;
  double? _from;
  int? _lastSpend;

  @override
  void initState() {
    super.initState();
    _lastSpend = widget.spend?.value?.id;
    widget.spend?.addListener(_onSpend);
  }

  @override
  void didUpdateWidget(EnergyRing old) {
    super.didUpdateWidget(old);
    if (old.spend != widget.spend) {
      old.spend?.removeListener(_onSpend);
      widget.spend?.addListener(_onSpend);
    }
  }

  void _onSpend() {
    final spend = widget.spend?.value;
    if (spend == null || spend.id == _lastSpend) return;
    _lastSpend = spend.id;
    // El valor de antes es el actual más lo que se acaba de gastar.
    final now = widget.energy ?? 0;
    _from = (now + spend.amount).clamp(0, 100).toDouble();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _anim.forward(from: 0);
    // El sonido baja con el número (del 50 al 85 % de la animación).
    _sound?.cancel();
    _sound = Timer(_anim.duration! * .5, () => unawaited(Sounds.play(AppSound.energyDown)));
  }

  @override
  void dispose() {
    widget.spend?.removeListener(_onSpend);
    _sound?.cancel();
    _anim.dispose();
    super.dispose();
  }

  static double _interval(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _anim.value;
        final animating = _anim.isAnimating && _from != null;
        final target = widget.energy;
        final drop = Curves.easeInOutCubic.transform(_interval(t, 0.5, 0.85));
        final shown = animating && target != null ? _from! + (target - _from!) * drop : target;
        final grow = Curves.easeOut.transform(_interval(t, 0.3, 0.5)) * (1 - Curves.easeIn.transform(_interval(t, 0.85, 1)));
        final scale = 1 + 0.22 * (animating ? grow : 0);
        final glow = animating ? grow : 0.0;
        final color = energyColor(shown);
        final value = shown == null ? '–' : '${shown.round()}';
        return Semantics(
          button: true,
          label: shown == null
              ? 'Energía: sin datos'
              : 'Energía ${EnergyCurve.levelWord(shown)}: ${shown.round()} %${widget.focus ? ', modo Focus' : ''}',
          child: Tooltip(
            message: 'Tu energía',
            child: InkWell(
              key: const ValueKey('energy-input'),
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.px(2), vertical: context.px(4)),
                child: Transform.scale(
                  scale: scale,
                  child: SizedBox.square(
                    key: widget.ringKey,
                    dimension: context.px(28),
                    child: CustomPaint(
                      painter: _RingPainter(
                        value: (shown ?? 0) / 100,
                        color: color,
                        track: widget.onBand ? Colors.white.withValues(alpha: .28) : moody.surfaceSunken,
                        focus: widget.focus,
                        glow: glow,
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          // En la franja productiva: un sol pequeño en la esquina.
                          if (widget.focus)
                            Positioned(
                              right: -context.px(3),
                              bottom: -context.px(3),
                              child: Container(
                                key: const ValueKey('energy-focus'),
                                width: context.px(13),
                                height: context.px(13),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6FF0FF), Color(0xFF1E9BFF)]),
                                  border: Border.all(color: Colors.white, width: 1.2),
                                ),
                                child: Icon(Icons.bolt_rounded, size: context.px(9), color: Colors.white),
                              ),
                            ),
                          Text(
                          value,
                          key: const ValueKey('header-energy-value'),
                          maxLines: 1,
                          style: AppText.pill.copyWith(
                            fontSize: context.px(10),
                            color: widget.onBand ? Colors.white : moody.textPrimary,
                            shadows: glow > 0 ? [Shadow(color: color.withValues(alpha: 0.8 * glow), blurRadius: 10)] : null,
                          ),
                        ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color, required this.track, required this.focus, required this.glow});

  final double value;
  final Color color;
  final Color track;
  final bool focus;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;
    if (focus || glow > 0) {
      final halo = focus ? AppColors.cyan : color;
      canvas.drawCircle(
        center,
        radius + 3,
        Paint()
          ..color = halo.withValues(alpha: 0.18 + 0.3 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 + 4 * glow),
      );
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = track,
    );
    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * value.clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = color,
      );
    }
    // En la franja productiva, un segundo aro de cian a azul.
    if (focus) {
      final rect = Rect.fromCircle(center: center, radius: radius + 3.2);
      canvas.drawCircle(
        center,
        radius + 3.2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..shader = const SweepGradient(colors: [Color(0xFF8CF6FF), Color(0xFF1E9BFF), Color(0x001E9BFF), Color(0xFF8CF6FF)], stops: [0, .4, .7, 1]).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.focus != focus || old.glow != glow || old.track != track;
}

/// Una ficha «⚡ Gasto …» que vuela desde [from] hasta el anillo de energía.
Future<void> flySpendTo(BuildContext context, {required String label, required Rect from, required GlobalKey target}) async {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final box = target.currentContext?.findRenderObject();
  if (overlay == null || box is! RenderBox || !box.attached) return;
  final to = box.localToGlobal(Offset.zero) & box.size;
  final done = Completer<void>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _FlyingSpend(
      label: label,
      from: from,
      to: to,
      onDone: () {
        entry.remove();
        done.complete();
      },
    ),
  );
  overlay.insert(entry);
  await done.future;
}

class _FlyingSpend extends StatefulWidget {
  const _FlyingSpend({required this.label, required this.from, required this.to, required this.onDone});

  final String label;
  final Rect from;
  final Rect to;
  final VoidCallback onDone;

  @override
  State<_FlyingSpend> createState() => _FlyingSpendState();
}

class _FlyingSpendState extends State<_FlyingSpend> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
    ..forward().whenCompleteOrCancel(widget.onDone);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOutCubic.transform(_controller.value);
          final start = widget.from.center;
          final end = widget.to.center;
          final control = Offset((start.dx + end.dx) / 2 + 60, (start.dy + end.dy) / 2);
          final p = Offset(
            (1 - t) * (1 - t) * start.dx + 2 * (1 - t) * t * control.dx + t * t * end.dx,
            (1 - t) * (1 - t) * start.dy + 2 * (1 - t) * t * control.dy + t * t * end.dy,
          );
          final scale = 1 - 0.6 * t;
          final opacity = t < 0.85 ? 1.0 : (1 - (t - 0.85) / 0.15).clamp(0.0, 1.0);
          return Stack(
            children: [
              Positioned(
                left: p.dx - 70,
                top: p.dy - 18,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 140,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: moody.surfaceRaised,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.amber.withValues(alpha: 0.7)),
                        boxShadow: [BoxShadow(color: AppColors.amber.withValues(alpha: 0.35), blurRadius: 14)],
                      ),
                      child: Text(widget.label, style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 13)),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
