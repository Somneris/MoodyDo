// Qué hace: Encabezado fijo: racha a la izquierda, nombre al centro (se reduce sin
//   cortarse) y notificaciones con su contador a la derecha.
// Usado por: screens/shell_screen.dart
// Depende de: theme/app_theme.dart, widgets/leaf_logo.dart
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'leaf_logo.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.sectionTitle,
    required this.isHome,
    required this.streakDays,
    required this.onStreak,
    required this.onNotifications,
    this.notificationBadge = 0,
  });

  /// Sección activa; deriva del mismo índice que la navegación.
  final String sectionTitle;
  final bool isHome;
  final int streakDays;
  final VoidCallback onStreak;
  final VoidCallback onNotifications;

  /// Notificaciones sin leer (se muestra como punto).
  final int notificationBadge;

  static const double height = 52;

  /// Mismo ancho a ambos lados para que el nombre quede centrado.
  static const double _slot = 64;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(
            width: _slot,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _Indicator(
                key: const ValueKey('header-streak'),
                tooltip: 'Racha de constancia: $streakDays ${streakDays == 1 ? 'día' : 'días'}',
                icon: Icons.local_fire_department_rounded,
                color: AppColors.flame,
                value: '$streakDays',
                onTap: onStreak,
              ),
            ),
          ),
          Expanded(
            child: Center(
              key: ValueKey('active-section-$sectionTitle'),
              // Se reduce en pantallas estrechas en vez de cortarse.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LeafLogo(key: ValueKey('header-leaf'), size: 28),
                    const SizedBox(width: 6),
                    Text('MoodyDo', maxLines: 1, style: AppText.brand.copyWith(color: moody.textPrimary)),
                  ],
                ),
              ),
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
                      right: 6,
                      top: 6,
                      child: Container(
                        key: const ValueKey('notifications-badge'),
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          notificationBadge > 9 ? '9+' : '$notificationBadge',
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                        ),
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
