// Qué hace: «¿Cómo funcionas?»: presentación animada del algoritmo: qué busca, qué
//   tipo es y por qué, su árbol de flujo, restricciones, la fórmula con los pesos
//   reales, qué aprende y cómo probarlo.
// Usado por: screens/profile_screen.dart, screens/settings_screen.dart
// Depende de: algorithm/category_memory.dart, algorithm/insights.dart,
//   algorithm/pillar_scorer.dart, algorithm/plan_advisor.dart,
//   algorithm/plan_explainer.dart, motion/motion.dart, theme/app_theme.dart,
//   widgets/leaf_logo.dart
// Notas: Se abre desde Preferencias del Perfil y desde Ajustes.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../algorithm/pillar_scorer.dart' show formatScore;

import '../algorithm/category_memory.dart';
import '../algorithm/insights.dart';
import '../algorithm/plan_advisor.dart';
import '../algorithm/plan_explainer.dart';
import '../motion/motion.dart';
import '../theme/app_theme.dart';
import '../widgets/leaf_logo.dart';

/// «¿Cómo funcionas?»: una presentación animada del algoritmo. Explica qué
/// busca, qué tipo de algoritmo es y por qué, su árbol de flujo, la fórmula
/// con los pesos reales, qué aprende y cómo probarlo. Las cifras salen de las
/// constantes del código.
class AlgorithmTourScreen extends StatefulWidget {
  const AlgorithmTourScreen({super.key});

  static const pages = 10;

  @override
  State<AlgorithmTourScreen> createState() => _AlgorithmTourScreenState();
}

class _AlgorithmTourScreenState extends State<AlgorithmTourScreen> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == AlgorithmTourScreen.pages - 1) {
      Navigator.of(context).maybePop();
      return;
    }
    _pages.nextPage(duration: AppMotion.duration(context, const Duration(milliseconds: 320)), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final cards = <Widget>[
      const _Page(
        title: 'Lo que de verdad hace MoodyDo',
        line: 'El proyecto es el algoritmo: decide cuándo te conviene hacer cada cosa. La app es solo la forma de hablar con él.',
        child: _GoalDemo(),
      ),
      const _Page(
        title: 'Qué tipo de algoritmo soy',
        line: 'Un algoritmo heurístico de puntuación ponderada con restricciones duras y aprendizaje estadístico. Busco una solución buena, rápida y explicable.',
        child: _CompareDemo(),
      ),
      const _Page(
        title: 'Mi árbol de flujo',
        line: 'Funciones primarias en orden. Las de abajo comparten datos: la energía alimenta la puntuación y los avisos; la memoria aprende de lo que eliges.',
        child: _FlowDemo(),
      ),
      const _Page(
        title: 'Primero, lo imposible',
        line: 'Descarto tus horas de sueño, tus rutinas, lo que ya tienes, el pasado y lo que va después de tu fecha límite. Lo que no cabe nunca se ofrece.',
        child: _ConstraintsDemo(),
      ),
      const _Page(
        title: 'Después, la nota de 0 a 10',
        line: 'Cada hueco libre recibe una nota: cada pilar da puntos fijos según una tabla. Lo que más pesa es tu energía en ese momento. Te recomiendo el de mayor nota; tú eliges.',
        child: _FormulaDemo(),
      ),
      const _Page(
        title: 'Cuando algo se cruza',
        line: 'Te doy tres salidas: otro momento, mover lo otro o las dos a la vez. Te recomiendo la primera regla que se cumpla.',
        child: _RulesDemo(
          key: ValueKey('tour-crossing'),
          rules: [
            'Si lo otro es fijo y ese día hay otro hueco: otro momento.',
            'Si lo otro es flexible, menos importante y tiene otro buen lugar: moverlo.',
            'Si las dos son cortas (30 min o menos): las dos a la vez.',
            'Si no hay otro hueco y vence ese día: guardarla igual.',
            'Si no: otro momento.',
          ],
        ),
      ),
      const _Page(
        title: 'Reprogramar, atrasadas y poca energía',
        line: 'Uso la misma nota en todas partes. Solo cambia qué comparo.',
        child: _RulesDemo(
          key: ValueKey('tour-sections'),
          rules: [
            'Reprogramar: busco en los próximos 7 días y nunca te propongo el lugar donde ya está.',
            'Atrasadas: primero te pregunto si la hiciste. Solo si eliges reagendar, te recomiendo cuándo, desde hoy.',
            'Poca energía: lo que vence hoy o mañana, hazlo hoy; lo demás lo muevo si hay un lugar 1 punto mejor en 3 días.',
          ],
        ),
      ),
      const _Page(
        title: 'Lo que aprendo de ti',
        line: 'No entreno un modelo: guardo promedios y conteos por categoría. Así funciono desde el primer día y explico cada número.',
        child: _LearnDemo(),
      ),
      const _Page(
        title: 'Siempre decides tú',
        line: 'Propongo y explico; nunca muevo nada sin tu permiso. Si eliges algo peor, te digo en qué pierde y lo respeto.',
        child: _DecideDemo(),
      ),
      const _Page(
        title: 'Pruébalo',
        line: 'Tres ejercicios para ver el algoritmo trabajando con tus datos.',
        child: _TryDemo(),
      ),
    ];
    return Scaffold(
      key: const ValueKey('algorithm-tour'),
      backgroundColor: moody.background,
      appBar: AppBar(
        backgroundColor: moody.background,
        surfaceTintColor: Colors.transparent,
        title: Text('¿Cómo funciono?', style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                key: const ValueKey('tour-pages'),
                controller: _pages,
                onPageChanged: (value) => setState(() => _index = value),
                children: cards,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < cards.length; i++)
                  AnimatedContainer(
                    duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.leaf : moody.textMuted.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Row(
                children: [
                  TextButton(
                    key: const ValueKey('tour-skip'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('Omitir'),
                  ),
                  const Spacer(),
                  FilledButton(
                    key: const ValueKey('tour-next'),
                    onPressed: _next,
                    child: Text(_index == cards.length - 1 ? 'Entendido' : 'Siguiente'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showAlgorithmTour(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AlgorithmTourScreen()));

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.line, required this.child});

  final String title;
  final String line;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: [
              Text(title, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: 22)),
              const SizedBox(height: 8),
              Text(line, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: 14.5)),
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Bucle de animación de 0 a 1; estático si las animaciones están apagadas.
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
  Widget build(BuildContext context) => AnimatedBuilder(animation: _controller, builder: (context, _) => widget.builder(context, _controller.value));
}

Widget _box(BuildContext context, String text, {Color? color, bool on = true, IconData? icon, bool dashed = false}) {
  final moody = context.moody;
  final accent = color ?? AppColors.electricBlue;
  return AnimatedOpacity(
    duration: const Duration(milliseconds: 250),
    opacity: on ? 1 : 0.18,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: dashed ? Border.all(color: accent.withValues(alpha: 0.5)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: accent), const SizedBox(width: 6)],
          Flexible(child: Text(text, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: 12.5))),
        ],
      ),
    ),
  );
}

