// Qué hace: 0 · La navegación flotante: Agenda, Moody y Progreso.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart
// Depende de: pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/esfera.dart,
//   pantallas/s00_lenguaje_visual/movimiento.dart,
//   pantallas/s00_lenguaje_visual/tema.dart
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'escala.dart';
import 'esfera.dart';
import 'movimiento.dart';
import 'tema.dart';

/// Destino de navegación principal.
class NavDestination {
  const NavDestination({required this.label, required this.icon, this.isBrand = false});

  final String label;
  final IconData icon;

  /// El destino central: la esfera con la hoja, como el icono de la app.
  final bool isBrand;
}

/// La píldora que flota abajo: el contenido pasa por detrás, desenfocado.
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

  static double _pill(BuildContext context) => context.px(45);

  /// Lo que la esfera sobresale de la píldora.
  static double _rise(BuildContext context) => context.px(9);

  static double _margin(BuildContext context) => math.max(MediaQuery.viewPaddingOf(context).bottom * .7, context.px(8));

  /// Lo que ocupa desde el borde de abajo: las páginas dejan este espacio al
  /// final y la barra de escribir se apoya encima.
  static double spaceOf(BuildContext context) => _pill(context) + _margin(context) + context.px(5);

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final dark = moody.isDark;
    final pill = _pill(context);
    final rise = _rise(context);
    final radius = BorderRadius.circular(pill / 2);
    return Padding(
      padding: EdgeInsets.fromLTRB(context.px(14), 0, context.px(14), _margin(context)),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SizedBox(
            height: pill + rise,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: pill,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: dark ? .5 : .10), blurRadius: 28, offset: const Offset(0, 10)),
                        BoxShadow(color: AppColors.electricBlue.withValues(alpha: dark ? .16 : .10), blurRadius: 34, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: radius,
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: radius,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: dark
                                  ? [const Color(0xFF232B3A).withValues(alpha: .78), const Color(0xFF10151F).withValues(alpha: .78)]
                                  : [Colors.white.withValues(alpha: .92), Colors.white.withValues(alpha: .74)],
                            ),
                            border: Border.all(color: Colors.white.withValues(alpha: dark ? .10 : .9)),
                          ),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final slot = box.maxWidth / destinations.length;
                              final width = math.min(slot - context.px(8), context.px(66));
                              // El indicador se desliza hasta el destino.
                              return Stack(
                                children: [
                                  AnimatedPositioned(
                                    duration: AppMotion.duration(context, const Duration(milliseconds: 460)),
                                    curve: Curves.easeOutBack,
                                    left: slot * selectedIndex + (slot - width) / 2,
                                    width: width,
                                    top: context.px(5),
                                    bottom: context.px(5),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(pill),
                                        color: AppColors.electricBlue.withValues(alpha: destinations[selectedIndex].isBrand ? 0 : (dark ? .24 : .10)),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, destination) in destinations.indexed)
                        Expanded(
                          child: SizedBox(
                            height: destination.isBrand ? pill + rise : pill,
                            child: _NavItem(
                              destination: destination,
                              selected: i == selectedIndex,
                              onTap: () => onSelect(i),
                              iconKey: i < itemKeys.length ? itemKeys[i] : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.destination, required this.selected, required this.onTap, this.iconKey});

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final Key? iconKey;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final blue = moody.isDark ? const Color(0xFF8FB8FF) : AppColors.electricBlue;
    final color = selected ? (destination.isBrand ? moody.textPrimary : blue) : moody.textSecondary;
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: AnimatedDefaultTextStyle(
        duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
        style: DefaultTextStyle.of(context).style.merge(AppText.caption).copyWith(color: color, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, fontSize: context.px(8.6), height: 1.15),
        child: Text(destination.label, maxLines: 1, softWrap: false),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('navigation-${destination.label}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: destination.isBrand
            ? Column(
                children: [
                  Expanded(
                    child: _BrandButton(key: iconKey, selected: selected),
                  ),
                  SizedBox(height: context.px(11), child: Center(child: label)),
                  SizedBox(height: context.px(5)),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Salta un poco al elegirlo.
                  AnimatedScale(
                    duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
                    curve: Curves.easeOutBack,
                    scale: selected ? 1.14 : 1,
                    child: Padding(
                      key: iconKey,
                      padding: EdgeInsets.symmetric(horizontal: context.px(10)),
                      child: Icon(destination.icon, color: color, size: context.px(16)),
                    ),
                  ),
                  SizedBox(height: context.px(2.5)),
                  SizedBox(height: context.px(11), child: Center(child: label)),
                ],
              ),
      ),
    );
  }
}

/// El botón de Moody: la esfera con la hoja (el icono de la app, sin fondo).
/// Sobresale de la píldora, respira con su luz cuando está elegido y suelta un
/// destello al tocarlo.
class _BrandButton extends StatefulWidget {
  const _BrandButton({super.key, required this.selected});

  final bool selected;

  @override
  State<_BrandButton> createState() => _BrandButtonState();
}

class _BrandButtonState extends State<_BrandButton> with TickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 700), value: 1);

  void _sync() {
    final breathe = widget.selected && MotionScope.ambientOf(context);
    if (breathe && !_breath.isAnimating) {
      _breath.repeat(reverse: true);
    } else if (!breathe && _breath.isAnimating) {
      _breath.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_BrandButton old) {
    super.didUpdateWidget(old);
    _sync();
    if (widget.selected && !old.selected && !MediaQuery.disableAnimationsOf(context)) _flash.forward(from: 0);
  }

  @override
  void dispose() {
    _breath.dispose();
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.moody.isDark;
    final size = context.px(38);
    return Center(
      child: AnimatedScale(
        duration: AppMotion.duration(context, const Duration(milliseconds: 480)),
        curve: Curves.easeOutBack,
        scale: widget.selected ? 1.08 : .9,
        child: SizedBox.square(
          dimension: size,
          child: AnimatedBuilder(
            animation: Listenable.merge([_breath, _flash]),
            builder: (context, child) {
              final breath = Curves.easeInOut.transform(_breath.value);
              final flash = 1 - Curves.easeOut.transform(_flash.value);
              // Sin fondo: solo su luz.
              final glow = widget.selected ? (dark ? .34 : .2) + .2 * breath + .35 * flash : 0.0;
              return DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF2D7CFF).withValues(alpha: glow), blurRadius: size * (.34 + .16 * breath + .5 * flash), spreadRadius: size * (.02 + .03 * breath + .12 * flash)),
                  ],
                ),
                child: Transform.scale(scale: 1 + .05 * breath + .1 * flash, child: child),
              );
            },
            child: MoodyOrb(size: size, onBand: dark, ink: !dark),
          ),
        ),
      ),
    );
  }
}

/// Al cambiar de sección, la página que llega crece y aparece; la que se va se
/// aleja un poco.
class SectionTransition extends StatelessWidget {
  const SectionTransition({super.key, required this.controller, required this.index, required this.child});

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, child) {
      final page = controller.hasClients && controller.position.hasContentDimensions ? controller.page! : controller.initialPage.toDouble();
      final away = (page - index).abs().clamp(0.0, 1.0);
      return Opacity(
        opacity: 1 - .6 * away,
        child: Transform.scale(scale: 1 - .07 * away, child: child),
      );
    },
    child: child,
  );
}
