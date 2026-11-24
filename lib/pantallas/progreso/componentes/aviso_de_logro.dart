// Qué hace: 9 · La celebración de un logro, con su sonido.
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: algoritmo/racha_y_logros.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart,
//   servicios/sonidos.dart, servicios/vibracion.dart
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../algoritmo/racha_y_logros.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import 'ventana_racha_del_dia.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';
import '../../../servicios/sonidos.dart';

/// La ventana de un logro, igual a la de la racha. Devuelve `true` si se quiere
/// ver la lista de logros.
Future<bool> showAchievement(BuildContext context, Achievement achievement) async {
  Haptics.success();
  unawaited(Sounds.play(AppSound.streak));
  final open = await showCelebration<bool>(
    context,
    key: const ValueKey('achievement-celebration'),
    color: AppColors.amber,
    icon: Icons.emoji_events_rounded,
    children: (context) {
      final moody = context.moody;
      return [
        Text(
          '¡LOGRO DESBLOQUEADO!',
          style: AppText.caption.copyWith(color: AppColors.amber, fontWeight: FontWeight.w900, letterSpacing: context.px(.8), fontSize: context.px(9.5)),
        ),
        SizedBox(height: context.px(4)),
        Text(
          achievement.title,
          textAlign: TextAlign.center,
          style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(19), fontWeight: FontWeight.w800),
        ),
        SizedBox(height: context.px(4)),
        Text(
          achievement.description,
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11)),
        ),
        SizedBox(height: context.px(14)),
        SizedBox(
          width: double.infinity,
          child: MoodyButton(key: const ValueKey('achievement-close'), label: '¡Genial!', color: const Color(0xFFFF8A1F), celebrate: true, onPressed: () => Navigator.pop(context, false)),
        ),
        MoodyButton.link(key: const ValueKey('achievement-open'), label: 'Ver mis logros', onPressed: () => Navigator.pop(context, true)),
      ];
    },
  );
  return open == true;
}
