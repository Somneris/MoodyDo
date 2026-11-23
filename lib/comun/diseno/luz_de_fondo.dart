// Qué hace: 0 · La luz (VS4): la franja de color de arriba (en oscuro, un
//   resplandor) y la luz que sube desde abajo con el color del tipo.
// Usado por: comun/componentes/pagina_de_lista.dart,
//   comun/componentes/sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   pantallas/como_funciona/pantallas/como_funciona_moody.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/completar/pantallas/preguntas_de_moody.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/moody/componentes/titular.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'escala.dart';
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
    this.hold = .5,
    this.glowX = .5,
    this.glowWide = 1,
    this.rise,
    this.riseSoft = false,
  });

  /// La luz de la Agenda, que comparten las listas, los avisos y la cuenta:
  /// repartida a lo ancho y un poco hacia el título.
  const LightStage.agenda({super.key, required this.child, required this.band, this.tone, this.color})
    : hold = .24,
      glowX = .28,
      glowWide = 2,
      rise = null,
      riseSoft = false;

  /// En claro, la luz de la Agenda llega solo hasta el título.
  static double agendaBand(BuildContext context) => context.moody.isDark ? DesignSizes.agendaBand : (MediaQuery.paddingOf(context).top + context.px(DesignSizes.agendaLightHeight)) / MediaQuery.sizeOf(context).height;

  final Widget child;
  final StageTone? tone;

  /// Un color propio (por ejemplo, el de una categoría) en lugar de [tone].
  final Color? color;
  final double band;

  /// Parte de la franja que conserva el color pleno antes de desvanecerse.
  final double hold;

  /// En oscuro: dónde se centra el resplandor (fracción del ancho) y cuánto se
  /// estira a los lados.
  final double glowX;
  final double glowWide;
  final Color? rise;
  final bool riseSoft;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final dark = moody.isDark;
    final top = color ?? (tone ?? StageTone.blue).colorFor(dark);
    final duration = AppMotion.duration(context, const Duration(milliseconds: 800));
    return TweenAnimationBuilder<_StageValues>(
      tween: _StageTween(end: _StageValues(top, band, hold, glowX, glowWide, rise ?? Colors.transparent, rise == null ? 0 : riseSoft ? .5 : 1)),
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
  const _StageValues(this.top, this.band, this.hold, this.glowX, this.glowWide, this.rise, this.riseAmount);

  final Color top;
  final double band;
  final double hold;
  final double glowX;
  final double glowWide;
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
      a.hold + (b.hold - a.hold) * t,
      a.glowX + (b.glowX - a.glowX) * t,
      a.glowWide + (b.glowWide - a.glowWide) * t,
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

  /// Puntos del degradado. Con muchos y una curva suave no hay cambios bruscos
  /// de pendiente, que el ojo ve como un corte.
  static const _steps = 24;
  static final _stops = [for (var i = 0; i <= _steps; i++) i / _steps];

  static double _ease(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (v.band > 0) {
      final h = size.height * v.band;
      if (dark) {
        // Resplandor del mismo color sobre negro: una elipse centrada en
        // [glowX] y estirada [glowWide] a lo ancho. Se pinta en toda la
        // pantalla para que no se corte en ningún borde.
        final base = math.min(size.width * 1.4, h * 1.1) * .78;
        final center = Offset(size.width * v.glowX, h * .314);
        canvas.save();
        canvas.clipRect(Offset.zero & size);
        canvas.translate(center.dx, center.dy);
        canvas.scale(v.glowWide, 1);
        canvas.drawCircle(
          Offset.zero,
          base,
          Paint()
            ..shader = RadialGradient(
              colors: [for (final s in _stops) v.top.withValues(alpha: .62 * (1 - _ease(s)) * (1 - .55 * s))],
              stops: _stops,
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: base)),
        );
        canvas.restore();
      } else {
        // Franja de color que se funde con el fondo claro.
        final rect = Rect.fromLTWH(0, 0, size.width, h);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [for (final s in _stops) _mix(v.top, background, 1 - _ease((s - v.hold) / (1 - v.hold)))],
              stops: _stops,
            ).createShader(rect),
        );
      }
    }
    if (v.riseAmount > 0) {
      // Luz de abajo: todo el ancho, más brillante en el borde.
      final h = size.height * (soft ? .3 : (dark ? .56 : .62));
      final rect = Rect.fromLTWH(0, size.height - h, size.width, h);
      final colors = dark
          ? [soft ? v.rise : _mix(v.rise, Colors.white, .9), v.rise.withValues(alpha: .72), v.rise.withValues(alpha: .22), v.rise.withValues(alpha: 0)]
          : [v.rise, _mix(v.rise, background, .8), _mix(v.rise, background, .32), background.withValues(alpha: 0)];
      canvas.saveLayer(rect, Paint()..color = Colors.white.withValues(alpha: (soft ? (dark ? .55 : .34) : 1) * v.riseAmount));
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
      old.v.top != v.top || old.v.band != v.band || old.v.hold != v.hold || old.v.glowX != v.glowX || old.v.glowWide != v.glowWide || old.v.rise != v.rise || old.v.riseAmount != v.riseAmount || old.dark != dark || old.background != background;
}
