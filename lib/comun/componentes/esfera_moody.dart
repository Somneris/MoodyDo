// Qué hace: 0 · La esfera de Moody (OR1–OR8): partículas alrededor de la hoja, en
//   reposo, escuchando, pensando, preguntando, alerta, listo, explicando y energía.
// Usado por: comun/componentes/sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/completar/pantallas/preguntas_de_moody.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/moody/componentes/titular.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart
// Depende de: comun/diseno/movimiento.dart
// Notas: Se detiene con «reducir movimiento».
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../diseno/movimiento.dart';

/// Cómo se comporta la esfera.
enum OrbMood { rest, listen, think, ask, alert, done, learn, energy }

/// Familias de color de la esfera.
enum OrbHue { blue, green, orange, purple, white }

class _OrbState {
  const _OrbState(this.speed, this.wave, this.glow, this.scale, this.hue, {this.pulse = false, this.breathe = false, this.jitter = false, this.burst = false});

  final double speed;
  final double wave;
  final double glow;
  final double scale;
  final OrbHue hue;
  final bool pulse;
  final bool breathe;
  final bool jitter;
  final bool burst;
}

const _states = {
  OrbMood.rest: _OrbState(.32, .05, .55, 1, OrbHue.blue),
  OrbMood.listen: _OrbState(.5, .05, .6, .92, OrbHue.green),
  OrbMood.think: _OrbState(1.6, .13, 1, 1.06, OrbHue.blue, pulse: true),
  OrbMood.ask: _OrbState(.5, .07, .7, 1, OrbHue.blue, breathe: true),
  OrbMood.alert: _OrbState(.75, .15, .8, 1, OrbHue.orange, jitter: true),
  OrbMood.done: _OrbState(.6, .08, 1, 1, OrbHue.green, burst: true),
  OrbMood.learn: _OrbState(.3, .04, .7, 1, OrbHue.purple),
  OrbMood.energy: _OrbState(.55, .07, .9, 1.05, OrbHue.green, breathe: true),
};

const _palettes = {
  OrbHue.blue: [Color(0xFFDCEBFF), Color(0xFF6EA8FF), Color(0xFF2F5BE0)],
  OrbHue.green: [Color(0xFFDBFFEF), Color(0xFF43E2A6), Color(0xFF0B8F5F)],
  OrbHue.orange: [Color(0xFFFFEACC), Color(0xFFFFAE4D), Color(0xFFD96500)],
  OrbHue.purple: [Color(0xFFEEE5FF), Color(0xFFB094FF), Color(0xFF6A3FE0)],
  OrbHue.white: [Color(0xFFFFFFFF), Color(0xFFDCE9FF), Color(0xFF9DB8EA)],
};

class _Point {
  const _Point(this.x, this.y, this.z, this.a, this.ring, this.size, {this.shell = false});

  final double x, y, z, a, size;
  final int ring;
  final bool shell;
}

/// Cuatro cintas de partículas inclinadas y una capa suelta alrededor.
final List<_Point> _points = () {
  var seed = 7;
  double rnd() => (seed = (seed * 16807) % 2147483647) / 2147483647;
  final points = <_Point>[];
  for (var j = 0; j < 4; j++) {
    final tx = .5 + j * .7, tz = j * 1.1;
    for (var i = 0; i < 46; i++) {
      final a = i / 46 * math.pi * 2, w = (rnd() - .5) * .16;
      var x = math.cos(a), y = math.sin(a), z = w;
      final y2 = y * math.cos(tx) - z * math.sin(tx), z2 = y * math.sin(tx) + z * math.cos(tx);
      y = y2;
      z = z2;
      final x3 = x * math.cos(tz) - y * math.sin(tz), y3 = x * math.sin(tz) + y * math.cos(tz);
      x = x3;
      y = y3;
      points.add(_Point(x, y, z, a, j, .6 + rnd() * .8));
    }
  }
  for (var i = 0; i < 60; i++) {
    final u = rnd() * 2 - 1, t = rnd() * math.pi * 2, r = math.sqrt(1 - u * u);
    points.add(_Point(r * math.cos(t), u, r * math.sin(t), t, 4, .4 + rnd() * .4, shell: true));
  }
  return points;
}();

