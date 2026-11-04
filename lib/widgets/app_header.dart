// Qué hace: encabezado fijo: racha y energía estimada a la izquierda, identidad
//   de MoodyDo al centro y notificaciones a la derecha.
// Usado por: screens/shell_screen.dart
// Depende de: theme/app_theme.dart, widgets/leaf_logo.dart
// Notas: las ranuras laterales miden igual para que la identidad quede centrada.
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'leaf_logo.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.sectionTitle,
    required this.isHome,
    required this.streakDays,
    required this.energy,
    required this.onStreak,
    required this.onEnergy,
    required this.onNotifications,
    this.notificationBadge = 0,
  });

  /// Sección activa; deriva del mismo índice que la navegación.
  final String sectionTitle;
  final bool isHome;
  final int streakDays;

  /// Energía estimada (0–100) o `null` si aún no hay datos.
  final double? energy;
  final VoidCallback onStreak;
  final VoidCallback onEnergy;
  final VoidCallback onNotifications;

  /// Avisos programados pendientes (se muestra como punto).
  final int notificationBadge;

  static const double height = 56;
  static const double _slot = 104;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(
            width: _slot,
            child: Row(
              children: [
                _Indicator(
                  key: const ValueKey('header-streak'),
                  tooltip: 'Racha de constancia: $streakDays ${streakDays == 1 ? 'día' : 'días'}',
                  icon: Icons.local_fire_department_rounded,
                  color: AppColors.flame,
                  value: '$streakDays',
                  onTap: onStreak,
                ),
                _Indicator(
                  key: const ValueKey('energy-input'),
                  tooltip: energy == null ? 'Energía estimada: sin datos' : 'Energía estimada: ${energy!.round()} %',
                  icon: Icons.bolt_rounded,
                  color: AppColors.leafDeep,
                  value: energy == null ? '–' : '${energy!.round()}',
                  onTap: onEnergy,
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              key: ValueKey('active-section-$sectionTitle'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const LeafLogo(size: 24),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    'MoodyDo',
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: AppText.brand.copyWith(color: moody.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: _slot,
            child: Align(
              alignment: Alignment.centerRight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Tooltip(
                    message: 'Notificaciones',
                    child: InkResponse(
                      radius: 24,
                      onTap: onNotifications,
                      child: SizedBox.square(
                        dimension: 42,
                        child: Icon(Icons.notifications_none_rounded, color: moody.textPrimary, size: 25),
                      ),
                    ),
                  ),
                  if (notificationBadge > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(color: AppColors.leaf, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.value,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            Text(
              value,
              maxLines: 1,
              style: AppText.pill.copyWith(color: context.moody.textPrimary),
            ),
          ],
        ),
      ),
    ),
  );
}
