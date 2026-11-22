// Qué hace: 9 · La celebración de un logro, con su sonido.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart
// Depende de: algorithm/streak_calculator.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s12_identidad/sonidos.dart,
//   services/haptics.dart
import 'dart:async';

import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../algorithm/streak_calculator.dart';
import '../../services/haptics.dart';
import '../s12_identidad/sonidos.dart';
import '../s00_lenguaje_visual/tema.dart';

/// Aviso destacado de un logro recién desbloqueado: aparece con un rebote y
/// ofrece cerrarlo o ver los logros. No bloquea el resto de la pantalla.
class AchievementCelebration extends StatefulWidget {
  const AchievementCelebration({super.key, required this.achievement, required this.onClose, required this.onOpen});

  final Achievement achievement;
  final VoidCallback onClose;
  final VoidCallback onOpen;

  @override
  State<AchievementCelebration> createState() => _AchievementCelebrationState();
}

class _AchievementCelebrationState extends State<AchievementCelebration> {
  @override
  void initState() {
    super.initState();
    Haptics.success();
    unawaited(Sounds.play(AppSound.streak));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return TweenAnimationBuilder<double>(
      key: ValueKey('achievement-${widget.achievement.id}'),
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.duration(context, const Duration(milliseconds: 520)),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.85 + 0.15 * value, child: child),
      ),
      child: Material(
        key: const ValueKey('achievement-celebration'),
        elevation: 8,
        shadowColor: AppColors.amber.withValues(alpha: 0.4),
        color: moody.surface,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [AppColors.amber.withValues(alpha: 0.9), AppColors.flame]),
                    ),
                    child: const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 30),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('¡Logro desbloqueado!', style: AppText.caption.copyWith(color: AppColors.flame, fontWeight: FontWeight.w800)),
                        Text(widget.achievement.title, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(11.2))),
                        Text(widget.achievement.description, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9))),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(key: const ValueKey('achievement-close'), onPressed: widget.onClose, child: const Text('Cerrar')),
                  FilledButton.tonal(key: const ValueKey('achievement-open'), onPressed: widget.onOpen, child: const Text('Ver logros')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
