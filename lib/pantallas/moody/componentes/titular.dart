// Qué hace: 1 · El texto grande de Moody, que cambia como una rueda, con su botón
//   «Ver».
// Usado por: pantallas/moody/pantallas/pantalla_moody.dart
// Depende de: comun/componentes/esfera_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/tema.dart,
//   servicios/vibracion.dart
import 'package:flutter/material.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/componentes/esfera_moody.dart';

class HomeHeadline {
  const HomeHeadline(this.id, this.spans, {this.tiny, this.see, this.onSee, this.tone = StageTone.blue, this.orb = OrbMood.rest, this.timer = false});

  final String id;
  final List<InlineSpan> spans;
  final String? tiny;
  final String? see;
  final VoidCallback? onSee;
  final StageTone tone;
  final OrbMood orb;
  final bool timer;
}

/// El texto grande. Cuando cambia, el viejo sube como una rueda y entra el nuevo.
class RollingHeadline extends StatelessWidget {
  const RollingHeadline({super.key, required this.head});

  final HomeHeadline head;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.duration(context, const Duration(milliseconds: 520)),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(alignment: Alignment.center, children: [...previous, ?current]),
    transitionBuilder: (child, animation) {
      final incoming = child.key == ValueKey(head.id);
      final slide = Tween<Offset>(begin: Offset(0, incoming ? .6 : -.6), end: Offset.zero).animate(animation);
      return ClipRect(
        child: SlideTransition(
          position: slide,
          child: FadeTransition(opacity: animation, child: child),
        ),
      );
    },
    child: Text.rich(
      TextSpan(children: head.spans),
      key: ValueKey(head.id),
      textAlign: TextAlign.center,
      style: headlineStyleOf(context).copyWith(color: Colors.white),
    ),
  );
}

class ActivityRef extends StatelessWidget {
  const ActivityRef({super.key, required this.text, required this.style, this.event, this.onBand = true});

  final String text;
  final TextStyle style;

  /// `true` evento, `false` tarea, `null` sin icono (horas, cantidades).
  final bool? event;
  final bool onBand;

  @override
  Widget build(BuildContext context) {
    final dark = context.moody.isDark;
    final color = onBand ? (dark ? const Color(0xFF9FC3FF) : const Color(0xFFC9DEFF)) : (dark ? const Color(0xFF8FB8FF) : const Color(0xFF1650C9));
    // En una sola línea, como `.ref` del artifact; si no cabe, se achica.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (event != null)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(event! ? Icons.calendar_today_rounded : Icons.check_rounded, size: (style.fontSize ?? 16) * .72, color: color),
            ),
          Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: style.copyWith(
              color: color,
              decoration: TextDecoration.underline,
              decorationColor: color.withValues(alpha: .55),
              decorationThickness: 1.6,
              shadows: onBand ? [Shadow(color: color.withValues(alpha: .55), blurRadius: 12)] : null,
            ),
          ),
        ],
      ),
    );
  }
}

class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: .2),
    shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: .35))),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap == null
          ? null
          : () {
              Haptics.selection();
              onTap!();
            },
      child: Padding(
        padding: context.pad(12, 4, 12, 4),
        child: Text(
          label,
          style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(10)),
        ),
      ),
    ),
  );
}

/// La línea de tiempo corta de R2 (se agota en 3 s).
class TimerLine extends StatelessWidget {
  const TimerLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: context.px(14)),
    child: SizedBox(
      width: context.px(110),
      height: 3,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: AppMotion.duration(context, const Duration(seconds: 3)),
        builder: (context, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Stack(
            children: [
              Container(color: Colors.white.withValues(alpha: .3)),
              FractionallySizedBox(
                widthFactor: v,
                child: Container(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// El titular del reposo (`.headline`: 21 px, interlineado 1,22).
TextStyle headlineStyleOf(BuildContext context) => AppText.headline.copyWith(fontSize: context.px(21), height: 1.22, fontWeight: FontWeight.w800);