class _GoalDemo extends StatelessWidget {
  const _GoalDemo();

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 4200),
    builder: (context, t) {
      final shown = (t * 4).floor();
      return Column(
        children: [
          Transform.scale(scale: 1 + 0.06 * math.sin(t * 2 * math.pi), child: const LeafLogo(size: 54)),
          const SizedBox(height: 12),
          _box(context, 'Tú: «Estudiar mañana a las 9»', icon: Icons.edit_rounded, on: shown >= 0),
          const Icon(Icons.arrow_downward_rounded, size: 18),
          _box(context, 'El algoritmo revisa tu agenda, tu energía y tu historial', color: AppColors.leafDeep, icon: Icons.auto_awesome_rounded, on: shown >= 1),
          const Icon(Icons.arrow_downward_rounded, size: 18),
          _box(context, 'Te propone el mejor momento y te dice por qué', color: AppColors.leafDeep, icon: Icons.event_available_rounded, on: shown >= 2),
          const Icon(Icons.arrow_downward_rounded, size: 18),
          _box(context, 'Tú decides; él aprende', icon: Icons.person_rounded, on: shown >= 3),
        ],
      );
    },
  );
}

class _CompareDemo extends StatelessWidget {
  const _CompareDemo();

  static const _rows = [
    ('Aprendizaje automático', 'Necesita muchos datos tuyos y no explica sus decisiones.', Icons.memory_rounded, AppColors.flame),
    ('Resolutor exacto', 'Busca la agenda perfecta: rígido, lento y sin tus preferencias.', Icons.grid_on_rounded, AppColors.amber),
    ('«Primer hueco libre»', 'Rápido, pero no mira tu energía, tu prioridad ni lo que viene después.', Icons.fast_forward_rounded, AppColors.amber),
    ('MoodyDo: heurístico ponderado', 'Rápido, explicable, respeta lo imposible y aprende de ti con pocos datos.', Icons.eco_rounded, AppColors.leafDeep),
  ];

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 5200),
    builder: (context, t) {
      final active = math.min(_rows.length - 1, (t * (_rows.length + 1)).floor());
      final moody = context.moody;
      return Column(
        children: [
          for (var i = 0; i < _rows.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: i == active ? _rows[i].$4.withValues(alpha: 0.14) : moody.surface,
                borderRadius: BorderRadius.circular(14),
                border: i == _rows.length - 1 ? Border.all(color: AppColors.leaf) : null,
              ),
              child: Row(
                children: [
                  Icon(_rows[i].$3, color: _rows[i].$4),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_rows[i].$1, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
                        Text(_rows[i].$2, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5)),
                      ],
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

class _FlowDemo extends StatelessWidget {
  const _FlowDemo();

  static const _main = [
    ('Texto', 'Complemento: entiende «mañana a las 9»', Icons.edit_note_rounded, true),
    ('Validación', 'Pide solo lo necesario según la importancia', Icons.rule_rounded, false),
    ('Restricciones duras', 'Sueño, rutinas, agenda, límite', Icons.block_rounded, false),
    ('Puntuación', 'Siete criterios con su peso', Icons.calculate_rounded, false),
    ('Conversación', 'Recomienda día, jornada y posición', Icons.forum_rounded, false),
    ('Tú eliges la hora', 'Nada se guarda sin ti', Icons.touch_app_rounded, false),
    ('Memoria', 'Aprende duraciones y patrones', Icons.psychology_rounded, false),
  ];

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 7000),
    builder: (context, t) {
      final shown = (t * (_main.length + 2)).floor();
      final moody = context.moody;
      return Column(
        key: const ValueKey('tour-flow'),
        children: [
          for (var i = 0; i < _main.length; i++) ...[
            _box(
              context,
              '${_main[i].$1} · ${_main[i].$2}',
              icon: _main[i].$3,
              color: _main[i].$4 ? moody.textMuted : AppColors.leafDeep,
              dashed: _main[i].$4,
              on: shown >= i,
            ),
            if (i < _main.length - 1) Icon(Icons.arrow_downward_rounded, size: 16, color: moody.textMuted),
          ],
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              _box(context, 'Energía → puntuación y avisos', color: AppColors.amber, icon: Icons.bolt_rounded, on: shown >= _main.length),
              _box(context, 'Vencidas → memoria y calidad', color: AppColors.flame, icon: Icons.history_rounded, on: shown >= _main.length),
              _box(context, 'Recomendaciones ← memoria', color: AppColors.electricBlue, icon: Icons.tips_and_updates_rounded, on: shown >= _main.length + 1),
            ],
          ),
        ],
      );
    },
  );
}

