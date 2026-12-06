// Qué hace: 0 · El botón de toda la app (degradado suave; con relieve solo al
//   celebrar) y sus colores.
// Usado por: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/sesion_con_moody.dart,
//   pantallas/agenda/componentes/piezas_del_detalle.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/moody/componentes/avisos.dart,
//   pantallas/moody/componentes/titular.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart,
//   servicios/vibracion.dart
import 'package:flutter/material.dart';

import '../../servicios/vibracion.dart';
import '../diseno/escala.dart';
import '../diseno/tema.dart';

/// La base de todos los botones: un rectángulo redondeado con un degradado
/// suave. Al presionarlo se encoge y se ilumina; si el dedo se va, vuelve.
///
/// Con [relief] lleva el borde inferior que se hunde: solo para celebrar (la
/// racha y los logros).
class ReliefButton extends StatefulWidget {
  const ReliefButton({super.key, required this.onPressed, required this.face, required this.child, this.lip, this.border, this.padding, this.radius = 13, this.label, this.relief = false});

  final VoidCallback? onPressed;
  final Color face;

  /// El borde de abajo, con [relief].
  final Color? lip;
  final Color? border;
  final EdgeInsets? padding;

  /// En px de la propuesta de diseño.
  final double radius;
  final String? label;
  final bool relief;
  final Widget child;

  @override
  State<ReliefButton> createState() => _ReliefButtonState();
}

class _ReliefButtonState extends State<ReliefButton> {
  bool _down = false;

  void _press(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final dark = context.moody.isDark;
    final radius = BorderRadius.circular(context.px(widget.radius));
    final down = _down && enabled;
    final flat = dark ? const Color(0xFF141A24) : const Color(0xFFEDF0F4);
    final face = enabled ? widget.face : flat;
    final padded = Padding(padding: widget.padding ?? context.pad(14, 8.5, 14, 8.5), child: widget.child);
    final duration = AppMotion.duration(context, Duration(milliseconds: down ? 80 : 220));
    final Widget body;
    if (widget.relief) {
      final lip = context.px(3);
      body = AnimatedContainer(
        duration: AppMotion.duration(context, const Duration(milliseconds: 70)),
        margin: EdgeInsets.only(top: down ? lip : 0),
        padding: EdgeInsets.only(bottom: down ? 0 : lip),
        decoration: BoxDecoration(color: widget.lip ?? Color.lerp(face, Colors.black, .3), borderRadius: radius),
        child: DecoratedBox(
          decoration: BoxDecoration(color: face, borderRadius: radius),
          child: padded,
        ),
      );
    } else {
      // Iluminado mientras se presiona.
      Color lit(Color color, double by) => Color.lerp(color, Colors.white, by)!.withValues(alpha: (color.a + (down ? .12 : 0)).clamp(0.0, 1.0));
      body = AnimatedScale(
        scale: down ? .965 : 1,
        duration: duration,
        curve: down ? Curves.easeOut : Curves.easeOutBack,
        child: AnimatedContainer(
          duration: duration,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [lit(face, (dark ? .07 : .35) + (down ? .10 : 0)), lit(face, down ? .10 : 0)],
            ),
            border: Border.all(color: (widget.border ?? Colors.transparent).withValues(alpha: enabled ? (widget.border?.a ?? 0) : 0), width: 1),
          ),
          child: padded,
        ),
      );
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: widget.label != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _press(true) : null,
        onTapUp: enabled ? (_) => _press(false) : null,
        onTapCancel: () => _press(false),
        onTap: enabled
            ? () {
                Haptics.selection();
                widget.onPressed!();
              }
            : null,
        child: body,
      ),
    );
  }
}

/// Los colores de un botón: cara, borde de abajo (solo con relieve), contorno
/// y letra.
typedef ReliefColors = ({Color face, Color? lip, Color? border, Color ink});

/// El color de la luz de la pantalla, que el botón principal sigue.
class ButtonTone extends InheritedWidget {
  const ButtonTone({super.key, required this.color, required super.child});

  final Color color;

  static Color? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ButtonTone>()?.color;

  @override
  bool updateShouldNotify(ButtonTone old) => old.color != color;
}

const reliefBlue = Color(0xFF2D7CFF);

/// Un botón tranquilo de ese color: se ve cuál es, sin robarle la vista al
/// título.
ReliefColors reliefOf(BuildContext context, Color color) {
  if (context.moody.isDark) {
    return (face: Color.lerp(const Color(0xFF0E1420), color, .34)!, lip: null, border: color.withValues(alpha: .30), ink: Color.lerp(color, Colors.white, .74)!);
  }
  final hsl = HSLColor.fromColor(color);
  return (face: Color.lerp(Colors.white, color, .20)!, lip: null, border: color.withValues(alpha: .26), ink: hsl.withLightness(hsl.lightness.clamp(.30, .46)).toColor());
}

/// Lleno, con relieve: celebrar.
ReliefColors reliefCelebrate(Color color) => (face: color, lip: Color.lerp(color, Colors.black, .28), border: null, ink: Colors.white);

/// La acción principal, del color de la pantalla (azul si no tiene uno).
ReliefColors reliefPrimary(BuildContext context) => reliefOf(context, ButtonTone.of(context) ?? reliefBlue);

/// El verde: marcar algo como hecho.
ReliefColors reliefGreen(BuildContext context) => reliefOf(context, AppColors.leaf);

/// Blanco (o casi negro en oscuro), para las demás salidas.
ReliefColors reliefPlain(BuildContext context) => context.moody.isDark
    ? (face: const Color(0xFF131925), lip: null, border: const Color(0x1FFFFFFF), ink: context.moody.textPrimary)
    : (face: Colors.white, lip: null, border: const Color(0xFFE2E7EE), ink: context.moody.textPrimary);

/// Verde suave, con contorno: lo recomendado.
ReliefColors reliefSoftGreen(BuildContext context) {
  final colors = reliefOf(context, AppColors.leaf);
  return (face: colors.face, lip: null, border: AppColors.leaf.withValues(alpha: .75), ink: context.moody.textPrimary);
}

/// Azul suave: ver algo.
ReliefColors reliefSoftBlue(BuildContext context) => reliefOf(context, reliefBlue);

/// Naranja suave: lo que quedó atrasado.
ReliefColors reliefSoftAmber(BuildContext context) => reliefOf(context, const Color(0xFFFF8A1F));

/// Rojo: lo que no se puede deshacer.
ReliefColors reliefRed(BuildContext context) => reliefOf(context, AppColors.red);
