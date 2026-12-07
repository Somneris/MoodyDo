// Qué hace: 10 · El tutorial (C&A9, T1–T5): cinco pasos con la esfera explicando
//   cada parte.
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart
// Depende de: comun/componentes/boton_con_relieve.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/medir_alto.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   servicios/sonidos.dart, servicios/vibracion.dart
import '../../../comun/componentes/boton_con_relieve.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/cambio_rodante.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/componentes/medir_alto.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../servicios/sonidos.dart';
import '../../../servicios/vibracion.dart';
import '../componentes/practicas_del_tutorial.dart';

/// Un paso: qué explica Moody, qué hay que hacer y la práctica.
class _Step {
  const _Step(this.mood, this.tone, this.headline, this.task, this.practice, {this.free = false});

  final OrbMood mood;
  final StageTone tone;
  final String headline;

  /// Lo que hay que hacer para pasar.
  final String task;
  final Widget Function(VoidCallback onDone)? practice;

  /// Solo se lee: se puede pasar sin hacer nada.
  final bool free;
}

final List<_Step> _steps = [
  const _Step(OrbMood.ask, StageTone.blue, 'Te voy a explicar lo básico', 'Son unos pasos cortos: lo pruebas tú y listo.', null),
  _Step(OrbMood.ask, StageTone.blue, 'Escríbeme lo que tienes que hacer', 'Escribe **Estudiar mañana a las 9**.', (done) => WritePractice(onDone: done)),
  _Step(OrbMood.learn, StageTone.green, '¿Qué puedes agendar?', 'Puedes elegir entre una **tarea**, un **evento** o una **nota**. Las tareas y los eventos también pueden ser **rutinas**.', (done) => const KindsInfo(), free: true),
  _Step(OrbMood.learn, StageTone.blue, 'Puedes escribirlo de muchas formas', 'Escribe o toca una forma de cada grupo. El título no importa.', (done) => WaysPractice(onDone: done)),
  _Step(OrbMood.ask, StageTone.green, 'Dime tres cosas', 'Toca cada círculo y elige: categoría, importancia y cómo te sientes con ella.', (done) => FieldsPractice(onDone: done)),
  _Step(OrbMood.think, StageTone.purple, 'Comparo los lugares posibles', 'Toca **Calificar** para ver cómo le pongo nota a cada hueco.', (done) => ScorePractice(onDone: done)),
  _Step(OrbMood.ask, StageTone.blue, 'Te recomiendo y tú eliges la hora', 'Toca mi recomendación, mueve las ruedas y guarda.', (done) => PlanPractice(onDone: done)),
  _Step(OrbMood.done, StageTone.green, 'Márcala al terminar', 'Toca el círculo y dime **cómo te fue** y **cuánto tardaste**. Mientras más tardas, más energía gastas.', (done) => CompletePractice(onDone: done)),
  _Step(OrbMood.learn, StageTone.purple, 'Mira cómo vas', 'Toca la racha y después la calidad.', (done) => ProgressPractice(onDone: done)),
  const _Step(OrbMood.rest, StageTone.blue, '¡Listo! Comencemos a organizar tu agenda', 'Ya sabes lo necesario. Lo demás te lo voy contando.', null),
];

