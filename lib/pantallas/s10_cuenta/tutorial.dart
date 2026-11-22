// Qué hace: 10 · Ver el tutorial (C&A9).
// Usado por: pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/cuenta.dart
// Depende de: algorithm/slot_scorer.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/fondo.dart,
//   pantallas/s00_lenguaje_visual/hoja_moody.dart,
//   pantallas/s00_lenguaje_visual/movimiento.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s06_marcar/preguntas.dart,
//   services/haptics.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../algorithm/slot_scorer.dart';
import '../s00_lenguaje_visual/movimiento.dart';
import '../../services/haptics.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/fondo.dart';
import '../s06_marcar/preguntas.dart' show energyColor;
import '../s00_lenguaje_visual/hoja_moody.dart';
import '../s00_lenguaje_visual/componentes.dart';

/// Tutorial breve y visual de cómo se usa MoodyDo y cómo decide. Enseña con
/// ejemplos animados, no con párrafos. Se muestra al terminar la configuración
/// y se puede repetir desde Ajustes.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, required this.onDone});

  /// Al terminar u omitir.
  final VoidCallback onDone;

  static const steps = 7;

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

  bool get _last => _page == TutorialScreen.steps;

  void _next() {
    Haptics.selection();
    if (_last) {
      widget.onDone();
      return;
    }
    _pages.animateToPage(
      _page + 1,
      duration: AppMotion.duration(context, const Duration(milliseconds: 380)),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final pages = <Widget>[
      const _Card(
        title: 'Escríbelo como lo dirías',
        line: 'Una sola barra para todo. Escribe qué quieres hacer y cuándo.',
        child: _TypingDemo(),
      ),
      const _Card(
        title: 'Entiendo fechas y horas',
        line: 'Lo que entiendo se resalta. Si algo no es así, quítalo con su X.',
        child: _PartsDemo(),
      ),
      const _Card(
        title: 'Tarea, evento o nota',
        line: 'Al escribir, elige el tipo justo encima de la barra.',
        child: _KindsDemo(),
      ),
      const _Card(
        title: 'Completa los detalles',
        line: 'Toca cada círculo y elige debajo. Una tarea rápida solo necesita título e importancia; si es importante, también categoría y cómo te sientes. La duración es opcional.',
        child: _FieldsDemo(),
      ),
      const _Card(
        title: 'Energía y satisfacción',
        line: 'Tu energía sigue reglas fijas: empieza al despertar y baja hasta la noche, más despacio en tus franjas productivas. Completar algo gasta un poco.',
        child: _EnergyDemo(),
      ),
      _Card(
        title: 'Así decido',
        line: 'Descarto tus horas de sueño, tus rutinas y lo que ya tienes. Luego puntúo cada espacio libre.',
        child: _FactorsDemo(weights: SlotScoringWeights()),
      ),
      const _Card(
        title: 'Y lo coloco en tu día',
        line: 'Te pregunto lo justo y te recomiendo dónde: el día, la jornada y antes o después de qué. La hora la eliges tú.',
        child: _PlacingDemo(),
      ),
      const _FinalCard(),
    ];
    return Scaffold(
      backgroundColor: moody.background,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i <= TutorialScreen.steps; i++)
                                AnimatedContainer(
                                  duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  width: i == _page ? 18 : 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    color: i <= _page ? AppColors.leaf : moody.stroke,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!_last)
                          TextButton(
                            key: const ValueKey('tutorial-skip'),
                            onPressed: widget.onDone,
                            child: Text('Omitir', style: TextStyle(color: moody.textSecondary)),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      key: const ValueKey('tutorial-pages'),
                      controller: _pages,
                      onPageChanged: (page) => setState(() => _page = page),
                      children: [
                        for (var i = 0; i < pages.length; i++)
                          KeyedSubtree(key: ValueKey('tutorial-step-$i'), child: pages[i]),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
                    child: SizedBox(
                      width: double.infinity,
                      child: PrimaryButton(
                        key: ValueKey(_last ? 'tutorial-done' : 'tutorial-next'),
                        label: _last ? 'Empezar' : 'Siguiente',
                        onPressed: _next,
                      ),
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

/// Animación en bucle que respeta "reducir movimiento": sin movimiento se
/// queda en su estado final.
class _Loop extends StatefulWidget {
  const _Loop({required this.duration, required this.builder});

  final Duration duration;
  final Widget Function(BuildContext context, double t) builder;

  @override
  State<_Loop> createState() => _LoopState();
}

class _LoopState extends State<_Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => widget.builder(context, _controller.value),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.line, required this.child});

  final String title;
  final String line;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    // Centrado en la pantalla; si no cabe, se desplaza.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ConstrainedBox(constraints: const BoxConstraints(minHeight: 210), child: Center(child: child)),
              const SizedBox(height: 22),
              Text(title, textAlign: TextAlign.center, style: AppText.headline.copyWith(fontSize: 22, color: moody.textPrimary)),
              const SizedBox(height: 8),
              Text(line, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra de ejemplo, como la real.
class _MockBar extends StatelessWidget {
  const _MockBar({required this.text, this.highlight = false});

  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    const full = 'Estudiar mañana a las 9';
    final spans = <TextSpan>[];
    if (highlight && text == full) {
      spans
        ..add(const TextSpan(text: 'Estudiar '))
        ..add(TextSpan(text: 'mañana', style: TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w800, backgroundColor: AppColors.electricBlue.withValues(alpha: 0.12))))
        ..add(const TextSpan(text: ' '))
        ..add(TextSpan(text: 'a las 9', style: TextStyle(color: AppColors.leafDeep, fontWeight: FontWeight.w800, backgroundColor: AppColors.leafDeep.withValues(alpha: 0.12))));
    } else {
      spans.add(TextSpan(text: text));
    }
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: AppSurfaces.raised(context, radius: 28, depth: 6),
      child: Row(
        children: [
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(style: AppText.body.copyWith(color: moody.textPrimary), children: spans),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.electricBlue),
            child: const Icon(Icons.save_rounded, color: Colors.white, size: 19),
          ),
        ],
      ),
    );
  }
}