class _ConstraintsDemo extends StatelessWidget {
  const _ConstraintsDemo();

  @override
  Widget build(BuildContext context) => _Loop(
    duration: const Duration(milliseconds: 4200),
    builder: (context, t) {
      final moody = context.moody;
      final cut = (t * 4).floor();
      Widget block(String label, int from, int to, Color color, int step) => Positioned(
        left: 0,
        right: 0,
        top: (from - 6) * 14.0,
        height: (to - from) * 14.0,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: cut >= step ? 1 : 0,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
          ),
        ),
      );
      return SizedBox(
        height: 18 * 14.0,
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Stack(
                children: [
                  for (var h = 6; h <= 24; h += 3)
                    Positioned(top: (h - 6) * 14.0 - 6, child: Text('$h:00', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11))),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: Container(decoration: BoxDecoration(color: AppColors.leaf.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)))),
                  block('Sueño', 6, 7, AppColors.electricBlue, 1),
                  block('Sueño', 23, 24, AppColors.electricBlue, 1),
                  block('Rutina: almuerzo', 12, 13, moody.textMuted, 2),
                  block('Clase (ya la tienes)', 8, 10, AppColors.flame, 3),
                  block('Ya pasó', 6, 7, moody.textMuted, 3),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// La nota de 0 a 10: el máximo de cada pilar y un ejemplo con dos huecos.
class _FormulaDemo extends StatelessWidget {
  const _FormulaDemo();

  /// (pilar, máximo, mañana, tarde) del ejemplo de la propuesta.
  static const pillars = [
    ('Energía y franjas', 3.0, 3.0, 1.5),
    ('Importancia', 1.5, 1.5, 1.2),
    ('Jornada pedida', 1.5, 0.75, 0.75),
    ('Fecha límite', 1.0, 0.5, 0.5),
    ('No juntar lo exigente', 1.0, 1.0, 1.0),
    ('Carga del día', 0.75, 0.45, 0.45),
    ('Tu historial', 0.75, 0.75, 0.45),
    ('Variedad del día', 0.5, 0.25, 0.25),
  ];

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    double total(int column) => pillars.fold(0.0, (sum, p) => sum + (column == 0 ? p.$3 : p.$4));
    return _Loop(
      duration: const Duration(milliseconds: 4000),
      builder: (context, t) {
        final grow = Curves.easeOutCubic.transform((t * 1.6).clamp(0.0, 1.0));
        return Column(
          key: const ValueKey('tour-formula'),
          children: [
            Text('nota = suma de los pilares (máx. 10)', style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 16)),
            const SizedBox(height: 10),
            for (final (label, max, _, _) in pillars)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(width: 132, child: Text(label, style: AppText.caption.copyWith(color: moody.textSecondary))),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: (max / 3.0 * grow).clamp(0.02, 1.0),
                          child: Container(height: 10, decoration: BoxDecoration(color: AppColors.leaf, borderRadius: BorderRadius.circular(5))),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(formatScore(max), key: ValueKey('tour-weight-$label'), textAlign: TextAlign.right, style: AppText.caption.copyWith(color: moody.textPrimary)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text('Ejemplo: «Estudiar mañana», importancia alta', style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: _box(context, 'Mañana → ${formatScore(total(0))}', color: AppColors.leafDeep, icon: Icons.emoji_events_rounded)),
                const SizedBox(width: 8),
                Expanded(child: _box(context, 'Tarde → ${formatScore(total(1))}', color: AppColors.amber)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'En la mañana tiene más energía, es su franja y cumple más ahí. Si la diferencia es de 1 punto o más, te recomiendo otra opción.',
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 12),
            ),
          ],
        );
      },
    );
  }
}

