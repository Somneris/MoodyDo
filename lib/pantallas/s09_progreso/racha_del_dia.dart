// Qué hace: 9 · La ventana de la racha: aparece con lo primero que se completa en
//   el día.
// Usado por: pantallas/flujos.dart
// Depende de: algorithm/streak_calculator.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s09_progreso/indicadores.dart, pantallas/s12_identidad/sonidos.dart,
//   services/haptics.dart
import 'dart:async';

import 'package:flutter/material.dart';

import '../../algorithm/streak_calculator.dart';
import '../../services/haptics.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s12_identidad/sonidos.dart';
import 'indicadores.dart' show GlowingIcon;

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
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar',
    barrierColor: Colors.black.withValues(alpha: .55),
    transitionDuration: AppMotion.duration(context, const Duration(milliseconds: 420)),
    pageBuilder: (context, _, _) {
      final moody = context.moody;
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: context.px(26)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              key: const ValueKey('streak-of-the-day'),
              color: Superficie.de(context),
              borderRadius: BorderRadius.circular(context.px(26)),
              clipBehavior: Clip.antiAlias,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.flame.withValues(alpha: moody.isDark ? .34 : .24), AppColors.flame.withValues(alpha: 0)],
                    stops: const [0, .75],
                  ),
                ),
                child: Padding(
                  padding: context.pad(18, 14, 18, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlowingIcon(icon: Icons.local_fire_department_rounded, color: AppColors.flame, size: context.px(58), flame: true),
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
                        child: MoodyButton(key: const ValueKey('streak-continue'), label: '¡Vamos!', glow: AppColors.flame, onPressed: () => Navigator.pop(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: .8, end: 1).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn)),
        child: child,
      ),
    ),
  );
}
