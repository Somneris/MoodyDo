// Qué hace: 0 · La navegación flotante: Agenda, Moody y Progreso.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart, pantallas/s08_listas/listas.dart,
//   pantallas/s08_listas/piezas.dart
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

/// Las tres secciones.
const navDestinations = [
  NavDestination(label: 'Agenda', icon: Icons.calendar_today_rounded),
  NavDestination(label: 'Moody', icon: Icons.eco_rounded, isBrand: true),
  NavDestination(label: 'Progreso', icon: Icons.insights_rounded),
];

/// Pide al marco una sección desde una página abierta encima.
final sectionRequest = ValueNotifier<int?>(null);

/// El menú en las listas y las sesiones, que se abren sobre el marco. Al tocar
/// un destino se cierran y se va a esa sección. [mayLeave] puede impedirlo (una
/// sesión pide confirmación antes).
class PageNav extends StatelessWidget {
  const PageNav({super.key, required this.selected, this.mayLeave});

  final int selected;
  final bool Function()? mayLeave;

  @override
  Widget build(BuildContext context) => MoodyBottomNav(
    destinations: navDestinations,
    selectedIndex: selected,
    onSelect: (index) {
      if (!(mayLeave?.call() ?? true)) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      sectionRequest.value = index;
    },
  );
}

/// La píldora recta que flota abajo: el contenido pasa por detrás, desenfocado.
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

  static double _pill(BuildContext context) => context.px(47);

  static double _margin(BuildContext context) => math.max(MediaQuery.viewPaddingOf(context).bottom * .7, context.px(8));

  /// Lo que ocupa desde el borde de abajo: las páginas dejan este espacio al
  /// final y la barra de escribir se apoya encima, sin tocarla.
  static double spaceOf(BuildContext context) => _pill(context) + _margin(context) + context.px(6);

  @override
  Widget build(BuildContext context) {
    final dark = context.moody.isDark;
    final pill = _pill(context);
    final radius = BorderRadius.circular(pill / 2);
    return Padding(
      padding: EdgeInsets.fromLTRB(context.px(14), 0, context.px(14), _margin(context)),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            height: pill,
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: dark ? .5 : .10), blurRadius: 28, offset: const Offset(0, 10)),
                BoxShadow(color: AppColors.electricBlue.withValues(alpha: dark ? .22 : .16), blurRadius: 30, offset: const Offset(0, 4)),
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
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: dark
                          ? [const Color(0xFF26324C).withValues(alpha: .86), const Color(0xFF10151F).withValues(alpha: .86), const Color(0xFF10222B).withValues(alpha: .86)]
                          : [const Color(0xFFF3F8FF).withValues(alpha: .95), Colors.white.withValues(alpha: .9), const Color(0xFFF0FBF7).withValues(alpha: .95)],
                    ),
                    border: Border.all(color: Colors.white.withValues(alpha: dark ? .13 : 1), width: 1.2),
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final slot = box.maxWidth / destinations.length;
                      final width = math.min(slot - context.px(8), context.px(68));
                      return Stack(
                        children: [
                          // El indicador se desliza hasta el destino.
                          AnimatedPositioned(
                            duration: AppMotion.duration(context, const Duration(milliseconds: 460)),
                            curve: Curves.easeOutBack,
                            left: slot * selectedIndex + (slot - width) / 2,
                            width: width,
                            top: context.px(4.5),
                            bottom: context.px(4.5),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(pill),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [AppColors.electricBlue.withValues(alpha: dark ? .34 : .15), AppColors.electricBlue.withValues(alpha: dark ? .14 : .06)],
                                ),
                                border: Border.all(color: AppColors.electricBlue.withValues(alpha: dark ? .32 : .14)),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (i, destination) in destinations.indexed)
                                  Expanded(
                                    child: _NavItem(
                                      destination: destination,
                                      selected: i == selectedIndex,
                                      onTap: () => onSelect(i),
                                      iconKey: i < itemKeys.length ? itemKeys[i] : null,
                                    ),
                                  ),
                              ],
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
      ),
    );
  }
}

/// Un destino: icono (o la esfera de Moody, quieta y sin fondo) y su nombre.
/// Mientras se presiona, se enciende una luz detrás del icono.
class _NavItem extends StatefulWidget {
  const _NavItem({required this.destination, required this.selected, required this.onTap, this.iconKey});

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final Key? iconKey;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final dark = moody.isDark;
    final destination = widget.destination;
    final selected = widget.selected;
    final blue = dark ? const Color(0xFF8FB8FF) : AppColors.electricBlue;
    final color = selected ? blue : moody.textSecondary;
    final brand = destination.isBrand;
    final area = context.px(25);
    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('navigation-${destination.label}'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: widget.onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: area,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // El brillo, solo mientras se presiona.
                  Positioned(
                    width: area * 2,
                    height: area * 2,
                    child: AnimatedOpacity(
                      duration: AppMotion.duration(context, Duration(milliseconds: _pressed ? 90 : 420)),
                      opacity: _pressed ? 1 : 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [const Color(0xFF2D7CFF).withValues(alpha: dark ? .75 : .5), const Color(0xFF2D7CFF).withValues(alpha: 0)]),
                        ),
                      ),
                    ),
                  ),
                  AnimatedScale(
                    duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
                    curve: Curves.easeOutBack,
                    scale: _pressed ? .94 : (selected ? 1.1 : 1),
                    child: Padding(
                      key: widget.iconKey,
                      padding: EdgeInsets.symmetric(horizontal: context.px(6)),
                      child: brand
                          ? MotionScope(ambient: false, child: MoodyOrb(size: context.px(25), onBand: dark, ink: !dark))
                          : Icon(destination.icon, color: color, size: context.px(16)),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: context.px(11),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
                  style: DefaultTextStyle.of(context).style.merge(AppText.caption).copyWith(color: color, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, fontSize: context.px(8.6), height: 1.15),
                  child: Text(destination.label, maxLines: 1, softWrap: false),
                ),
              ),
            ),
          ],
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
