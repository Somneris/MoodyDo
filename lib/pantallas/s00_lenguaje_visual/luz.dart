// Qué hace: 0 · La luz (VS4): la franja de color de arriba (en oscuro, un
//   resplandor) y la luz que sube desde abajo con el color del tipo.
// Usado por: pantallas/flujos.dart, pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart, pantallas/s01_reposo/reposo.dart,
//   pantallas/s03_planificar/conversacion.dart,
//   pantallas/s03_planificar/por_que.dart, pantallas/s06_marcar/energia.dart,
//   pantallas/s06_marcar/preguntas.dart, pantallas/s08_listas/listas.dart,
//   pantallas/s08_listas/notas.dart, pantallas/s08_listas/piezas.dart,
//   pantallas/s09_progreso/indicadores.dart, pantallas/s09_progreso/modulos.dart,
//   pantallas/s10_cuenta/bienvenida.dart,
//   pantallas/s10_cuenta/como_funciona_moody.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/eliminar_cuenta.dart, pantallas/s10_cuenta/tutorial.dart
// Depende de: pantallas/s00_lenguaje_visual/tema.dart
import 'package:flutter/material.dart';

import 'tema.dart';

/// Colores de la luz según lo que pasa.
enum StageTone { blue, green, orange, purple, white }

extension StageToneColor on StageTone {
  Color colorFor(bool dark) => switch (this) {
    StageTone.green => dark ? const Color(0xFF14B07A) : const Color(0xFF12A872),
    StageTone.blue => dark ? const Color(0xFF2F6BFF) : const Color(0xFF2D7CFF),
    StageTone.orange => dark ? const Color(0xFFE0760C) : const Color(0xFFEE8516),
    StageTone.purple => dark ? const Color(0xFF7A55E8) : const Color(0xFF8660EE),
    StageTone.white => dark ? const Color(0xFF5F7FB8) : const Color(0xFFBFD3F2),
  };
}

/// Fondo con la franja de arriba y la luz de abajo.
///
/// [band] es la fracción del alto que ocupa la franja (0 la apaga). [rise] es
/// el color de la luz de abajo; con [riseSoft] queda como un reflejo tenue.
class LightStage extends StatelessWidget {
  const LightStage({
    super.key,
    required this.child,
    this.tone,
    this.color,
    this.band = .46,
    this.rise,
    this.riseSoft = false,
  });

  final Widget child;
  final StageTone? tone;

  /// Un color propio (por ejemplo, el de una categoría) en lugar de [tone].
  final Color? color;
  final double band;
  final Color? rise;
  final bool riseSoft;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final dark = moody.isDark;
    final top = color ?? (tone ?? StageTone.blue).colorFor(dark);
    final duration = AppMotion.duration(context, const Duration(milliseconds: 800));
    return TweenAnimationBuilder<_StageValues>(
      tween: _StageTween(end: _StageValues(top, band, rise ?? Colors.transparent, rise == null ? 0 : riseSoft ? .5 : 1)),
      duration: duration,
      curve: Curves.easeInOut,
      builder: (context, v, child) => Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: moody.background),
          RepaintBoundary(child: CustomPaint(painter: _StagePainter(v, moody.background, dark, riseSoft))),
          child!,
        ],
      ),
      child: child,
    );
  }
}

class _StageValues {
  const _StageValues(this.top, this.band, this.rise, this.riseAmount);

  final Color top;
  final double band;
  final Color rise;
  final double riseAmount;
}

class _StageTween extends Tween<_StageValues> {
  _StageTween({required _StageValues end}) : super(begin: end, end: end);

  @override
  _StageValues lerp(double t) {
    final a = begin!, b = end!;
    return _StageValues(
      Color.lerp(a.top, b.top, t)!,
      a.band + (b.band - a.band) * t,
      Color.lerp(a.riseAmount == 0 ? b.rise : a.rise, b.riseAmount == 0 ? a.rise : b.rise, t)!,
      a.riseAmount + (b.riseAmount - a.riseAmount) * t,
    );
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.v, this.background, this.dark, this.soft);

  final _StageValues v;
  final Color background;
  final bool dark;
  final bool soft;

  Color _mix(Color a, Color b, double amountOfA) => Color.lerp(b, a, amountOfA)!;

  @override
  void paint(Canvas canvas, Size size) {
    if (v.band > 0) {
      final h = size.height * v.band;
      if (dark) {
        // Resplandor del mismo color sobre negro.
        final rect = Rect.fromLTWH(-size.width * .2, -h * .06, size.width * 1.4, h * 1.1);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(0, -.32),
              radius: .78,
              colors: [v.top.withValues(alpha: .62), v.top.withValues(alpha: .22), v.top.withValues(alpha: 0)],
              stops: const [0, .45, 1],
            ).createShader(rect),
        );
      } else {
        // Franja de color que se funde con el fondo claro.
        final rect = Rect.fromLTWH(0, 0, size.width, h);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [v.top, _mix(v.top, Colors.white, .88), _mix(v.top, background, .32), background],
              stops: const [0, .48, .8, 1],
            ).createShader(rect),
        );
      }
    }
    if (v.riseAmount > 0) {
      // Luz de abajo: todo el ancho, más brillante en el borde.
      final h = size.height * (soft ? .3 : (dark ? .56 : .62));
      final rect = Rect.fromLTWH(0, size.height - h, size.width, h);
      final colors = dark
          ? [_mix(v.rise, Colors.white, .9), v.rise.withValues(alpha: .72), v.rise.withValues(alpha: .22), v.rise.withValues(alpha: 0)]
          : [v.rise, _mix(v.rise, background, .8), _mix(v.rise, background, .32), background.withValues(alpha: 0)];
      canvas.saveLayer(rect, Paint()..color = Colors.white.withValues(alpha: (soft ? (dark ? .45 : .5) : 1) * v.riseAmount));
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: colors,
            stops: dark ? const [0, .14, .52, 1] : const [0, .2, .58, 1],
          ).createShader(rect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.v.top != v.top || old.v.band != v.band || old.v.rise != v.rise || old.v.riseAmount != v.riseAmount || old.dark != dark || old.background != background;
}
