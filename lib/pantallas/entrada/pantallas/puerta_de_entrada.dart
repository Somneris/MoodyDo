// Qué hace: Entrada: decide si mostrar la bienvenida, la configuración inicial o la
//   app.
// Usado por: main.dart
// Depende de: comun/componentes/esfera_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/tema.dart,
//   estado/controlador_de_la_app.dart, estado/controlador_de_sesion.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/confirmar_correo.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart, paquete provider
import 'confirmar_correo.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/esfera_moody.dart';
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
        SessionPhase.verify => const VerifyEmailScreen(key: ValueKey('verify')),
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
        ? SplashView(key: const ValueKey('loading-data'), message: controller.isLoaded ? 'Estoy cargando tu información, espera un momento' : null)
        : controller.needsOnboarding || controller.showingOnboardingFinish
        ? const OnboardingScreen(key: ValueKey('onboarding'))
        : const MainScreen(key: ValueKey('shell'));
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, const Duration(milliseconds: 500)),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: child,
      ),
      child: child,
    );
  }
}

/// Mientras carga: el mismo fondo y la esfera de Moody.
class SplashView extends StatelessWidget {
  const SplashView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.moody.background,
    body: LightStage(
      tone: StageTone.blue,
      band: .58,
      hold: .45,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoodyOrb(mood: OrbMood.think, size: context.px(90), onBand: false),
            if (message != null)
              Padding(
                padding: context.pad(30, 16, 30, 0),
                child: Text(message!, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(17))),
              ),
          ],
        ),
      ),
    ),
  );
}
