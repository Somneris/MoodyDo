// Qué hace: 9 · La ventana de la racha: aparece con lo primero que se completa en
//   el día.
// Usado por: comun/navegacion/flujos.dart,
//   pantallas/progreso/componentes/aviso_de_logro.dart
// Depende de: algoritmo/racha_y_logros.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   pantallas/progreso/componentes/icono_brillante.dart, servicios/sonidos.dart,
//   servicios/vibracion.dart
import 'icono_brillante.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../algoritmo/racha_y_logros.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../servicios/sonidos.dart';

/// Lo primero que se completa en el día enciende la racha: una ventana que no
/// se puede pasar por alto, con su sonido.
Future<void> showStreakOfTheDay(BuildContext context, StreakSummary streak) {
  Haptics.success();
  unawaited(Sounds.play(AppSound.streak));
  final days = streak.currentStreak;
  final (title, text) = days <= 1
      ? ('¡Encendiste tu racha!', 'Hoy ya cuenta. Mañana, con una sola actividad, la sigues.')
      : days >= streak.bestStreak && days > 2
      ? ('¡Tu mejor racha!', 'Nunca habías llevado tantos días seguidos.')
      : ('¡Seguiste tu racha!', 'Un día más completando lo que te propones.');
  return showCelebration<void>(
    context,
    key: const ValueKey('streak-of-the-day'),
    color: AppColors.flame,
    icon: Icons.local_fire_department_rounded,
    flame: true,
    children: (context) {
      final moody = context.moody;
      return [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: days > 0 ? days - 1.0 : 0, end: days.toDouble()),
          duration: AppMotion.duration(context, const Duration(milliseconds: 900)),
          curve: const Interval(.4, 1, curve: Curves.easeOutBack),
          builder: (context, value, _) => Text(
            '${value.round()}',
            style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: context.px(44), height: 1, fontWeight: FontWeight.w900),
          ),
        ),
        Text(
          days == 1 ? 'día de racha' : 'días de racha',
          style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10.5)),
        ),
        SizedBox(height: context.px(10)),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(17), fontWeight: FontWeight.w800),
        ),
        SizedBox(height: context.px(4)),
        Text(
          text,
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11)),
        ),
        SizedBox(height: context.px(14)),
        SizedBox(
          width: double.infinity,
          child: MoodyButton(key: const ValueKey('streak-continue'), label: '¡Vamos!', color: AppColors.flame, celebrate: true, onPressed: () => Navigator.pop(context)),
        ),
      ];
    },
  );
}

/// La ventana de celebrar: su luz, su icono que brilla y lo que se diga.
Future<T?> showCelebration<T>(BuildContext context, {required Key key, required Color color, required IconData icon, required List<Widget> Function(BuildContext context) children, bool flame = false}) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: .55),
      transitionDuration: AppMotion.duration(context, const Duration(milliseconds: 420)),
      pageBuilder: (context, _, _) => Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: context.px(26)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              key: key,
              color: MoodySurface.card(context),
              borderRadius: BorderRadius.circular(context.px(26)),
              clipBehavior: Clip.antiAlias,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color.withValues(alpha: context.moody.isDark ? .34 : .24), color.withValues(alpha: 0)],
                    stops: const [0, .75],
                  ),
                ),
                child: SingleChildScrollView(
                  padding: context.pad(18, 14, 18, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlowingIcon(icon: icon, color: color, size: context.px(58), flame: flame),
                      ...children(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, animation, _, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: .8, end: 1).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn)),
          child: child,
        ),
      ),
    );
