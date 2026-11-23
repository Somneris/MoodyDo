// Qué hace: 0 · La navegación flotante: Agenda, Moody y Progreso.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart
// Depende de: pantallas/s00_lenguaje_visual/aviso_breve.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'escala.dart';
import 'aviso_breve.dart';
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

/// La píldora recta que flota abajo; el contenido pasa por detrás.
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
              child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: dark
                          ? [const Color(0xFF202A40), const Color(0xFF10151F), const Color(0xFF0F1E26)]
                          : [const Color(0xFFF3F8FF), Colors.white, const Color(0xFFF0FBF7)],
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final slot = box.maxWidth / destinations.length;
                      final width = math.min(slot - context.px(8), context.px(68));
                      return _MenuNotice(
                        child: Stack(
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
                        ),
                      );
                    },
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
                          ? Image.asset(dark ? 'assets/images/moody_oscuro.png' : 'assets/images/moody_claro.png', width: context.px(28), height: context.px(28), fit: BoxFit.contain, filterQuality: FilterQuality.medium)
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
      // Lo que no se ve no se anima: la esfera, los avisos y las cifras solo se
      // mueven en la sección a la vista (o la que va entrando).
      return TickerMode(
        enabled: away < .995,
        child: Opacity(
          opacity: 1 - .6 * away,
          child: Transform.scale(scale: 1 - .07 * away, child: child),
        ),
      );
    },
    child: child,
  );
}

/// Por un momento, el menú dice lo que acaba de pasar («Nota guardada») en el
/// lugar de sus iconos: no tapa nada y los toques siguen funcionando.
class _MenuNotice extends StatefulWidget {
  const _MenuNotice({required this.child});

  final Widget child;

  @override
  State<_MenuNotice> createState() => _MenuNoticeState();
}

class _MenuNoticeState extends State<_MenuNotice> {
  BriefNotice? _notice;
  bool _shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    menuNoticeHosts++;
    menuNotice.addListener(_onNotice);
  }

  @override
  void dispose() {
    menuNoticeHosts--;
    menuNotice.removeListener(_onNotice);
    menuNotice.value = null;
    _timer?.cancel();
    super.dispose();
  }

  void _onNotice() {
    final notice = menuNotice.value;
    if (notice == null || !mounted) return;
    _timer?.cancel();
    setState(() {
      _notice = notice;
      _shown = true;
    });
    _timer = Timer(notice.duration, () {
      if (mounted) setState(() => _shown = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    final green = context.moody.isDark ? const Color(0xFF43E2A6) : AppColors.leafDeep;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedOpacity(duration: duration, opacity: _shown ? .06 : 1, child: widget.child),
        if (_notice != null)
          IgnorePointer(
            child: AnimatedOpacity(
              key: const ValueKey('menu-notice'),
              duration: duration,
              opacity: _shown ? 1 : 0,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.px(16)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle_rounded, color: green, size: context.px(14)),
                    SizedBox(width: context.px(6)),
                    Flexible(
                      child: Text(
                        _notice!.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.pill.copyWith(color: context.moody.textPrimary, fontSize: context.px(10.5)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
