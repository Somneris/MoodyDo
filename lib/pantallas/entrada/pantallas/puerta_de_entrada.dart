// Qué hace: Entrada: decide si mostrar la bienvenida, la configuración inicial o la
//   app.
// Usado por: main.dart
// Depende de: comun/componentes/hoja_moody.dart, comun/diseno/fondo_animado.dart,
//   comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/fondo_animado.dart';
import '../../../comun/componentes/hoja_moody.dart';
import 'configuracion_inicial.dart';
import '../../principal/pantallas/pantalla_principal.dart';
import 'bienvenida_e_inicio_de_sesion.dart';

/// Decide qué mostrar según la sesión: bienvenida, cuestionario o la app.
class SessionGate extends StatelessWidget {
  const SessionGate({super.key, this.demo = false});

  /// Modo demostración: hay un controlador fijo y no se pasa por la sesión.
  final bool demo;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (demo) {
      child = const _AppGate(key: ValueKey('demo'));
    } else {
      final session = context.watch<SessionController>();
      child = switch (session.phase) {
        SessionPhase.loading => const SplashView(key: ValueKey('splash')),
        SessionPhase.welcome => const WelcomeScreen(key: ValueKey('welcome')),
        SessionPhase.active => _AppGate(key: ValueKey('scope-${session.scope.id}')),
      };
    }
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, const Duration(milliseconds: 450)),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
      child: child,
    );
  }
}

class _AppGate extends StatelessWidget {
  const _AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final Widget child = !controller.isLoaded || controller.awaitingAccountData
        ? const SplashView(key: ValueKey('loading-data'))
        : controller.needsOnboarding || controller.showingOnboardingFinish
        ? const OnboardingScreen(key: ValueKey('onboarding'))
        : const MainScreen(key: ValueKey('shell'));
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, const Duration(milliseconds: 500)),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 0.98, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Pantalla breve de carga con la esfera.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.moody.background,
      body: const AmbientBackground(
        child: Center(child: MoodyLeaf(size: 150, thinking: true)),
      ),
    );
  }
}
