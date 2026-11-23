// Qué hace: 10 · El tutorial (C&A9, T1–T5): cinco pasos con la esfera explicando
//   cada parte.
// Usado por: pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/cuenta.dart
// Depende de: pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/esfera.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/haptics.dart
import 'package:flutter/material.dart';

import '../../services/haptics.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/esfera.dart';
import '../s00_lenguaje_visual/luz.dart';
import '../s00_lenguaje_visual/tema.dart';

/// Un paso del tutorial: la esfera en su estado, el color de la luz, la frase
/// grande y una línea pequeña.
class _Step {
  const _Step(this.mood, this.tone, this.headline, this.line);

  final OrbMood mood;
  final StageTone tone;
  final String headline;
  final String line;
}

/// C&A9 · El tutorial: cinco pasos, uno por pantalla, con la esfera
/// explicando cada parte. Se muestra al terminar la configuración inicial y se
/// repite desde «Ver el tutorial». ✕ lo salta.
const List<_Step> _steps = [
  _Step(OrbMood.ask, StageTone.blue, 'Escríbeme lo que tienes que hacer', 'Una tarea, un evento o una nota, abajo en la barra. Entiendo «mañana a las 9» o «de 3 a 4».'),
  _Step(OrbMood.think, StageTone.blue, 'Te digo dónde ponerla', 'Reviso tu agenda, tu energía y tus franjas, y te recomiendo un lugar con su nota de 0 a 10. La hora la eliges tú.'),
  _Step(OrbMood.done, StageTone.green, 'Márcala al terminar', 'Con tu carita y el tiempo aprendo cuánto te cuesta cada cosa. Si lo olvidas, te pregunto «¿La hiciste?».'),
  _Step(OrbMood.learn, StageTone.purple, 'Mira cómo vas', 'En Progreso te muestro tu calidad de planificación, tu racha y lo que encontré, siempre con datos reales.'),
  _Step(OrbMood.rest, StageTone.blue, 'Cuéntame, ¿qué tienes por hacer?', 'Todo está preparado.'),
];

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  /// Cuántas veces se toca «Siguiente» hasta el último paso.
  static int get steps => _steps.length - 1;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool get _last => _page == _steps.length - 1;

  void _next() {
    Haptics.selection();
    if (_last) {
      widget.onDone();
      return;
    }
    _pages.animateToPage(_page + 1, duration: AppMotion.duration(context, const Duration(milliseconds: 380)), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final step = _steps[_page];
    return Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: step.tone,
        band: 1,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: context.pad(0, 6, 10, 0),
                      child: IconButton(
                        key: const ValueKey('tutorial-skip'),
                        tooltip: 'Saltar',
                        onPressed: widget.onDone,
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                      ),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      key: const ValueKey('tutorial-pages'),
                      controller: _pages,
                      itemCount: _steps.length,
                      onPageChanged: (page) => setState(() => _page = page),
                      itemBuilder: (context, i) {
                        final s = _steps[i];
                        return Center(
                          child: SingleChildScrollView(
                            padding: context.pad(22, 0, 22, 0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MoodyOrb(mood: s.mood, size: context.px(90), onBand: !moody.isDark),
                                SizedBox(height: context.px(14)),
                                Text(s.headline, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), fontWeight: FontWeight.w800, height: 1.22)),
                                SizedBox(height: context.px(6)),
                                Text(s.line, textAlign: TextAlign.center, style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .88), fontSize: context.px(11.5), height: 1.4)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // `.dots`: dónde va.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _steps.length; i++)
                        AnimatedContainer(
                          duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                          margin: EdgeInsets.symmetric(horizontal: context.px(2.5)),
                          width: context.px(i == _page ? 14 : 5),
                          height: context.px(5),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: (moody.isDark ? Colors.white : moody.textPrimary).withValues(alpha: i == _page ? .9 : .3)),
                        ),
                    ],
                  ),
                  Padding(
                    padding: context.pad(13, 10, 13, 14),
                    child: MoodyButton(
                      key: ValueKey(_last ? 'tutorial-done' : 'tutorial-next'),
                      label: _last ? 'Empezar' : 'Siguiente',
                      glow: _last ? step.tone.colorFor(moody.isDark) : null,
                      onPressed: _next,
                    ),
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

/// «Ver el tutorial» desde Cuenta y ajustes.
Future<void> showTutorial(BuildContext context) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(builder: (routeContext) => TutorialScreen(onDone: () => Navigator.of(routeContext).pop())),
);
