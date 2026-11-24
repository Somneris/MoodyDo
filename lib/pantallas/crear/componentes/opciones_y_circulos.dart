// Qué hace: 2 · Los círculos de las variables, sus opciones y la rueda de duración.
// Usado por: pantallas/crear/componentes/variables_de_la_actividad.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart,
//   servicios/vibracion.dart
import 'package:flutter/material.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';

/// Opción pequeña dentro de la fila desplegada.
class FieldOption extends StatelessWidget {
  const FieldOption({super.key, required this.text, required this.onTap, this.icon, this.color, this.selected = false});

  final String text;
  final IconData? icon;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final accent = color ?? AppColors.electricBlue;
    return Material(
      color: selected ? accent.withValues(alpha: 0.16) : moody.surfaceSunken,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 15, color: accent), const SizedBox(width: 5)],
              Text(
                text,
                style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 12.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rueda pequeña de horas y minutos (de 5 en 5) que guarda al moverse, con una
/// `.ivars i` del artifact: un círculo de 28 px con solo el icono. Vacío, con
/// borde gris; con valor, de su color; si falta, con borde ámbar y brillo.
class FieldIconCircle extends StatelessWidget {
  const FieldIconCircle({super.key, required this.icon, required this.tooltip, required this.onTap, this.color, this.missing = false, this.open = false, this.optional = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;
  final bool missing;
  final bool open;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final size = context.px(28);
    final filled = color != null;
    final ink = missing ? AppColors.amber : (color ?? moody.textMuted);
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: filled || missing ? 1 : (optional ? .45 : .8),
        child: InkResponse(
          onTap: () {
            Haptics.selection();
            onTap();
          },
          radius: size * .7,
          child: AnimatedContainer(
            duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? color!.withValues(alpha: .20) : Colors.transparent,
              border: Border.all(color: open ? AppColors.electricBlue : (missing ? AppColors.amber : (filled ? color!.withValues(alpha: .5) : moody.textMuted)), width: missing || open ? 1.6 : 1.2),
              boxShadow: missing ? [BoxShadow(color: const Color(0xFFEE8516).withValues(alpha: .6), blurRadius: context.px(12), spreadRadius: -context.px(3))] : null,
            ),
            child: Icon(icon, size: context.px(14), color: ink),
          ),
        ),
      ),
    );
  }
}
