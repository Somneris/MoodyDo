import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Estado de sincronización en Perfil. Hasta configurar Firebase los datos
/// viven solo en este dispositivo.
class SyncSection extends StatelessWidget {
  const SyncSection({super.key});

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return MoodyCard(
      child: Row(
        children: [
          const IconBubble(icon: Icons.phone_android_rounded, color: AppColors.cyan),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Solo en este dispositivo', style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
                const SizedBox(height: 2),
                Text(
                  'Tus datos se guardan localmente.',
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
