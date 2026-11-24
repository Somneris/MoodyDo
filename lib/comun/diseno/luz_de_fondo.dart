// Qué hace: 0 · La luz (VS4): la franja de color de arriba (en oscuro, un
//   resplandor) y la luz que sube desde abajo con el color del tipo.
// Usado por: comun/componentes/pagina_de_lista.dart,
//   comun/componentes/sesion_con_moody.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   pantallas/agenda/componentes/controles_de_agenda.dart,
//   pantallas/como_funciona/pantallas/como_funciona_moody.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/completar/pantallas/preguntas_de_moody.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/confirmar_correo.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/moody/componentes/titular.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart,
//   servicios/barra_del_navegador.dart
import '../../servicios/barra_del_navegador.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/material.dart';

import 'escala.dart';
import 'tema.dart';

/// Colores de la luz según lo que pasa.
enum StageTone { blue, green, orange, purple, white, red }

extension StageToneColor on StageTone {
  Color colorFor(bool dark) => switch (this) {
    StageTone.green => dark ? const Color(0xFF14B07A) : const Color(0xFF12A872),
    StageTone.blue => dark ? const Color(0xFF2F6BFF) : const Color(0xFF2D7CFF),
    StageTone.orange => dark ? const Color(0xFFF08C14) : const Color(0xFFFF9A2E),
    StageTone.purple => dark ? const Color(0xFF7A55E8) : const Color(0xFF8660EE),
    StageTone.red => dark ? const Color(0xFFE5484F) : const Color(0xFFF0585E),
    StageTone.white => dark ? const Color(0xFF5F7FB8) : const Color(0xFFBFD3F2),
  };
}

/// Fondo con la franja de arriba y la luz de abajo.
///
/// La franja es el fondo del título, que va en blanco: se desplaza con él
/// ([scroll]) y solo queda fijo, en color pleno, lo que mide [pinned].
class LightStage extends StatelessWidget {
  const LightStage({
    super.key,
    required this.child,
    this.tone,
    this.color,
    this.band = .46,
    this.cover,
    this.hold = .5,
    this.glowX = .5,
    this.glowWide = 1,
    this.rise,
    this.riseSoft = false,
    this.scroll,
    this.pinned = 0,
    this.values,
  });

  /// Una luz ya calculada (el marco la mueve con la página): no se anima aquí.
  final StageValues? values;

  /// La luz de la Agenda, que comparten las listas, los avisos y la cuenta:
  /// repartida a lo ancho y un poco hacia el título.
  const LightStage.agenda({super.key, required this.child, this.band = .3, this.cover, this.tone, this.color, this.scroll, this.pinned = 0})
    : hold = .24,
      glowX = .28,
      glowWide = 2,
      rise = null,
      riseSoft = false,
      values = null;

  /// En claro, la luz de la Agenda llega solo hasta el título.
  static double agendaBand(BuildContext context) =>
      context.moody.isDark ? DesignSizes.agendaBand : (MediaQuery.paddingOf(context).top + context.px(DesignSizes.agendaLightHeight)) / MediaQuery.sizeOf(context).height;

  final Widget child;
  final StageTone? tone;

  /// Un color propio (por ejemplo, el de una categoría) en lugar de [tone].
  final Color? color;

  /// Fracción del alto que ocupa la franja.
  final double band;

  /// Hasta dónde (en píxeles) hay texto blanco: la franja es plena hasta ahí y
  /// se desvanece después. Manda sobre [band] y [hold].
  final double? cover;

  /// Parte de la franja que conserva el color pleno antes de desvanecerse.
  final double hold;

  /// En oscuro: dónde se centra el resplandor (fracción del ancho) y cuánto se
  /// estira a los lados.
  final double glowX;
  final double glowWide;
  final Color? rise;
  final bool riseSoft;

  /// Cuánto se ha desplazado lo que va encima.
  final ValueListenable<double>? scroll;

