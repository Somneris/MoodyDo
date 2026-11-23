// Qué hace: 2 · La burbuja con el día, la hora y la duración, cada uno con su color
//   y su ✕.
// Usado por: pantallas/crear/componentes/variables_de_la_actividad.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';

/// Una parte de la burbuja de cuándo: día, hora o duración.
class WhenSegment {
  const WhenSegment({this.key, required this.text, this.icon, this.empty = false, this.color, this.missing = false, this.open = false, this.onTap, this.onClear, this.clearKey});

  final Key? key;
  final String text;
  final IconData? icon;
  final bool empty;
  final Color? color;
  final bool missing;
  final bool open;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final Key? clearKey;
}

/// `.wb` del artifact: una sola burbuja con las partes separadas por una línea.
class WhenBubble extends StatelessWidget {
  const WhenBubble({super.key, required this.segments});

  final List<WhenSegment> segments;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final tone = AppColors.electricBlue;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: tone.withValues(alpha: .28)),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, part) in segments.indexed) ...[
                if (i > 0) VerticalDivider(width: 1, thickness: 1, color: tone.withValues(alpha: .28)),
                _SegmentView(part: part, ink: part.missing ? AppColors.amber : (part.empty ? moody.textMuted : part.color ?? moody.textPrimary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentView extends StatelessWidget {
  const _SegmentView({required this.part, required this.ink});

  final WhenSegment part;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final style = AppText.pill.copyWith(color: ink, fontSize: context.px(9.5), fontWeight: part.empty ? FontWeight.w700 : FontWeight.w800);
    return InkWell(
      key: part.key,
      onTap: part.onTap,
      child: Container(
        padding: context.pad(6, 4, part.onClear == null ? 6 : 3, 4),
        decoration: part.open
            ? BoxDecoration(
                border: Border.all(color: AppColors.electricBlue, width: 1.5),
                borderRadius: BorderRadius.circular(999),
              )
            : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (part.icon != null && !part.empty) ...[Icon(part.icon, size: context.px(9.5), color: ink), SizedBox(width: context.px(2))],
            Text(part.text, maxLines: 1, style: style),
            if (part.onClear != null)
              InkResponse(
                key: part.clearKey,
                radius: context.px(10),
                onTap: part.onClear,
                child: Padding(
                  padding: EdgeInsets.only(left: context.px(3)),
                  child: Icon(Icons.close_rounded, size: context.px(9), color: ink.withValues(alpha: .55)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
