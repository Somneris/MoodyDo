import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'leaf_logo.dart';

/// Encabezado fijo: interruptor de tema (izquierda), marca o título de la
/// sección activa (centro) y acceso al perfil (derecha).
///
/// Las ranuras laterales tienen ancho fijo para que el título quede siempre
/// centrado; el título se deriva de [sectionTitle], que viene del mismo
/// índice que controla la navegación, por lo que no puede desincronizarse.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.sectionTitle,
    required this.isHome,
    required this.isDark,
    required this.onToggleTheme,
    required this.onProfile,
  });

  final String sectionTitle;
  final bool isHome;
  final bool isDark;
  final VoidCallback onToggleTheme;
  final VoidCallback onProfile;

  static const double height = 56;
  static const double _slot = 76;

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
              child: ThemeToggle(isDark: isDark, onTap: onToggleTheme),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppMotion.duration(
                context,
                const Duration(milliseconds: 260),
              ),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.center,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween(begin: 0.96, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: isHome
                  ? Row(
                      key: const ValueKey('active-section-Inicio'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'MoodyDo',
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                            style: AppText.brand.copyWith(color: moody.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const LeafLogo(size: 30),
                      ],
                    )
                  : Text(
                      sectionTitle,
                      key: ValueKey('active-section-$sectionTitle'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.brand.copyWith(
                        fontSize: 23,
                        color: moody.textPrimary,
                      ),
                    ),
            ),
          ),
          SizedBox(
            width: _slot,
            child: Align(
              alignment: Alignment.centerRight,
              child: _CircleButton(
                tooltip: 'Perfil',
                icon: Icons.person_outline_rounded,
                onTap: onProfile,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Píldora sol/luna. Muestra ambos símbolos y resalta el tema activo.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, required this.isDark, required this.onTap});

  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    return Tooltip(
      message: isDark ? 'Cambiar a tema claro' : 'Cambiar a tema oscuro',
      child: Semantics(
        button: true,
        toggled: isDark,
        label: 'Tema oscuro',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 70,
            height: 36,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: moody.surfaceSunken,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: moody.stroke),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  alignment: isDark ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: moody.surfaceRaised,
                      boxShadow: [BoxShadow(color: moody.shadow, offset: const Offset(0, 2))],
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Icon(
                        Icons.wb_sunny_rounded,
                        size: 17,
                        color: isDark ? moody.textMuted : AppColors.amber,
                      ),
                    ),
                    Expanded(
                      child: Icon(
                        Icons.nightlight_round,
                        size: 16,
                        color: isDark ? AppColors.cyan : moody.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: moody.surfaceSunken,
        shape: CircleBorder(side: BorderSide(color: moody.stroke)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 42,
            child: Icon(icon, color: moody.textPrimary, size: 23),
          ),
        ),
      ),
    );
  }
}
