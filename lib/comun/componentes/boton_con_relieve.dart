// Qué hace: 0 · El botón con relieve y sus colores: la base de todos los botones.
// Usado por: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/sesion_con_moody.dart,
//   pantallas/agenda/componentes/piezas_del_detalle.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/moody/componentes/avisos.dart,
//   pantallas/moody/componentes/titular.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart,
//   servicios/vibracion.dart
import 'package:flutter/material.dart';

import '../../servicios/vibracion.dart';
import '../diseno/escala.dart';
import '../diseno/tema.dart';

/// Un botón con relieve: un rectángulo redondeado con un borde inferior que se
/// hunde al presionarlo. Es la base de todos los botones de la app.
class ReliefButton extends StatefulWidget {
  const ReliefButton({super.key, required this.onPressed, required this.face, required this.lip, required this.child, this.border, this.padding, this.radius = 13, this.lipHeight = 3.2, this.label});

  final VoidCallback? onPressed;
  final Color face;

  /// El borde de abajo.
  final Color lip;
  final Color? border;
  final EdgeInsets? padding;

  /// En px del artifact.
  final double radius;
  final double lipHeight;
  final String? label;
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
    final moody = context.moody;
    final lip = context.px(widget.lipHeight);
    final radius = BorderRadius.circular(context.px(widget.radius));
    final sunk = _down && enabled;
    final flat = moody.isDark ? const Color(0xFF1C2430) : const Color(0xFFE4E8EE);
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
        child: AnimatedContainer(
          duration: AppMotion.duration(context, const Duration(milliseconds: 70)),
          margin: EdgeInsets.only(top: sunk ? lip : 0),
          padding: EdgeInsets.only(bottom: sunk ? 0 : lip),
          decoration: BoxDecoration(color: enabled ? widget.lip : (moody.isDark ? const Color(0xFF141A24) : const Color(0xFFD3D9E2)), borderRadius: radius),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: enabled ? widget.face : flat,
              borderRadius: radius,
              border: enabled && widget.border != null ? Border.all(color: widget.border!, width: 1.6) : null,
            ),
            child: Padding(padding: widget.padding ?? context.pad(14, 11, 14, 11), child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Los colores de cada clase de botón: cara, borde de abajo, contorno y letra.
typedef ReliefColors = ({Color face, Color lip, Color? border, Color ink});

/// El color de la luz de la pantalla: en claro, el botón principal lo sigue.
class ButtonTone extends InheritedWidget {
  const ButtonTone({super.key, required this.color, required super.child});

  final Color color;

  static Color? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ButtonTone>()?.color;

  @override
  bool updateShouldNotify(ButtonTone old) => old.color != color;
}

/// Un botón de ese color, con su borde más hondo.
ReliefColors reliefOf(Color color) => (face: color, lip: Color.lerp(color, Colors.black, .3)!, border: null, ink: Colors.white);

/// La acción principal: blanca sobre negro; en claro, del color de la pantalla
/// (azul si no tiene uno).
ReliefColors reliefPrimary(BuildContext context) => context.moody.isDark
    ? (face: const Color(0xFFF4F7FC), lip: const Color(0xFFA9B6CA), border: null, ink: const Color(0xFF0B111B))
    : reliefOf(ButtonTone.of(context) ?? reliefBlue);

const reliefBlue = Color(0xFF2D7CFF);

/// El verde: solo para marcar algo como hecho.
ReliefColors reliefGreen(BuildContext context) => (face: const Color(0xFF12C27E), lip: const Color(0xFF07885A), border: null, ink: Colors.white);

/// Blanco (o casi negro en oscuro), para las demás salidas.
ReliefColors reliefPlain(BuildContext context) => context.moody.isDark
    ? (face: const Color(0xFF151B26), lip: const Color(0xFF2A3342), border: const Color(0xFF2A3342), ink: context.moody.textPrimary)
    : (face: Colors.white, lip: const Color(0xFFDDE3EB), border: const Color(0xFFDDE3EB), ink: context.moody.textPrimary);

/// Verde suave, con contorno: lo recomendado.
ReliefColors reliefSoftGreen(BuildContext context) => context.moody.isDark
    ? (face: const Color(0xFF0D2A22), lip: const Color(0xFF0B7A53), border: const Color(0xFF15A874), ink: context.moody.textPrimary)
    : (face: const Color(0xFFE4F8EF), lip: const Color(0xFF8FDCBB), border: const Color(0xFF12B877), ink: context.moody.textPrimary);

/// Azul suave: ver algo.
ReliefColors reliefSoftBlue(BuildContext context) => context.moody.isDark
    ? (face: const Color(0xFF0E1F3F), lip: const Color(0xFF1E4FA8), border: const Color(0xFF3B82F6), ink: const Color(0xFFCFE0FF))
    : (face: const Color(0xFFE6F0FF), lip: const Color(0xFFA9C9FF), border: const Color(0xFF5C9BFF), ink: const Color(0xFF1450C8));

/// Ámbar suave: lo que quedó atrasado.
ReliefColors reliefSoftAmber(BuildContext context) => context.moody.isDark
    ? (face: const Color(0xFF2B2110), lip: const Color(0xFF8A5F12), border: const Color(0xFFB9821F), ink: AppColors.amber)
    : (face: const Color(0xFFFFF4DC), lip: const Color(0xFFF2CB79), border: const Color(0xFFF2BE4F), ink: const Color(0xFFB87400));

/// Rojo: lo que no se puede deshacer.
ReliefColors reliefRed(BuildContext context) => (face: AppColors.red, lip: const Color(0xFFB3283A), border: null, ink: Colors.white);
