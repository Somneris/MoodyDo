import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_background.dart';
import '../widgets/app_header.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/input_bar.dart';
import 'calendar_screen.dart';
import 'flows.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'streak_screen.dart';

/// Contenedor principal: fondo ambiental, header, secciones y navegación.
///
/// La sección activa tiene una sola fuente de verdad, [_selected]. Durante
/// un salto programático (p. ej. Calendario → Racha) el [PageView] atraviesa
/// la página intermedia y emite `onPageChanged` con ella; esos eventos se
/// ignoran mientras dura la animación para que el header y la barra no
/// "reboten" hacia Inicio. Al terminar se sincroniza con la página real.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  static const destinations = [
    NavDestination(label: 'Calendario', icon: Icons.calendar_today_rounded),
    NavDestination(label: 'MoodyDo', icon: Icons.eco_rounded, isBrand: true),
    NavDestination(label: 'Racha', icon: Icons.local_fire_department_rounded),
  ];
  static const sectionTitles = ['Calendario', 'Inicio', 'Racha'];
  static const homeIndex = 1;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  final _pageController = PageController(initialPage: ShellScreen.homeIndex);
  final _selected = ValueNotifier<int>(ShellScreen.homeIndex);
  int _programmaticJumps = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _selected.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (!_pageController.hasClients) return;
    if (_selected.value != index) Haptics.selection();
    _selected.value = index;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
      return;
    }
    _programmaticJumps++;
    unawaited(
      _pageController
          .animateToPage(
            index,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            _programmaticJumps--;
            if (_programmaticJumps == 0 && mounted && _pageController.hasClients) {
              _selected.value = _pageController.page?.round() ?? _selected.value;
            }
          }),
    );
  }

  void _onPageChanged(int index) {
    if (_programmaticJumps > 0) return;
    if (_selected.value != index) Haptics.selection();
    _selected.value = index;
  }

  void _openProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final pages = PageView(
      controller: _pageController,
      onPageChanged: _onPageChanged,
      children: [
        _KeepAlive(child: CalendarScreen(wide: wide)),
        _KeepAlive(child: HomeScreen(wide: wide, onSeeAll: () => _goTo(0))),
        _KeepAlive(child: StreakScreen(wide: wide)),
      ],
    );

    Widget header(int index) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: AppHeader(
          sectionTitle: ShellScreen.sectionTitles[index],
          isHome: index == ShellScreen.homeIndex,
          isDark: isDark,
          onToggleTheme: () {
            Haptics.selection();
            context.read<AppController>().setThemeMode(
              isDark ? ThemeMode.light : ThemeMode.dark,
            );
          },
          onProfile: _openProfile,
        ),
      ),
    );

    final inputBar = Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, keyboard > 0 ? 8 : 10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: InputBar(
            onSave: (draft) => AppFlows.addTask(context, draft),
            onRecommend: (draft) => AppFlows.recommend(context, draft),
          ),
        ),
      ),
    );

    return ValueListenableBuilder<int>(
      valueListenable: _selected,
      builder: (context, index, _) => PopScope<void>(
        canPop: index == ShellScreen.homeIndex,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _goTo(ShellScreen.homeIndex);
        },
        child: Scaffold(
          backgroundColor: context.moody.background,
          resizeToAvoidBottomInset: false,
          body: AmbientBackground(
            child: Padding(
              padding: EdgeInsets.only(bottom: keyboard),
              child: wide
                  ? SafeArea(
                      child: Row(
                        children: [
                          MoodySideNav(
                            destinations: ShellScreen.destinations,
                            selectedIndex: index,
                            onSelect: _goTo,
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                header(index),
                                Expanded(child: pages),
                                if (index != 2) inputBar,
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        SafeArea(bottom: false, child: header(index)),
                        Expanded(child: pages),
                        AnimatedSize(
                          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                          child: index == 2 ? const SizedBox(width: double.infinity) : inputBar,
                        ),
                        if (keyboard == 0)
                          MoodyBottomNav(
                            destinations: ShellScreen.destinations,
                            selectedIndex: index,
                            onSelect: _goTo,
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
