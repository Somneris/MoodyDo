import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'leaf_logo.dart';

/// Destino de navegación principal.
class NavDestination {
  const NavDestination({required this.label, required this.icon, this.isBrand = false});

  final String label;
  final IconData icon;

  /// El destino central de inicio se dibuja con la hoja de la marca.
  final bool isBrand;
}

/// Barra inferior con forma curva y líneas de luz laterales, como en la
/// referencia. El destino central (MoodyDo) se eleva en un círculo luminoso
/// cuando está seleccionado.
class MoodyBottomNav extends StatelessWidget {
  const MoodyBottomNav({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    this.itemKeys = const [],
  });

  /// Claves opcionales del icono de cada destino (destinos de animación).
  final List<Key?> itemKeys;
  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CustomPaint(
      painter: _NavBackgroundPainter(moody),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 6, 12, math.max(bottom, 6)),
        child: Row(
          children: [
            for (var i = 0; i < destinations.length; i++)
              Expanded(
                child: _NavItem(
                  destination: destinations[i],
                  selected: i == selectedIndex,
                  onTap: () => onSelect(i),
                  iconKey: i < itemKeys.length ? itemKeys[i] : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Variante vertical para pantallas anchas.
class MoodySideNav extends StatelessWidget {
  const MoodySideNav({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    this.itemKeys = const [],
  });

  final List<Key?> itemKeys;
  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      width: 96,
      margin: const EdgeInsets.fromLTRB(16, 8, 0, 16),
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: AppSurfaces.raised(context, radius: 28, outlined: true, color: moody.surface),
      child: Column(
        children: [
          for (var i = 0; i < destinations.length; i++) ...[
            _NavItem(
              destination: destinations[i],
              selected: i == selectedIndex,
              onTap: () => onSelect(i),
              iconKey: i < itemKeys.length ? itemKeys[i] : null,
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
    this.iconKey,
  });

  final Key? iconKey;
  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    final color = selected ? moody.textPrimary : moody.textMuted;
    final Widget icon = destination.isBrand
        ? AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: selected
                    ? [const Color(0xFF3FA9C9), const Color(0xFF14506B)]
                    : [moody.surfaceRaised, moody.surfaceSunken],
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.cyan.withValues(alpha: 0.45),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: LeafLogo(size: 26, opacity: selected ? 1 : 0.7),
            ),
          )
        : AnimatedScale(
            scale: selected ? 1.08 : 1,
            duration: duration,
            child: Icon(
              destination.icon,
              size: 26,
              color: selected ? AppColors.cyan : moody.textMuted,
            ),
          );

    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      child: InkResponse(
        key: ValueKey('navigation-${destination.label}'),
        onTap: onTap,
        radius: 36,
        highlightColor: Colors.transparent,
        splashColor: AppColors.cyan.withValues(alpha: 0.1),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(key: iconKey, height: 40, child: Center(child: icon)),
              const SizedBox(height: 2),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: selected ? 18 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: AppColors.cyan,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavBackgroundPainter extends CustomPainter {
  const _NavBackgroundPainter(this.moody);

  final MoodyColors moody;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = 30.0;
    final body = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(radius),
      topRight: const Radius.circular(radius),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [moody.surfaceRaised, moody.surface],
        ).createShader(Offset.zero & size),
    );

    // Línea superior luminosa y ondas laterales.
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.cyan.withValues(alpha: moody.isDark ? 0.35 : 0.45);
    canvas.drawPath(
      Path()
        ..moveTo(0, radius)
        ..arcToPoint(const Offset(radius, 0), radius: const Radius.circular(radius))
        ..lineTo(size.width - radius, 0)
        ..arcToPoint(Offset(size.width, radius), radius: const Radius.circular(radius)),
      glow,
    );
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppColors.cyan.withValues(alpha: moody.isDark ? 0.22 : 0.3);
    for (var k = 0; k < 2; k++) {
      final dy = 18.0 + k * 10;
      canvas.drawPath(
        Path()
          ..moveTo(0, size.height * 0.45 + dy)
          ..quadraticBezierTo(size.width * 0.06, size.height * 0.2 + dy, size.width * 0.14, size.height + 4),
        wave,
      );
      canvas.drawPath(
        Path()
          ..moveTo(size.width, size.height * 0.45 + dy)
          ..quadraticBezierTo(size.width * 0.94, size.height * 0.2 + dy, size.width * 0.86, size.height + 4),
        wave,
      );
    }
  }

  @override
  bool shouldRepaint(_NavBackgroundPainter old) => old.moody != moody;
}
