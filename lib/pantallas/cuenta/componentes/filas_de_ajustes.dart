// Qué hace: 10 · Los grupos y filas de ajustes, cada una con su color.
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// Una fila: icono en un cuadro de color, título, resumen o valor y ›.
class SettingsRow extends StatelessWidget {
  const SettingsRow({super.key, required this.icon, required this.title, this.color = AppColors.electricBlue, this.summary, this.value, this.trailing, this.onTap, this.chevron = true, this.danger = false});

  /// En rojo: lo que no se puede deshacer (eliminar la cuenta).
  final bool danger;

  final IconData icon;
  final Color color;
  final String title;
  final String? summary;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, trailing == null ? 12 : 4, 10, trailing == null ? 12 : 4),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: (danger ? AppColors.red : color).withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 19, color: danger ? AppColors.red : color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.body.copyWith(color: danger ? AppColors.red : moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.5)),
                  ),
                  if (summary != null && summary!.isNotEmpty)
                    Text(
                      summary!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(7.9)),
                    ),
                ],
              ),
            ),
            if (value != null)
              Text(
                value!,
                style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700),
              ),
            ?trailing,
            if (trailing == null && chevron) Icon(Icons.chevron_right_rounded, color: moody.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Un grupo de filas en una tarjeta, con separadores finos.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      clipBehavior: Clip.antiAlias,
      // `.group`: blanco y flotante en claro, como los avisos.
      decoration: BoxDecoration(color: moody.isDark ? moody.surfaceRaised : MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), border: moody.isDark ? Border.all(color: moody.stroke) : null, boxShadow: MoodySurface.shadow(context)),
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[if (i > 0) Divider(height: 1, indent: 58, color: moody.stroke), child],
        ],
      ),
    );
  }
}

class SettingsGroupLabel extends StatelessWidget {
  const SettingsGroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
    child: Text(
      text.toUpperCase(),
      style: AppText.caption.copyWith(color: context.moody.textMuted, fontWeight: FontWeight.w800, letterSpacing: context.px(.6), fontSize: context.px(8.5)),
    ),
  );
}
