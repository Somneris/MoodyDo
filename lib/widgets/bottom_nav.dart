// Qué hace: navegación inferior con tres destinos: Calendario, MoodyDo (Inicio)
//   y Perfil, este último abajo a la derecha.
// Usado por: screens/shell_screen.dart
// Depende de: theme/app_theme.dart, widgets/leaf_logo.dart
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
    return Container(
      decoration: BoxDecoration(
        color: moody.surface,
        border: Border(top: BorderSide(color: moody.stroke)),
      ),
      padding: EdgeInsets.fromLTRB(12, 6, 12, math.max(bottom, 6)),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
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

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final Key? iconKey;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = selected ? AppColors.electricBlue : moody.textMuted;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 200));
    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('navigation-${destination.label}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutBack,
                key: iconKey,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                decoration: BoxDecoration(
                  color: selected ? AppColors.electricBlue.withValues(alpha: 0.12) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: destination.isBrand
                    ? const LeafLogo(size: 26)
                    : Icon(destination.icon, color: color, size: 26),
              ),
              const SizedBox(height: 2),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: AppText.caption.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