  /// Alto del encabezado fijo.
  final double pinned;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final dark = moody.isDark;
    final height = MediaQuery.sizeOf(context).height;
    var band = this.band;
    var hold = this.hold;
    if (cover case final cover? when height > 0) {
      final total = cover + context.px(76);
      band = total / height;
      hold = cover / total;
    }
    final top = color ?? (tone ?? StageTone.blue).colorFor(dark);
    final values = this.values ?? StageValues(top, band, hold, glowX, glowWide, rise ?? top, rise == null ? 0 : 1);
    Widget stage(StageValues v, Widget? child) => Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: moody.background),
        RepaintBoundary(
          child: CustomPaint(
            isComplex: true,
            painter: _StagePainter(v, moody.background, dark, riseSoft, scroll, pinned),
          ),
        ),
        if (kIsWeb) _BrowserBar(values: v, background: moody.background, dark: dark, soft: riseSoft, scroll: scroll, pinned: pinned),
        child!,
      ],
    );
    if (this.values != null) return stage(values, child);
    return TweenAnimationBuilder<StageValues>(
      tween: _StageTween(end: values),
      duration: AppMotion.duration(context, const Duration(milliseconds: 340)),
      curve: Curves.easeOut,
      builder: (context, v, child) => stage(v, child),
      child: child,
    );
  }
}

/// En la web, la barra de estado del teléfono toma el color de la luz que se ve.
class _BrowserBar extends StatefulWidget {
  const _BrowserBar({required this.values, required this.background, required this.dark, required this.soft, required this.scroll, required this.pinned});

  final bool soft;
  final StageValues values;
  final Color background;
  final bool dark;
  final ValueListenable<double>? scroll;
  final double pinned;

  @override
  State<_BrowserBar> createState() => _BrowserBarState();
}

class _BrowserBarState extends State<_BrowserBar> {
  /// Las luces abiertas: manda la última.
  static final _open = <_BrowserBarState>[];

  @override
  void initState() {
    super.initState();
    _open.add(this);
    widget.scroll?.addListener(_paint);
  }

  @override
  void didUpdateWidget(_BrowserBar old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll) {
      old.scroll?.removeListener(_paint);
      widget.scroll?.addListener(_paint);
    }
  }

  @override
  void dispose() {
    widget.scroll?.removeListener(_paint);
    _open.remove(this);
    if (_open.isNotEmpty) _open.last._paint();
    super.dispose();
  }

  void _paint() {
    if (!mounted || _open.last != this) return;
    final size = MediaQuery.sizeOf(context);
    paintBrowserBar(topColorOf(widget.values, size, background: widget.background, dark: widget.dark, moved: widget.scroll?.value ?? 0, pinned: widget.pinned), bottomColorOf(widget.values, background: widget.background, dark: widget.dark, soft: widget.soft));
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _paint());
    if (!widget.dark || !hasBrowserBar()) return const SizedBox.shrink();
    // En oscuro la luz es redonda: el color de la barra se funde con ella.
    final top = topColorOf(widget.values, MediaQuery.sizeOf(context), background: widget.background, dark: true);
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: 110,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, top.withValues(alpha: .55), top.withValues(alpha: 0)], stops: const [0, .4, 1]),
            ),
          ),
        ),
      ),
    );
  }
}

/// El color que se ve en el borde de abajo.
Color bottomColorOf(StageValues v, {required Color background, required bool dark, required bool soft}) =>
    Color.alphaBlend(v.rise.withValues(alpha: (soft ? (dark ? .55 : .34) : 1) * v.riseAmount.clamp(0.0, 1.0)), background);

