import 'package:flutter/material.dart';

import '../algorithm/greeting_engine.dart';
import '../theme/app_theme.dart';

/// Frase de ánimo bajo la esfera, con el subrayado luminoso de la
/// referencia. La frase depende del contexto del día y de [seed]; cambia
/// solo cuando cambia la semilla (al tocar la esfera), no en cada
/// reconstrucción ni al volver a la sección.
class GreetingHeader extends StatelessWidget {
  const GreetingHeader({
    super.key,
    required this.context_,
    this.seed = 0,
    this.name,
  });

  final DayContext context_;
  final int seed;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final phrase = GreetingEngine.pick(context_, seed: seed, name: name);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wb_sunny_rounded, color: AppColors.amber, size: 24),
            const SizedBox(width: 10),
            Flexible(
              child: AnimatedSwitcher(
                duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.25),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: Text(
                  phrase,
                  key: ValueKey(phrase),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.headline.copyWith(fontSize: 21, color: moody.textPrimary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: 96,
          height: 3,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: LinearGradient(
              colors: [
                AppColors.leaf.withValues(alpha: 0),
                AppColors.leaf,
                AppColors.cyan.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