/// La esfera de Moody.
///
/// [onBand] dibuja las partículas en blanco, para cuando va sobre la franja de
/// color del tema claro. [ink] la dibuja con colores profundos sobre blanco
/// (el icono de la app).
class MoodyOrb extends StatefulWidget {
  const MoodyOrb({super.key, this.mood = OrbMood.rest, this.size = 72, this.hue, this.onBand = false, this.ink = false});

  final OrbMood mood;
  final double size;
  final OrbHue? hue;
  final bool onBand;
  final bool ink;

  @override
  State<MoodyOrb> createState() => _MoodyOrbState();
}

class _MoodyOrbState extends State<MoodyOrb> with SingleTickerProviderStateMixin {
  late final AmbientClock _clock = AmbientClock(this, frameInterval: const Duration(milliseconds: 33));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.setRunning(MotionScope.ambientOf(context));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: OrbPainter(clock: _clock, mood: widget.mood, hue: widget.hue, onBand: widget.onBand, ink: widget.ink),
        ),
      ),
    ),
  );
}

class OrbPainter extends CustomPainter {
  OrbPainter({required this.clock, required this.mood, this.hue, this.onBand = false, this.ink = false}) : super(repaint: clock);

  final AmbientClock clock;
  final OrbMood mood;
  final OrbHue? hue;
  final bool onBand;
  final bool ink;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.seconds + 1.2;
    final st = _states[mood]!;
    final pal = _palettes[hue ?? st.hue]!;
    final List<Color> col = ink
        ? const [Color(0xFF1E55E0), Color(0xFF4C8DFF), Color(0xFFA9C3F5)]
        : onBand
        ? [Colors.white, pal[0], pal[1]]
        : pal;
    final w = size.width;
    var sc = st.scale;
    if (st.breathe) sc *= 1 + .05 * math.sin(t * 2.2);
    if (st.burst) sc *= 1 + .14 * math.pow(math.max(0, math.sin(t * 1.6)), 3);
    if (st.pulse) sc *= 1 + .03 * math.sin(t * 6);
    final r = w * .34 * sc;
    final c = size.center(Offset.zero);
    final glow = st.glow * (st.pulse ? .85 + .15 * math.sin(t * 6) : 1);

    // Halo.
    canvas.drawCircle(
      c,
      r * 1.45,
      Paint()
        ..shader = RadialGradient(
          colors: [pal[1].withValues(alpha: .45 * glow), pal[1].withValues(alpha: 0)],
          stops: const [.14, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.45)),
    );

    // Proyección de cada partícula.
    final out = <(Offset, double, double, bool)>[];
    for (final p in _points) {
      final wv = 1 + st.wave * math.sin(3 * p.a + t * 1.7 + p.ring) + (st.jitter ? .05 * math.sin(p.a * 9 + t * 9) : 0);
      var x = p.x * wv, y = p.y * wv, z = p.z * wv;
      final ry = t * st.speed * (1 + p.ring * .18) + p.ring;
      final x2 = x * math.cos(ry) + z * math.sin(ry), z2 = -x * math.sin(ry) + z * math.cos(ry);
      x = x2;
      z = z2;
      const tl = .42;
      final y3 = y * math.cos(tl) - z * math.sin(tl), z3 = y * math.sin(tl) + z * math.cos(tl);
      y = y3;
      z = z3;
      final f = 2.8 / (2.8 - z);
      out.add((Offset(c.dx + x * r * f, c.dy + y * r * f), z, p.size, p.shell));
    }
    final blend = ink ? BlendMode.srcOver : BlendMode.plus;
    // En nueve tandas por lado (color × tamaño) en lugar de 244 círculos.
    void dots(bool front) {
      final groups = <(int, int), List<Offset>>{};
      final radii = <(int, int), double>{};
      final alphas = <(int, int), double>{};
      for (final (o, z, s, shell) in out) {
        if ((z >= 0) != front) continue;
        final d = (z + 1) / 2;
        final rad = math.max(.6, (w / 150) * (.7 + 1.5 * d) * s);
        final c = d > .6 ? 0 : d > .3 ? 1 : 2;
        final key = (c, (rad / (w / 150) * 2).round());
        groups.putIfAbsent(key, () => []).add(o);
        radii[key] = math.max(radii[key] ?? 0, rad);
        alphas[key] = math.max(alphas[key] ?? 0, ((shell ? .35 : .5) + .5 * d).clamp(0.0, 1.0));
      }
      for (final MapEntry(:key, :value) in groups.entries) {
        canvas.drawPoints(
          ui.PointMode.points,
          value,
          Paint()
            ..blendMode = blend
            ..strokeCap = StrokeCap.round
            ..strokeWidth = radii[key]! * 2
            ..color = col[key.$1].withValues(alpha: alphas[key]!),
        );
      }
    }

