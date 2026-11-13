// Qué hace: Insignia «Moody» (hojita y texto) que marca lo propio del algoritmo y,
//   al tocarla, explica cómo funciona esa parte.
// Usado por: screens/profile_screen.dart, widgets/moody_dialogs.dart,
//   widgets/recommendation_panel.dart, widgets/task_sheets.dart
// Depende de: algorithm/algorithm_topics.dart, theme/app_theme.dart,
//   widgets/leaf_logo.dart, widgets/sheets.dart
// Notas: Lo complementario (intérprete, notificaciones, racha) no la lleva.
import 'package:flutter/material.dart';

import '../algorithm/algorithm_topics.dart';
import '../theme/app_theme.dart';
import 'leaf_logo.dart';
import 'sheets.dart';

/// Insignia «Moody»: marca lo que es propio del algoritmo. Al tocarla explica
/// cómo funciona eso dentro de la lógica heurística y cómo comprobarlo.
class MoodyBadge extends StatelessWidget {
  const MoodyBadge({super.key, required this.topic, this.compact = false});

  final AlgorithmTopic topic;

  /// Solo la hojita, para espacios pequeños.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Tooltip(
      message: 'Esto es del algoritmo: ${topicText(topic).title}',
      child: InkWell(
        key: ValueKey('moody-badge-${topic.name}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => showMoodyTopic(context, topic),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 7, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.leaf.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LeafLogo(size: 13),
              if (!compact) ...[
                const SizedBox(width: 3),
                Text('Moody', style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 11, fontWeight: FontWeight.w800)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ventana breve con qué hace, qué regla aplica y cómo comprobarlo.
Future<void> showMoodyTopic(BuildContext context, AlgorithmTopic topic) {
  final text = topicText(topic);
  return showMoodyDialog<void>(
    context,
    maxWidth: 420,
    builder: (dialogContext) {
      final moody = dialogContext.moody;
      Widget block(IconData icon, String label, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.leafDeep),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
                  Text(body, style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 14)),
                ],
              ),
            ),
          ],
        ),
      );
      return SheetScaffold(
        title: text.title,
        children: [
          Container(
            key: const ValueKey('moody-topic'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                block(Icons.lightbulb_outline_rounded, 'Qué hago', text.what),
                block(Icons.rule_rounded, 'La regla', text.rule),
                block(Icons.fact_check_outlined, 'Compruébalo', text.check),
              ],
            ),
          ),
        ],
      );
    },
  );
}
