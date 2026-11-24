// Qué hace: 2 · La burbuja con el día, la hora y la duración, cada uno con su color
//   y su ✕.
// Usado por: pantallas/crear/componentes/variables_de_la_actividad.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart
import '../../../comun/diseno/superficies.dart';
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';

/// Una parte de la burbuja de cuándo: día, hora o duración.
class WhenSegment {
  const WhenSegment({this.key, required this.text, this.icon, this.empty = false, this.color, this.missing = false, this.open = false, this.onTap, this.onClear, this.clearKey, this.glow = false});

  /// Con luz: una rutina.
  final bool glow;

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

/// El día, la hora y la duración: una burbuja cada uno.
class WhenBubble extends StatelessWidget {
  const WhenBubble({super.key, required this.segments});

  final List<WhenSegment> segments;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, part) in segments.indexed) ...[
            if (i > 0) SizedBox(width: context.px(5)),
            _SegmentView(part: part, ink: part.missing ? AppColors.amber : (part.empty ? moody.textMuted : part.color ?? moody.textPrimary)),
          ],
        ],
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
    final moody = context.moody;
    // Sobre negro, los mismos colores más claros.
    final ink = moody.isDark && !part.empty && !part.missing ? Color.lerp(this.ink, Colors.white, .34)! : this.ink;
    final style = AppText.pill.copyWith(color: ink, fontSize: context.px(9.2), fontWeight: part.empty ? FontWeight.w700 : FontWeight.w800);
    final tone = part.missing ? AppColors.amber : (part.empty ? moody.textMuted : part.color ?? AppColors.electricBlue);
    final radius = BorderRadius.circular(99);
    return InkWell(
      key: part.key,
      borderRadius: radius,
      onTap: part.onTap,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
        padding: part.onClear == null ? context.pad(7, 4, 7, 4) : context.pad(7, 0, 0, 0),
        decoration: BoxDecoration(
          // Con luz, el fondo es opaco: si no, la luz tapa el texto.
          color: part.glow ? Color.alphaBlend(tone.withValues(alpha: .18), MoodySurface.card(context)) : tone.withValues(alpha: part.empty ? .08 : .15),
          borderRadius: radius,
          boxShadow: part.glow ? [BoxShadow(color: tone.withValues(alpha: .55), blurRadius: context.px(12), spreadRadius: -context.px(2))] : null,
          border: Border.all(color: part.open ? AppColors.electricBlue : tone.withValues(alpha: part.empty ? .3 : .45), width: part.open ? 1.8 : 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (part.icon != null && !part.empty) ...[Icon(part.icon, size: context.px(9.5), color: ink), SizedBox(width: context.px(3))],
            Text(part.text, maxLines: 1, style: style),
            if (part.onClear != null)
              InkResponse(
                key: part.clearKey,
                radius: context.px(12),
                onTap: part.onClear,
                // Un área más grande que la ✕, para dedos grandes.
                child: Padding(
                  padding: context.pad(6, 5, 7, 5),
                  child: Icon(Icons.close_rounded, size: context.px(9), color: ink.withValues(alpha: .55)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
