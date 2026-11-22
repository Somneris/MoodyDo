// Qué hace: 0 · La navegación flotante: Agenda, Moody y Progreso.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart
// Depende de: pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'escala.dart';
import 'tema.dart';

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
    return Padding(
      padding: EdgeInsets.fromLTRB(context.px(8), context.px(5), context.px(8), math.max(bottom, context.px(6))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.px(22)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: (moody.isDark ? const Color(0xFF10141C) : const Color(0xFFECEFF4)).withValues(alpha: .82),
              borderRadius: BorderRadius.circular(context.px(22)),
              border: Border.all(color: Colors.white.withValues(alpha: moody.isDark ? .06 : .5)),
            ),
            padding: context.pad(10, 6, 10, 7),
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
    final color = selected ? moody.textPrimary : moody.textMuted;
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
          padding: EdgeInsets.symmetric(vertical: context.px(2)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutBack,
                key: iconKey,
                padding: EdgeInsets.symmetric(horizontal: context.px(12), vertical: context.px(1)),
                child: destination.isBrand
                    ? _OrbDot(selected: selected)
                    : Icon(destination.icon, color: color, size: context.px(16)),
              ),
              SizedBox(height: context.px(3)),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: AppText.caption.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontSize: context.px(9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El icono de Moody: una pequeña esfera de luz; brilla cuando está activa.
class _OrbDot extends StatelessWidget {
  const _OrbDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: selected ? 1 : .55,
    duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
    child: Container(
      width: context.px(18),
      height: context.px(18),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(center: Alignment(-.3, -.3), colors: [Colors.white, Color(0xFF2D7CFF), Color(0x002D7CFF)], stops: [0, .55, .75]),
        boxShadow: selected ? [BoxShadow(color: const Color(0xFF2D7CFF).withValues(alpha: .7), blurRadius: 12)] : null,
      ),
    ),
  );
}
