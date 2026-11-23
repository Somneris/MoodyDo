// Qué hace: 3 · Piezas de la conversación: una opción, un cambio (antes y después)
//   y el paso a «Listo».
// Usado por: pantallas/planificar/pantallas/conversacion.dart
// Depende de: comun/componentes/sesion_con_moody.dart, comun/diseno/tema.dart
import 'package:flutter/material.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/sesion_con_moody.dart';

class ConversationChoice extends StatelessWidget {
  const ConversationChoice({super.key, required this.label, this.icon, this.onTap, this.recommended = false});

  /// «Nombre · detalle»: lo que va después de « · » se ve pequeño a la derecha.
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool recommended;

  @override
  Widget build(BuildContext context) {
    final split = label.indexOf(' · ');
    return MoodyOption(label: split < 0 ? label : label.substring(0, split), detail: split < 0 ? null : label.substring(split + 3), icon: icon, recommended: recommended, onTap: onTap);
  }
}

/// M3: un cambio, «antes → después» o «+ nuevo».
class ChangeRow extends StatelessWidget {
  const ChangeRow({super.key, this.from, required this.to});

  final (String, String)? from;
  final (String, String) to;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget card((String, String) item, {bool old = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: old ? moody.surfaceSunken : AppColors.leaf.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: old ? moody.stroke : AppColors.leafDeep.withValues(alpha: .6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.$1,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(color: old ? moody.textMuted : moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 14, decoration: old ? TextDecoration.lineThrough : null),
            ),
            Text(item.$2, style: AppText.caption.copyWith(color: old ? moody.textMuted : moody.textSecondary, fontSize: 12)),
          ],
        ),
      ),
    );
    return Row(
      children: [
        if (from case final old?) card(old, old: true) else const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Icon(from == null ? Icons.add_rounded : Icons.arrow_forward_rounded, size: 20, color: moody.textSecondary),
        ),
        card(to),
      ],
    );
  }
}

/// «Listo» se enciende sobre la sesión, sin saltos.
class DoneFade extends StatelessWidget {
  const DoneFade({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.duration(context, const Duration(milliseconds: 360)),
    builder: (context, t, child) => ColoredBox(
      color: context.moody.background,
      child: Opacity(opacity: .25 + .75 * t, child: child),
    ),
    child: child,
  );
}
