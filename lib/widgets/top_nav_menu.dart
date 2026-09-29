import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Menú superior flotante de 3 secciones (Favoritos | Home | Calendario)
/// más un acceso directo a favoritos y otro a búsqueda a los costados.
/// `selectedIndex` referencia el PageView central (0 = favoritos,
/// 1 = home, 2 = calendario). Tocar un icono navega con animación;
/// deslizar la pantalla completa también cambia este índice (ver
/// HomeScreen), así ambos quedan sincronizados.
class TopNavMenu extends StatelessWidget {
  const TopNavMenu({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.onSearchTap,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onSearchTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _RoundGlassButton(
          icon: Icons.star_border_rounded,
          highlighted: false,
          onTap: () => onSelect(0),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GlassCard(
            borderRadius: 30,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _PillIcon(
                  icon: Icons.star_border_rounded,
                  selected: selectedIndex == 0,
                  onTap: () => onSelect(0),
                ),
                _PillIcon(
                  icon: Icons.home_rounded,
                  selected: selectedIndex == 1,
                  onTap: () => onSelect(1),
                ),
                _PillIcon(
                  icon: Icons.calendar_month_rounded,
                  selected: selectedIndex == 2,
                  onTap: () => onSelect(2),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        _RoundGlassButton(
          icon: Icons.search_rounded,
          highlighted: false,
          onTap: onSearchTap,
        ),
      ],
    );
  }
}

class _PillIcon extends StatelessWidget {
  const _PillIcon({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: selected ? AppGradients.blueGreen : null,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.blue.withValues(alpha: 0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Icon(
          icon,
          color: selected ? Colors.white : AppColors.textSecondary,
          size: 22,
        ),
      ),
    );
  }
}

class _RoundGlassButton extends StatelessWidget {
  const _RoundGlassButton({
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        borderRadius: 30,
        padding: const EdgeInsets.all(12),
        child: Icon(
          icon,
          size: 22,
          color: highlighted ? AppColors.blue : AppColors.textSecondary,
        ),
      ),
    );
  }
}
