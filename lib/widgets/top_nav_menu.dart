import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class TopNavMenu extends StatelessWidget {
  const TopNavMenu({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.onProfileTap,
    required this.onBack,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onProfileTap;
  final VoidCallback onBack;

  static const _sections = [
    (label: 'Favoritos', icon: Icons.local_fire_department_rounded),
    (label: 'Inicio', icon: Icons.home_rounded),
    (label: 'Calendario', icon: Icons.calendar_month_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final section =
        _sections[selectedIndex.clamp(0, _sections.length - 1).toInt()];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (selectedIndex == 1)
                  const Icon(
                    Icons.eco_rounded,
                    color: AppColors.greenDeep,
                    size: 22,
                  )
                else
                  IconButton(
                    tooltip: 'Volver a Inicio',
                    onPressed: onBack,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                if (selectedIndex == 1) const SizedBox(width: 8),
                Text('MoodyDo', style: AppText.pill),
                const Spacer(),
                AnimatedSwitcher(
                  duration: duration,
                  child: Text(
                    section.label,
                    key: ValueKey('active-section-${section.label}'),
                    style: AppText.cardTitle.copyWith(fontSize: 16),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Disponibilidad del perfil',
                  onPressed: onProfileTap,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.person_outline_rounded),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Container(
              height: 44,
              padding: const EdgeInsets.all(3),
              decoration: AppSurfaces.raised(context, radius: 14, depth: 3),
              child: Row(
                children: List.generate(_sections.length, (index) {
                  final item = _sections[index];
                  return Expanded(
                    child: _NavigationItem(
                      label: item.label,
                      icon: item.icon,
                      selected: selectedIndex == index,
                      duration: duration,
                      onTap: () => onSelect(index),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('navigation-$label'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: selected ? colors.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 19,
                color: selected ? colors.primary : colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