class _TypingDemo extends StatelessWidget {
  const _TypingDemo();

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 4200),
    builder: (context, t) {
      const full = 'Estudiar mañana a las 9';
      final typed = (full.length * math.min(1, t / 0.7)).floor();
      final text = full.substring(0, typed);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          MoodyLeaf(size: 96, thinking: t < 0.7),
          const SizedBox(height: 14),
          _MockBar(text: text, highlight: t >= 0.7),
        ],
      );
    },
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.color, required this.written, required this.value});

  final IconData icon;
  final Color color;
  final String written;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Text(written, style: AppText.pill.copyWith(color: color, fontSize: 13)),
        Icon(Icons.arrow_right_alt_rounded, size: 18, color: context.moody.textMuted),
        Text(value, style: AppText.pill.copyWith(color: context.moody.textPrimary, fontSize: 13)),
        const SizedBox(width: 4),
        Icon(Icons.close_rounded, size: 15, color: context.moody.textSecondary),
      ],
    ),
  );
}

class _PartsDemo extends StatelessWidget {
  const _PartsDemo();

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 3000),
    builder: (context, t) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const _MockBar(text: 'Estudiar mañana a las 9', highlight: true),
        const SizedBox(height: 16),
        Opacity(
          opacity: (t * 3).clamp(0.0, 1.0),
          child: const _Chip(icon: Icons.calendar_today_rounded, color: AppColors.electricBlue, written: 'mañana', value: 'Mañana'),
        ),
        const SizedBox(height: 8),
        Opacity(
          opacity: ((t - 0.3) * 3).clamp(0.0, 1.0),
          child: const _Chip(icon: Icons.schedule_rounded, color: AppColors.leafDeep, written: 'a las 9', value: '09:00'),
        ),
      ],
    ),
  );
}

class _KindsDemo extends StatelessWidget {
  const _KindsDemo();

  static const _kinds = [
    (Icons.check_circle_outline_rounded, 'Tarea', AppColors.leafDeep, 'Algo por hacer: lo planifico.'),
    (Icons.event_rounded, 'Evento', AppColors.electricBlue, 'Ocurre a una hora fija.'),
    (Icons.sticky_note_2_rounded, 'Nota', AppColors.amber, 'Una idea para después.'),
  ];

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 4500),
    builder: (context, t) {
      final active = math.min(2, (t * 3).floor());
      final moody = context.moody;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // El selector, tal como aparece encima de la barra.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: AppSurfaces.raised(context, radius: 20, depth: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < _kinds.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: i == active ? _kinds[i].$3.withValues(alpha: 0.16) : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_kinds[i].$1, size: 16, color: i == active ? _kinds[i].$3 : moody.textMuted),
                          const SizedBox(width: 5),
                          Text(
                            _kinds[i].$2,
                            style: AppText.pill.copyWith(
                              fontSize: 12.5,
                              color: i == active ? moody.textPrimary : moody.textSecondary,
                              fontWeight: i == active ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _MockBar(text: 'Estudiar mañana a las 9'),
          const SizedBox(height: 10),
          Text(
            _kinds[active].$4,
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
        ],
      );
    },
  );
}

class _FieldsDemo extends StatelessWidget {
  const _FieldsDemo();

  static const _required = [
    (Icons.schedule_rounded, 'Mañana · 9:00', AppColors.electricBlue),
    (Icons.menu_book_rounded, 'Estudio', AppColors.electricBlue),
    (Icons.flag_rounded, 'Alta', AppColors.red),
    (Icons.sentiment_neutral_rounded, 'Me da igual', AppColors.electricBlue),
  ];

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 5200),
    builder: (context, t) {
      final shown = (t * (_required.length + 2)).floor();
      final moody = context.moody;
      Widget circle(IconData icon, {bool optional = false}) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: moody.surfaceSunken.withValues(alpha: optional ? 0.5 : 1),
        ),
        child: Icon(icon, size: 17, color: moody.textMuted.withValues(alpha: optional ? 0.55 : 1)),
      );
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _required.length; i++)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: i < shown
                      ? Container(
                          key: ValueKey('pill-$i'),
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _required[i].$3.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_required[i].$1, size: 16, color: _required[i].$3),
                              const SizedBox(width: 5),
                              Text(_required[i].$2, style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 12)),
                            ],
                          ),
                        )
                      : KeyedSubtree(key: ValueKey('circle-$i'), child: circle(_required[i].$1)),
                ),
              Container(width: 1, height: 22, color: moody.stroke),
              circle(Icons.timelapse_rounded, optional: true),
              circle(Icons.bolt_rounded, optional: true),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Si lo escribes («mañana a las 9»), el círculo se llena solo.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
          ),
        ],
      );
    },
  );
}

