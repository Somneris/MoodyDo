// Qué hace: 7 · Piezas del detalle: el botón y quién eligió el horario.
// Usado por: pantallas/agenda/pantallas/detalle_de_actividad.dart
// Depende de: comun/componentes/boton_con_relieve.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart
import '../../../comun/componentes/boton_con_relieve.dart';
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';

/// Un botón de la hoja: principal (verde) o secundario.
class SheetButton extends StatelessWidget {
  const SheetButton({super.key, required this.label, required this.onTap, this.solid = false, this.color, this.mark, this.busy = false});

  /// Está guardando: gira y no se puede tocar.
  final bool busy;

  /// Marcar como hecha (verde) o asistido (azul).
  final Color? mark;

  final String label;
  final VoidCallback onTap;
  final bool solid;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = color != null ? reliefRed(context) : (mark != null ? reliefOf(context, mark!) : (solid ? reliefPrimary(context) : reliefPlain(context)));
    return ReliefButton(
      label: label,
      onPressed: busy ? null : onTap,
      face: colors.face,
      lip: colors.lip,
      border: colors.border,
      child: busy ? Center(child: SizedBox.square(dimension: context.px(15), child: CircularProgressIndicator(strokeWidth: 2, color: context.moody.textMuted))) : Text(label, textAlign: TextAlign.center, style: AppText.pill.copyWith(color: colors.ink, fontSize: context.px(10.5), fontWeight: FontWeight.w800)),
    );
  }
}