    dots(false);
    canvas.save();
    canvas.translate(c.dx, c.dy + math.sin(t * 1.3) * r * .06);
    canvas.rotate(-.35 + math.sin(t * .9) * .07);
    _leaf(canvas, r * .46, t);
    canvas.restore();
    dots(true);
  }

  void _leaf(Canvas canvas, double l, double t) {
    final path = Path()
      ..moveTo(0, l)
      ..cubicTo(l * .95, l * .45, l * .85, -l * .55, l * .12, -l * 1.02)
      ..cubicTo(-l * .55, -l * .7, -l * .95, l * .2, 0, l);
    final bounds = Rect.fromLTRB(-l * .6, -l, l * .6, l);
    // El brillo de la hoja, sin desenfoque (costaba en cada cuadro).
    canvas.drawCircle(
      Offset.zero,
      l * 1.55,
      Paint()
        ..shader = RadialGradient(
          colors: [(onBand || ink ? Colors.white : const Color(0xFF50FFB4)).withValues(alpha: .5), (onBand || ink ? Colors.white : const Color(0xFF50FFB4)).withValues(alpha: 0)],
          stops: const [.3, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: l * 1.55)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD8FFE9), Color(0xFF38D594), Color(0xFF0A7A50)],
          stops: [0, .45, 1],
        ).createShader(bounds),
    );
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: .6)
      ..strokeWidth = math.max(.8, l * .06);
    canvas.drawPath(Path()
      ..moveTo(0, l * .95)
      ..quadraticBezierTo(l * .2, 0, l * .1, -l * .9), vein);
    vein.strokeWidth = math.max(.5, l * .035);
    for (final (y0, dx, y1) in const [(.45, .55, .25), (.1, .45, -.3), (-.25, .3, -.65)]) {
      canvas.drawPath(Path()
        ..moveTo(l * .13, l * y0)
        ..quadraticBezierTo(l * (.13 + dx * .6), l * (y0 - .1), l * (.13 + dx), l * y1), vein);
      canvas.drawPath(Path()
        ..moveTo(l * .1, l * y0)
        ..quadraticBezierTo(l * (.1 - dx * .6), l * (y0 - .1), l * (.1 - dx * .9), l * (y1 + .05)), vein);
    }
    canvas.drawPath(
      Path()
        ..moveTo(0, l * .95)
        ..quadraticBezierTo(-l * .05, l * 1.2, -l * .22, l * 1.32),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(.9, l * .07)
        ..color = const Color(0xE60A5A3C),
    );
    // La luz que recorre la hoja.
    final ang = t * 1.4;
    final h = Offset(math.cos(ang) * l * .55, math.sin(ang) * l * .8);
    canvas.drawCircle(
      h,
      l * .9,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: .55), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: h, radius: l * .9)),
    );
  }

  @override
  bool shouldRepaint(OrbPainter old) => old.mood != mood || old.hue != hue || old.onBand != onBand || old.ink != ink;
}
