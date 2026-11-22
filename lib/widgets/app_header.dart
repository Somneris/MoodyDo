// Qué hace: Encabezado fijo: energía y racha juntas a la izquierda, el título de la
//   sección centrado y la campana y el perfil a la derecha.
// Usado por: screens/shell_screen.dart
// Depende de: motion/motion.dart, state/app_controller.dart, theme/app_theme.dart,
//   widgets/energy_ring.dart
// Notas: Va sobre la franja de color, así que su texto es blanco en los dos temas.
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../state/app_controller.dart' show EnergySpend;
import '../theme/app_theme.dart';
import 'energy_ring.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.sectionTitle,
    required this.isHome,
    required this.streakDays,
    required this.onStreak,
    required this.onNotifications,
    this.notificationBadge = 0,
    this.energy,
    this.focus = false,
    this.onEnergy,
    this.spend,
    this.energyKey,
    this.onAccount,
    this.initial,
  });

  /// Energía de ahora y si está en modo Focus.
  final double? energy;
  final bool focus;
  final VoidCallback? onEnergy;
  final ValueListenable<EnergySpend?>? spend;
  final GlobalKey? energyKey;

  /// Sección activa; deriva del mismo índice que la navegación.
  final String sectionTitle;
  final bool isHome;
  final int streakDays;
  final VoidCallback onStreak;
  final VoidCallback onNotifications;

  /// Abre «Cuenta y ajustes».
  final VoidCallback? onAccount;

  /// Inicial del nombre para el botón del perfil.
  final String? initial;

  /// Notificaciones sin leer (se muestra como punto).
  final int notificationBadge;

  static const double height = 52;

  /// Mismo ancho a ambos lados para que el título quede centrado de verdad.
  static const double _slot = 112;

  @override
  Widget build(BuildContext context) {
    const ink = Colors.white;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(
            width: _slot,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onEnergy != null) ...[
                      EnergyRing(energy: energy, focus: focus, onTap: onEnergy!, spend: spend, ringKey: energyKey, onBand: true),
                      const SizedBox(width: 6),
                    ],
                    StreakPill(days: streakDays, onTap: onStreak),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              key: ValueKey('active-section-$sectionTitle'),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isHome ? 'MoodyDo' : sectionTitle,
                  key: const ValueKey('header-title'),
                  maxLines: 1,
                  style: AppText.brand.copyWith(color: ink, fontSize: 19),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _slot,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Tooltip(
                      message: 'Notificaciones',
                      child: InkResponse(
                        radius: 22,
                        onTap: onNotifications,
                        child: const SizedBox.square(dimension: 38, child: Icon(Icons.notifications_none_rounded, color: ink, size: 23)),
                      ),
                    ),
                    if (notificationBadge > 0)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Container(
                          key: const ValueKey('notifications-badge'),
                          constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(color: AppColors.amber, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            notificationBadge > 9 ? '9+' : '$notificationBadge',
                            textAlign: TextAlign.center,
                            style: AppText.caption.copyWith(color: const Color(0xFF10141C), fontSize: 10, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                  ],
                ),
                if (onAccount != null)
                  Tooltip(
                    message: 'Cuenta y ajustes',
                    child: InkResponse(
                      key: const ValueKey('header-account'),
                      radius: 22,
                      onTap: onAccount,
                      child: Container(
                        width: 30,
                        height: 30,
                        margin: const EdgeInsets.only(left: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .2), border: Border.all(color: Colors.white.withValues(alpha: .3))),
                        child: Text((initial ?? '').isEmpty ? '·' : initial!, style: AppText.pill.copyWith(color: ink, fontSize: 13)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// La racha: la llama, que brilla y se mueve, con el número al lado.
/// En 0 queda gris y quieta.
class StreakPill extends StatefulWidget {
  const StreakPill({super.key, required this.days, required this.onTap});

  final int days;
  final VoidCallback onTap;

  @override
  State<StreakPill> createState() => _StreakPillState();
}

class _StreakPillState extends State<StreakPill> with SingleTickerProviderStateMixin {
  late final AnimationController _flick = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = widget.days > 0 && MotionScope.ambientOf(context);
    if (animate && !_flick.isAnimating) {
      _flick.repeat(reverse: true);
    } else if (!animate) {
      _flick.stop();
    }
  }

  @override
  void dispose() {
    _flick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.days > 0;
    return Tooltip(
      message: 'Racha de constancia: ${widget.days} ${widget.days == 1 ? 'día' : 'días'}',
      child: InkWell(
        key: const ValueKey('header-streak'),
        borderRadius: BorderRadius.circular(99),
        onTap: widget.onTap,
        child: Container(
          height: 28,
          padding: const EdgeInsets.fromLTRB(6, 0, 9, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: Colors.white.withValues(alpha: .16),
            border: Border.all(color: Colors.white.withValues(alpha: .28)),
            boxShadow: on ? [BoxShadow(color: AppColors.flame.withValues(alpha: .45), blurRadius: 14, spreadRadius: -4)] : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _flick,
                builder: (context, child) => Transform.rotate(
                  angle: -.07 * _flick.value,
                  alignment: Alignment.bottomCenter,
                  child: Transform.scale(scale: 1 + .1 * _flick.value, alignment: Alignment.bottomCenter, child: child),
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  size: 17,
                  color: on ? const Color(0xFFFFA040) : Colors.white.withValues(alpha: .45),
                  shadows: on ? const [Shadow(color: Color(0xFFFF8A28), blurRadius: 8)] : null,
                ),
              ),
              const SizedBox(width: 2),
              Text('${widget.days}', maxLines: 1, style: AppText.pill.copyWith(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}