/// C&A9 · El tutorial: se aprende haciendo. Cada paso se explica, se practica
/// y, al lograrlo, deja pasar al siguiente. ✕ lo salta.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, required this.onDone, this.beforeSetup = false});

  /// Antes de la configuración inicial.
  final bool beforeSetup;

  final VoidCallback onDone;

  /// Cuántos pasos hay antes del último.
  static int get steps => _steps.length - 1;

  /// Cuántos de esos se practican (el primero solo saluda).
  static int get practices => _steps.where((step) => step.practice != null).length;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  int _page = 0;
  final _done = <int>{};
  double _head = 0;

  bool get _last => _page == _steps.length - 1;

  /// Solo la práctica de la página [page] puede darla por lograda. Al tocar
  /// Siguiente con el teclado abierto, Android confirma el texto y la
  /// práctica anterior avisa tarde: ese aviso no debe celebrar la página nueva.
  void _finish(int page) {
    if (!mounted || page != _page || _steps[page].free || _done.contains(_page)) return;
    Haptics.success();
    unawaited(Sounds.play(AppSound.confirm));
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _done.add(_page));
  }

  /// Al llegar a un paso, su práctica se vuelve a hacer.
  void _goTo(int page) => setState(() {
    _page = page;
    _done.remove(page);
  });

  void _next() {
    Haptics.selection();
    if (_last) return widget.onDone();
    _goTo(_page + 1);
  }

  void _back() {
    Haptics.selection();
    FocusManager.instance.primaryFocus?.unfocus();
    _goTo(_page - 1);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final step = _steps[_page];
    final passed = step.practice == null || step.free || _done.contains(_page);
    final cheer = !step.free && _done.contains(_page);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ButtonTone(
      color: step.tone.colorFor(moody.isDark),
      child: Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: step.tone,
        band: step.practice == null ? 1 : .46,
        cover: step.practice == null || _head == 0 ? null : MediaQuery.paddingOf(context).top + _head,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  MeasureHeight(
                    onChanged: (height) {
                      if (mounted && height != _head) setState(() => _head = height);
                    },
                    child: Column(
                      children: [
                        Padding(
                          padding: context.pad(6, 6, 6, 0),
                          child: Row(
                            children: [
                              IconButton(
                                key: const ValueKey('tutorial-back'),
                                tooltip: 'Anterior',
                                onPressed: _page == 0 ? null : _back,
                                icon: Icon(Icons.chevron_left_rounded, color: Colors.white.withValues(alpha: _page == 0 ? .25 : 1)),
                              ),
                              Expanded(
                                child: Row(
                                  children: [
                                    for (var i = 0; i < _steps.length; i++)
                                      Expanded(
                                        child: AnimatedContainer(
                                          duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
                                          margin: EdgeInsets.symmetric(horizontal: context.px(1.5)),
                                          height: context.px(4),
                                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.white.withValues(alpha: i < _page || (i == _page && passed) ? .95 : (i == _page ? .55 : .25))),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: const ValueKey('tutorial-skip'),
                                tooltip: 'Saltar',
                                onPressed: widget.onDone,
                                icon: const Icon(Icons.close_rounded, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        if (!keyboard) MoodyOrb(mood: cheer ? OrbMood.done : step.mood, size: context.px(step.practice == null ? 96 : 56), onBand: !moody.isDark),
                        Padding(
                          padding: context.pad(20, 8, 20, 4),
                          child: Column(
                            children: [
                              RollingSwitcher(
                                // Al lograrlo, el título grande lo celebra.
                                child: Text(
                                  cheer ? '¡Lo hiciste bien!' : _last && widget.beforeSetup ? '¡Listo! Ahora cuéntame de ti' : step.headline,
                                  key: ValueKey('tutorial-head-$_page-$cheer'),
                                  textAlign: TextAlign.center,
                                  style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(cheer ? 25 : 19), fontWeight: FontWeight.w800, height: 1.2),
                                ),
                              ),
                              if (cheer || step.task.isNotEmpty || (_last && widget.beforeSetup)) ...[
                              SizedBox(height: context.px(5)),
                              RollingSwitcher(
                                child: Text.rich(
                                  boldSpan(cheer ? 'Toca Siguiente para continuar.' : _last && widget.beforeSetup ? 'Son cinco preguntas para conocerte. Todo se puede cambiar después.' : step.task, AppText.body.copyWith(color: Colors.white.withValues(alpha: .94), fontWeight: FontWeight.w600, fontSize: context.px(12), height: 1.35)),
                                  key: ValueKey('tutorial-task-$_page-$cheer'),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: step.practice == null
                        ? const SizedBox.shrink()
                        : AnimatedSwitcher(
                            duration: AppMotion.duration(context, const Duration(milliseconds: 320)),
                            child: SingleChildScrollView(
                              key: ValueKey('tutorial-practice-$_page'),
                              padding: context.pad(13, 14, 13, 8),
                              child: Container(
                                width: double.infinity,
                                padding: context.pad(13, 13, 13, 13),
                                decoration: BoxDecoration(
                                  color: MoodySurface.card(context),
                                  borderRadius: BorderRadius.circular(context.px(20)),
                                  border: Border.all(color: cheer ? AppColors.leaf.withValues(alpha: .6) : Colors.transparent, width: 1.4),
                                  boxShadow: MoodySurface.shadow(context),
                                ),
                                child: step.practice!(() => _finish(_steps.indexOf(step))),
                              ),
                            ),
                          ),
                  ),
                  Padding(
                    padding: context.pad(13, 6, 13, 14),
                    child: MoodyButton(key: ValueKey(_last ? 'tutorial-done' : 'tutorial-next'), label: _last ? (widget.beforeSetup ? 'Continuar' : 'Comenzar') : (_page == 0 ? 'Empezar' : 'Siguiente'), onPressed: passed ? _next : null),
                  ),
                ],
              ),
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