class _EnergyDemo extends StatelessWidget {
  const _EnergyDemo();

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 5000),
    builder: (context, t) {
      final moody = context.moody;
      final energy = 0.35 + 0.5 * (0.5 + 0.5 * math.sin(t * 2 * math.pi));
      final color = energyColor(energy * 100);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: energy, minHeight: 10, color: color, backgroundColor: moody.surfaceSunken),
                ),
              ),
              const SizedBox(width: 8),
              Text('${(energy * 100).round()} %', style: AppText.pill.copyWith(color: moody.textPrimary)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Sale de cómo amaneciste, la hora del día y lo que completas.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.sentiment_very_satisfied_rounded, color: AppColors.leaf, size: 30),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Lo que te gusta lo dejo donde más lo disfrutes.',
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _FactorsDemo extends StatelessWidget {
  const _FactorsDemo({required this.weights});

  final SlotScoringWeights weights;

  @override
  Widget build(BuildContext context) {
    final factors = [
      ('Prioridad', weights.priority, true),
      ('Urgencia', weights.urgency, true),
      ('Energía', weights.energyCompatibility, true),
      ('Hora que pediste', weights.temporalIntent, false),
      ('Satisfacción', weights.satisfaction, false),
      ('Tus franjas', weights.preferences, false),
      ('Equilibrio de categorías', weights.categoryBalance, false),
    ];
    final top = factors.map((factor) => factor.$2).reduce(math.max);
    return _Loop(
      duration: const Duration(milliseconds: 3200),
      builder: (context, t) {
        final moody = context.moody;
        final grow = Curves.easeOutCubic.transform(math.min(1, t / 0.6));
        return Column(
          key: const ValueKey('tutorial-factors'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (label, weight, main) in factors)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 128,
                      child: Text(
                        label,
                        style: AppText.caption.copyWith(
                          color: main ? moody.textPrimary : moody.textSecondary,
                          fontWeight: main ? FontWeight.w800 : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: (weight / top) * grow,
                          child: Container(
                            height: main ? 12 : 8,
                            decoration: BoxDecoration(
                              color: main ? AppColors.electricBlue : moody.textMuted.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${(weight * 100).round()} %',
                        textAlign: TextAlign.right,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PlacingDemo extends StatelessWidget {
  const _PlacingDemo();

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 3600),
    builder: (context, t) {
      final moody = context.moody;
      final drop = Curves.easeOutBack.transform(math.min(1, t / 0.55));
      Widget hour(String label, {Widget? child}) => SizedBox(
        height: 40,
        child: Row(
          children: [
            SizedBox(width: 48, child: Text(label, style: AppText.caption.copyWith(color: moody.textMuted))),
            Expanded(
              child: Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: moody.stroke))),
                alignment: Alignment.centerLeft,
                child: child,
              ),
            ),
          ],
        ),
      );
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          hour('08:00', child: _Block(text: 'Clase', color: AppColors.electricBlue, moody: moody)),
          hour(
            '09:00',
            child: Opacity(
              opacity: drop.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -30 * (1 - drop)),
                child: _Block(text: 'Estudiar · recomendado', color: AppColors.leafDeep, moody: moody, star: true),
              ),
            ),
          ),
          hour('10:00'),
          hour('12:00', child: _Block(text: 'Almuerzo · rutina', color: moody.textMuted, moody: moody)),
        ],
      );
    },
  );
}

class _Block extends StatelessWidget {
  const _Block({required this.text, required this.color, required this.moody, this.star = false});

  final String text;
  final Color color;
  final MoodyColors moody;
  final bool star;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 3),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(10),
      border: Border(left: BorderSide(color: color, width: 3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (star) ...[
          Icon(Icons.auto_awesome_rounded, size: 14, color: color),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

class _FinalCard extends StatelessWidget {
  const _FinalCard();

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MoodyLeaf(size: 150, mood: LeafMood.good),
            const SizedBox(height: 18),
            Text(
              'Todo está preparado.',
              key: const ValueKey('tutorial-ready'),
              textAlign: TextAlign.center,
              style: AppText.headline.copyWith(fontSize: 24, color: moody.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              'Cuéntame, ¿qué tienes por hacer?',
              textAlign: TextAlign.center,
              style: AppText.sectionTitle.copyWith(color: AppColors.electricBlue),
            ),
          ],
        ),
      ),
    );
  }
}

/// Abre el tutorial como pantalla (desde Ajustes) y vuelve al cerrarlo.
Future<void> showTutorial(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (routeContext) => TutorialScreen(onDone: () => Navigator.of(routeContext).pop())),
);