/// El color que se ve en el borde de arriba.
Color topColorOf(StageValues v, Size size, {required Color background, required bool dark, double moved = 0, double pinned = 0}) {
  if (v.band <= 0) return background;
  final gone = math.max(0.0, moved);
  final h = size.height * v.band;
  if (pinned > 0 && gone >= 60) return dark ? background : v.top;
  double ease(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  if (dark) {
    final base = math.min(size.width * 1.4, h * 1.1) * .78;
    if (base <= 0) return background;
    final s = ((h * .314 - gone).abs() / base).clamp(0.0, 1.0);
    return Color.alphaBlend(v.top.withValues(alpha: .62 * (1 - ease(s)) * (1 - .55 * s)), background);
  }
  if (pinned > 0) return v.top;
  final s = h <= 0 ? 1.0 : (gone / h).clamp(0.0, 1.0);
  return Color.lerp(background, v.top, v.hold >= 1 ? 1 : 1 - ease((s - v.hold) / (1 - v.hold)))!;
}

/// Todo lo que define una luz; se puede pasar poco a poco de una a otra.
@immutable
class StageValues {
  const StageValues(this.top, this.band, this.hold, this.glowX, this.glowWide, this.rise, this.riseAmount);

  final Color top;
  final double band;
  final double hold;
  final double glowX;
  final double glowWide;
  final Color rise;
  final double riseAmount;

  static double _mix(double a, double b, double t) => a + (b - a) * t;

  static StageValues lerp(StageValues a, StageValues b, double t) => StageValues(
    Color.lerp(a.top, b.top, t)!,
    _mix(a.band, b.band, t),
    _mix(a.hold, b.hold, t),
    _mix(a.glowX, b.glowX, t),
    _mix(a.glowWide, b.glowWide, t),
    Color.lerp(a.rise, b.rise, t)!,
    _mix(a.riseAmount, b.riseAmount, t),
  );

  @override
  bool operator ==(Object other) =>
      other is StageValues && other.top == top && other.band == band && other.hold == hold && other.glowX == glowX && other.glowWide == glowWide && other.rise == rise && other.riseAmount == riseAmount;

  @override
  int get hashCode => Object.hash(top, band, hold, glowX, glowWide, rise, riseAmount);
}

class _StageTween extends Tween<StageValues> {
  _StageTween({required StageValues end}) : super(begin: end, end: end);

  @override
  StageValues lerp(double t) => StageValues.lerp(begin!, end!, t);
}

/// Se pinta directo, sin capas intermedias: en oscuro eran lo más pesado.
class _StagePainter extends CustomPainter {
  _StagePainter(this.v, this.background, this.dark, this.soft, this.scroll, this.pinned) : super(repaint: scroll);

  final StageValues v;
  final Color background;
  final bool dark;
  final bool soft;
  final ValueListenable<double>? scroll;
  final double pinned;

  static const _steps = 10;
  static final _stops = [for (var i = 0; i <= _steps; i++) i / _steps];

  static double _ease(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final moved = math.max(0.0, scroll?.value ?? 0);
    if (v.band > 0 && moved < size.height) {
      final h = size.height * v.band;
      if (dark) {
        // Un resplandor del mismo color, recortado a lo que se ve.
        final base = math.min(size.width * 1.4, h * 1.1) * .78;
        final center = Offset(size.width * v.glowX, h * .314 - moved);
        final rect = Rect.fromLTRB(0, 0, size.width, math.min(size.height, center.dy + base));
        if (rect.height > 0) {
          canvas.drawRect(
            rect,
            Paint()
              ..shader = ui.Gradient.radial(
                Offset.zero,
                base,
                [for (final s in _stops) v.top.withValues(alpha: .62 * (1 - _ease(s)) * (1 - .55 * s))],
                _stops,
                TileMode.clamp,
                (Matrix4.translationValues(center.dx, center.dy, 0)..scaleByDouble(v.glowWide, 1, 1, 1)).storage,
              ),
          );
        }
      } else {
        // Franja de color que se funde con el fondo claro.
        final rect = Rect.fromLTWH(0, -moved, size.width, h);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [for (final s in _stops) Color.lerp(background, v.top, 1 - _ease((s - v.hold) / (1 - v.hold)))!],
              stops: _stops,
            ).createShader(rect),
        );
      }
      // El encabezado fijo: en claro conserva el color; en oscuro, el fondo.
      if (pinned > 0 && moved > 0) {
        final solid = dark ? background : v.top;
        canvas.drawRect(Rect.fromLTWH(0, 0, size.width, pinned), Paint()..color = solid.withValues(alpha: (moved / 60).clamp(0.0, 1.0)));
      }
    }
    if (v.riseAmount > 0) {
      // Luz de abajo: todo el ancho, más brillante en el borde.
      final h = size.height * (soft ? .3 : (dark ? .56 : .62));
      final rect = Rect.fromLTWH(0, size.height - h, size.width, h);
      final amount = (soft ? (dark ? .55 : .34) : 1) * v.riseAmount;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [for (final a in const [1.0, .72, .22, .0]) v.rise.withValues(alpha: a * amount)],
            stops: dark ? const [0, .14, .52, 1] : const [0, .2, .58, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_StagePainter old) => old.v != v || old.dark != dark || old.background != background || old.soft != soft || old.pinned != pinned || old.scroll != scroll;
}
