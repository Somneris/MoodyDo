// Qué hace: 10b · El recorrido animado del algoritmo («Verlo paso a paso» en C&A8).
// Usado por: pantallas/como_funciona/pantallas/como_funciona_moody.dart
// Depende de: comun/diseno/tema.dart,
//   pantallas/como_funciona/componentes/demostraciones_del_recorrido.dart
import 'package:flutter/material.dart';


import '../../../comun/diseno/tema.dart';
import '../componentes/demostraciones_del_recorrido.dart';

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
      const TourPage(
        title: 'Lo que de verdad hace MoodyDo',
        line: 'El proyecto es el algoritmo: decide cuándo te conviene hacer cada cosa. La app es solo la forma de hablar con él.',
        child: GoalDemo(),
      ),
      const TourPage(
        title: 'Qué tipo de algoritmo soy',
        line: 'Un algoritmo heurístico de puntuación ponderada con restricciones duras y aprendizaje estadístico. Busco una solución buena, rápida y explicable.',
        child: CompareDemo(),
      ),
      const TourPage(
        title: 'Mi árbol de flujo',
        line: 'Funciones primarias en orden. Las de abajo comparten datos: la energía alimenta la puntuación y los avisos; la memoria aprende de lo que eliges.',
        child: FlowDemo(),
      ),
      const TourPage(
        title: 'Primero, lo imposible',
        line: 'Descarto tus horas de sueño, tus rutinas, lo que ya tienes, el pasado y lo que va después de tu fecha límite. Lo que no cabe nunca se ofrece.',
        child: ConstraintsDemo(),
      ),
      const TourPage(
        title: 'Después, la nota de 0 a 10',
        line: 'Cada hueco libre recibe una nota: cada pilar da puntos fijos según una tabla. Lo que más pesa es tu energía en ese momento. Te recomiendo el de mayor nota; tú eliges.',
        child: FormulaDemo(),
      ),
      const TourPage(
        title: 'Cuando algo se cruza',
        line: 'Te doy tres salidas: otro momento, mover lo otro o las dos a la vez. Te recomiendo la primera regla que se cumpla.',
        child: RulesDemo(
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
      const TourPage(
        title: 'Reprogramar, atrasadas y poca energía',
        line: 'Uso la misma nota en todas partes. Solo cambia qué comparo.',
        child: RulesDemo(
          key: ValueKey('tour-sections'),
          rules: [
            'Reprogramar: busco en los próximos 7 días y nunca te propongo el lugar donde ya está.',
            'Atrasadas: primero te pregunto si la hiciste. Solo si eliges reagendar, te recomiendo cuándo, desde hoy.',
            'Poca energía: lo que vence hoy o mañana, hazlo hoy; lo demás lo muevo si hay un lugar 1 punto mejor en 3 días.',
          ],
        ),
      ),
      const TourPage(
        title: 'Lo que aprendo de ti',
        line: 'No entreno un modelo: guardo promedios y conteos por categoría. Así funciono desde el primer día y explico cada número.',
        child: LearnDemo(),
      ),
      const TourPage(
        title: 'Siempre decides tú',
        line: 'Propongo y explico; nunca muevo nada sin tu permiso. Si eliges algo peor, te digo en qué pierde y lo respeto.',
        child: DecideDemo(),
      ),
      const TourPage(
        title: 'Pruébalo',
        line: 'Tres ejercicios para ver el algoritmo trabajando con tus datos.',
        child: TryDemo(),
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
