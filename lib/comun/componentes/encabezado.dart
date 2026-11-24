// Qué hace: 0 · Encabezado (VS6): energía y racha a la izquierda, título al centro,
//   campana y cuenta a la derecha.
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: comun/componentes/anillo_de_energia.dart, comun/diseno/escala.dart,
//   comun/diseno/movimiento.dart, comun/diseno/tema.dart,
//   comun/navegacion/abrir_sesion_con_moody.dart, estado/controlador_de_la_app.dart
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import 'dart:math' as math;
import '../navegacion/abrir_sesion_con_moody.dart';
import '../diseno/movimiento.dart';
import '../../estado/controlador_de_la_app.dart' show EnergySpend;
import '../diseno/escala.dart';
import '../diseno/tema.dart';
import 'anillo_de_energia.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({super.key, required this.sectionTitle, required this.isHome, required this.streakDays, required this.onStreak, required this.onNotifications, this.notificationBadge = 0, this.energy, this.focus = false, this.onEnergy, this.spend, this.energyKey, this.onAccount, this.initial});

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

  /// Alto del encabezado (`.hdr`: 28 px más 7 y 4 de margen).
  static double heightOf(BuildContext context) => context.px(39);

  @override
  Widget build(BuildContext context) {
    const ink = Colors.white;
    // Mismo ancho a ambos lados para que el título quede centrado de verdad.
    final slot = context.px(76);
    return SizedBox(
      height: heightOf(context),
      child: Row(
        children: [
          SizedBox(
            width: slot,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onEnergy != null) ...[EnergyRing(energy: energy, focus: focus, onTap: onEnergy!, spend: spend, ringKey: energyKey, onBand: true), SizedBox(width: context.px(6))],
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
                  style: AppText.brand.copyWith(color: ink, fontSize: context.px(14)),
                ),
              ),
            ),
          ),
          SizedBox(
            width: slot,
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
                        child: SizedBox.square(
                          dimension: context.px(26),
                          child: Icon(Icons.notifications_none_rounded, color: ink, size: context.px(15)),
                        ),
                      ),
                    ),
                    if (notificationBadge > 0)
                      Positioned(
                        right: 4,
                        top: 4,
                        // Los toques pasan a la campana, también en teléfonos pequeños.
                        child: IgnorePointer(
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
                        width: context.px(24),
                        height: context.px(24),
                        margin: EdgeInsets.only(left: context.px(4)),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: .2),
                          border: Border.all(color: Colors.white.withValues(alpha: .3)),
                        ),
                        child: Text(
                          (initial ?? '').isEmpty ? '·' : initial!,
                          style: AppText.pill.copyWith(color: ink, fontSize: context.px(10)),
                        ),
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

class _StreakPillState extends State<StreakPill> with TickerProviderStateMixin {
  /// Los días que se muestran: esperan a que termine la animación de la energía.
  late int _shown = widget.days;
  late final AnimationController _bump = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    holdCelebrations.addListener(_update);
    streakReleased.addListener(_update);
  }

  @override
  void didUpdateWidget(StreakPill old) {
    super.didUpdateWidget(old);
    if (old.days != widget.days) _update(build: false);
  }

  void _update({bool build = true}) {
    if (!mounted || _shown == widget.days || (holdCelebrations.value && !streakReleased.value)) return;
    final up = widget.days > _shown;
    _shown = widget.days;
    if (up && !MediaQuery.disableAnimationsOf(context)) _bump.forward(from: 0);
    _flicker();
    if (build) setState(() {});
  }

  late final AnimationController _flick = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _flicker();
  }

  void _flicker() {
    final animate = _shown > 0 && MotionScope.ambientOf(context);
    if (animate && !_flick.isAnimating) {
      _flick.repeat(reverse: true);
    } else if (!animate) {
      _flick.stop();
    }
  }

  @override
  void dispose() {
    holdCelebrations.removeListener(_update);
    streakReleased.removeListener(_update);
    _bump.dispose();
    _flick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = _shown > 0;
    return Tooltip(
      message: 'Racha de constancia: ${widget.days} ${widget.days == 1 ? 'día' : 'días'}',
      child: InkWell(
        key: const ValueKey('header-streak'),
        borderRadius: BorderRadius.circular(99),
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _bump,
          builder: (context, child) {
            final t = Curves.easeInOut.transform(_bump.value);
            final glow = math.sin(math.pi * t);
            return DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                boxShadow: glow <= 0
                    ? null
                    : [
                        BoxShadow(
                          color: AppColors.flame.withValues(alpha: .9 * glow),
                          blurRadius: 26 * glow,
                          spreadRadius: 4 * glow,
                        ),
                      ],
              ),
              child: Transform.scale(scale: 1 + .28 * glow, child: child),
            );
          },
          child: Container(
            height: context.px(26),
            padding: context.pad(5, 0, 8, 0),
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
                    size: context.px(13),
                    color: on ? const Color(0xFFFFA040) : Colors.white.withValues(alpha: .45),
                    shadows: on ? const [Shadow(color: Color(0xFFFF8A28), blurRadius: 8)] : null,
                  ),
                ),
                SizedBox(width: context.px(2)),
                Text(
                  '$_shown',
                  maxLines: 1,
                  style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(11.5)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