/// Reglas numeradas, en palabras.
class _RulesDemo extends StatelessWidget {
  const _RulesDemo({super.key, required this.rules});

  final List<String> rules;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      children: [
        for (final (i, rule) in rules.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.leaf.withValues(alpha: .16)),
                  child: Text('${i + 1}', style: AppText.pill.copyWith(color: AppColors.leafDeep, fontSize: 13)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(rule, style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 14.5))),
              ],
            ),
          ),
      ],
    );
  }
}

class _LearnDemo extends StatelessWidget {
  const _LearnDemo();

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Duración real', 'Con ${CategoryMemory.minDurationSamples} tareas terminadas te sugiero cuánto suelen tomarte.', Icons.timelapse_rounded),
      ('Margen', 'Si sueles tardar más, busco huecos con un colchón (máximo ${CategoryMemory.maxMarginMinutes} min).', Icons.space_bar_rounded),
      ('Patrones', 'Con ${CategoryMemory.minPatternSamples} registros y ${(CategoryMemory.reschedulePatternRate * 100).round()} % movidas, te aviso que esa categoría se mueve mucho.', Icons.repeat_rounded),
      ('Franjas', 'Cuento cuánto cumples en cada parte del día (desde ${PlanExplainer.minPeriodSamples} casos lo uso).', Icons.schedule_rounded),
      ('Recomendaciones', 'Solo hablo con al menos ${InsightEngine.minSamples} registros y siempre con las cifras.', Icons.tips_and_updates_rounded),
      ('Sin duración', 'Busco con ${PlanAdvisor.nominalMinutes} min o lo que suele tomarte, pero no lo guardo.', Icons.help_outline_rounded),
    ];
    return _Loop(
      duration: const Duration(milliseconds: 6000),
      builder: (context, t) {
        final shown = (t * (rows.length + 1)).floor();
        return Column(
          children: [
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: _box(context, '${rows[i].$1}: ${rows[i].$2}', icon: rows[i].$3, color: AppColors.leafDeep, on: shown >= i),
              ),
          ],
        );
      },
    );
  }
}

class _DecideDemo extends StatelessWidget {
  const _DecideDemo();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _box(context, 'La hora: yo recomiendo dónde (día, jornada y antes o después de qué) y tú la marcas', icon: Icons.touch_app_rounded, color: AppColors.leafDeep),
      const SizedBox(height: 6),
      _box(context, 'Agendar en tu sueño o en una rutina, si lo necesitas (te aviso y lo registro)', icon: Icons.bedtime_rounded),
      const SizedBox(height: 6),
      _box(context, 'Quedarte con tu jornada aunque otra sea mejor: te digo por qué (si son ${PlanExplainer.noticeableGap.round()} puntos o más)', icon: Icons.priority_high_rounded, color: AppColors.amber),
      const SizedBox(height: 6),
      _box(context, 'Nada cambia en tu perfil sin ti: solo sugiero', icon: Icons.lock_rounded),
    ],
  );
}

class _TryDemo extends StatelessWidget {
  const _TryDemo();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _box(context, '1. Escribe «Estudiar hoy» sin hora y guarda: te preguntaré la jornada y te mostraré dónde cabe, con su porqué.', icon: Icons.looks_one_rounded, color: AppColors.leafDeep),
      const SizedBox(height: 6),
      _box(context, '2. Escribe un evento «Reunión mañana de 3 a 4» que se cruce con algo: elige guardarlo igual, mover el otro o buscar otro momento.', icon: Icons.looks_two_rounded, color: AppColors.leafDeep),
      const SizedBox(height: 6),
      _box(context, '3. Abre el panel de energía: mira la curva del día y cuánto baja por hora. Completa algo y mira cuánto gastó.', icon: Icons.looks_3_rounded, color: AppColors.leafDeep),
    ],
  );
}
