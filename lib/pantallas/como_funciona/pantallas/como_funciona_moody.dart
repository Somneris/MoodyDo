// Qué hace: 10b · ¿Cómo funciona Moody? (C&A8): una sección por cada parte de la
//   app, y su página (C&A8b) con lo que hace Moody y con qué regla.
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart
// Depende de: comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart,
//   pantallas/como_funciona/componentes/dibujos_animados.dart,
//   pantallas/como_funciona/componentes/tabla_de_pilares.dart
// Notas: «¿Cómo decido?» abre aquí la sección de su paso.
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/pagina_de_lista.dart';
import '../componentes/dibujos_animados.dart';
import '../componentes/tabla_de_pilares.dart';

/// Un bloque de una sección: un título en negrita y su texto. [rule] lo
/// resalta en verde (la regla que decide).
class HowBlock {
  const HowBlock(this.title, this.lines, {this.rule = false});

  final String title;
  final List<String> lines;
  final bool rule;
}

/// Una sección de «¿Cómo funciona Moody?» (C&A8b).
class HowSection {
  const HowSection(this.id, this.icon, this.title, this.blocks);

  final String id;
  final IconData icon;
  final String title;
  final List<HowBlock> blocks;

  Color get color => switch (id) {
    'planificar' => AppColors.electricBlue,
    'reprogramar' => AppColors.amber,
    'atrasadas' => const Color(0xFFFF8A1F),
    'cruces' => AppColors.red,
    'energia' => AppColors.leaf,
    'progreso' => const Color(0xFF8660EE),
    'notificaciones' => AppColors.flame,
    'aprende' => const Color(0xFF17A2B8),
    'rutinas' => const Color(0xFF17A2B8),
    _ => const Color(0xFF4B50CF),
  };
}

/// El texto de C&A8 (sección 10b de la propuesta de diseño), una sección por cada parte de
/// la app. Escrito de tú, sin números salvo en los pilares.
const List<HowSection> kHowSections = [
  HowSection('planificar', Icons.event_available_rounded, 'Cuando planificas', [
    HowBlock('Como una secretaria', ['Miro tu agenda, te pregunto solo lo que falta y te propongo dónde. La hora la confirmas tú.']),
    HowBlock('Qué comparo', ['Los huecos libres de los días y jornadas que pediste. Cada hueco lleva su nota de 0 a 10.']),
    HowBlock('Te recomiendo la mayor nota', [
      'Si pediste una jornada y otra es 1 punto mejor o más, te dejo la tuya pero te recomiendo la otra.',
      'Si no cabe en lo que pediste, nunca me quedo en un no puedo: te digo qué lo ocupa y te propongo otra jornada, otro día o mover algo.',
    ], rule: true),
    HowBlock('Si tú das la hora', ['La reviso. Si está a menos de 1 punto de la mejor, te digo si hay una mejor y cuánto; si tu hora es la mejor, te doy la razón; y si hay un lugar 1 punto mejor, te lo propongo y decides.']),
  ]),
  HowSection('reprogramar', Icons.update_rounded, 'Cuando reprogramas', [
    HowBlock('La misma nota, dos diferencias', ['Busco en los próximos 7 días, desde ahora.', 'Nunca te propongo el lugar actual, porque es el que quieres cambiar.'], rule: true),
    HowBlock('El espacio que queda libre', ['Si le sirve a otra tarea, te la propongo. Si quedan casi iguales, te digo que cualquiera de estas sirve, y si caben dos juntas, también te lo ofrezco.']),
  ]),
  HowSection('atrasadas', Icons.alarm_rounded, 'Con las atrasadas', [
    HowBlock('Tres momentos', [
      'A tiempo: hasta 1 h después de que termina. La marcas con tu carita y el tiempo.',
      'Sin marcar: desde esa hora hasta la medianoche. Te pregunto si la hiciste.',
      'Atrasada: desde las 00:00 del día siguiente.',
    ]),
    HowBlock('Primero pregunto', ['Solo tú sabes si la hiciste, así que no recomiendo nada. Solo si eliges reagendar te recomiendo cuándo, y hoy es una de las opciones.'], rule: true),
    HowBlock('Recordatorio temporal', ['Si olvidas marcar seguido (30 % o más en 14 días), activo un recordatorio 10 min después de que termine cada actividad, y lo apago cuando vuelves a marcar a tiempo (85 % en 7 días).']),
  ]),
  HowSection('cruces', Icons.call_split_rounded, 'Cuando algo se cruza', [
    HowBlock('Te doy tres salidas', ['Buscar otro momento, mover lo otro o guardar las dos a la vez. Siempre eliges tú.']),
    HowBlock('Te recomiendo la primera regla que se cumpla', [
      '1. Si lo otro es fijo y ese día hay otro hueco: otro momento.',
      '2. Si lo otro es flexible, menos importante y tiene otro buen lugar: moverlo.',
      '3. Si las dos son cortas (30 min o menos) y juntar cosas te funciona: las dos a la vez.',
      '4. Si no hay otro hueco y vence ese día: guardarla igual.',
      '5. Si no: otro momento.',
    ], rule: true),
    HowBlock('Nunca te recomiendo', ['Tu horario de sueño. Si guardas algo ahí, lo anoto, y si pasa 3 veces en 14 días te pregunto si cambiaron tus horas de dormir.']),
  ]),
  HowSection('rutinas', Icons.repeat_rounded, 'Con tus rutinas', [
    HowBlock('Son tareas y eventos que se repiten', [
      'Escribe cada martes, todos los jueves, los lunes, entre semana, cada día o cada 15. También está el botón Rutinario, al elegir el día.',
      'Con números hace falta cada o todos los. El 31, en meses más cortos, es el último día.',
      'Si escribes cada martes y mañana a la vez, te pregunto cuál de los dos.',
    ]),
    HowBlock('Funcionan como todo lo demás', ['Cada repetición se marca, gasta energía, cuenta en tu racha y, si no la marcas, queda atrasada. Preparo las de un mes, o tres meses si son por día del mes.']),
    HowBlock('Cambiar o quitar', ['Te pregunto si es solo esta o esta y las que siguen. Lo que ya pasó no cambia. Reprogramar mueve solo esa.']),
    HowBlock('Si chocan dos rutinas', [
      'Lo decides una vez, no día por día: te digo cuándo chocan (cada martes, o cuántas veces en un mes o en 3 meses).',
      '1. Si hay una hora libre en todos sus días, te recomiendo la más cercana.',
      '2. Si no, pasar la otra rutina a una hora libre.',
      '3. También puedes no hacerla esos días o dejarlas juntas. Nunca te bloqueo.',
    ], rule: true),
    HowBlock('Si choca con cosas sueltas', ['Te las muestro en una lista, una por una: moverla, no hacer la rutina ese día o dejarlas juntas.']),
  ]),
  HowSection('energia', Icons.battery_charging_full_rounded, 'Con poca energía', [
    HowBlock('Tu energía sigue reglas fijas', [
      'Empiezas el día según cómo dormiste.',
      'Baja con las horas hasta 5 % a tu hora de dormir, a la mitad de velocidad en tus franjas productivas.',
      'Cada tarea completada resta 3 %, más 3 % por hora; cada evento, 6 % más 2 % por hora. Lo aburrido resta más.',
    ]),
    HowBlock('Si respondes que estás cansado', [
      'Hazla hoy si vence hoy o mañana, o si es alta y no hay un lugar mejor antes de su límite.',
      'Muévela si es baja o media y hay un lugar al menos 1 punto mejor en los próximos 3 días.',
    ], rule: true),
    HowBlock('Nada se mueve solo', ['Siempre lo confirmas tú.']),
  ]),
  HowSection('progreso', Icons.insights_rounded, 'En Progreso', [
    HowBlock('Calidad de planificación', ['De lo que planificaste, cuánto hiciste como lo planeaste. Muy bien desde 85 %, bien desde 70 %, mejorable desde 55 %, regular desde 40 %.']),
    HowBlock('Racha y cumplimiento', ['Racha: días seguidos completando al menos una actividad.', 'Cumplimiento: completadas de las planificadas, en la semana o en 30 días.']),
    HowBlock('Lo que encontré', ['Comparo tus datos reales: tus horarios frente a los míos, tus franjas, tus prioridades, lo que se mueve, las cosas a la vez, tu sueño, marcar a tiempo y tus duraciones.']),
    HowBlock('No invento conclusiones', ['Necesito al menos 2 días de uso y 5 actividades resueltas. Antes te digo cuánto falta.'], rule: true),
  ]),
  HowSection('notificaciones', Icons.notifications_none_rounded, 'En las notificaciones', [
    HowBlock('A la hora', ['Te recuerdo cada actividad a la hora y, si quieres, hasta 2 veces antes (Cuenta y ajustes › Notificaciones).']),
    HowBlock('Sin molestar', ['Si tienes más de 3 tareas sin hora, te mando una sola notificación con todas. Nunca mientras duermes.'], rule: true),
  ]),
  HowSection('aprende', Icons.psychology_rounded, 'Qué aprende de ti', [
    HowBlock('Por categoría y jornada', ['Cuánto cumples. Es el pilar del historial y empieza a contar desde 5 registros.']),
    HowBlock('Tu gasto real y tus duraciones', [
      'Cuánta energía te gastan las tareas de cada categoría, según tu carita y tu tiempo.',
      'Si sueles tardar más de lo que planeas. Solo uso tiempos que tú diste: si eliges No sé, no invento nada.',
    ]),
    HowBlock('Cuánto guardo', ['Todo se guarda 60 días con detalle; lo más antiguo se resume en el historial y en tu racha.'], rule: true),
  ]),
  HowSection('pilares', Icons.calculate_rounded, 'Los 9 pilares y sus puntos', [
    HowBlock('Dos pasos', ['Descarto lo imposible (tu sueño, tus rutinas, lo ocupado y lo que ya pasó) y califico lo que queda de 0 a 10.']),
    HowBlock('Cómo se lee la nota', ['La mejor es la recomendada; posible si queda a menos de 1 punto; menos conveniente si queda a 1 punto o más. Si dos empatan, gana la más temprana.']),
    HowBlock('¿Y la satisfacción?', ['Entra por la energía: lo que te aburre gasta 1,5 veces más. Por eso mando lo aburrido a tus horas con más energía.']),
  ]),
];

/// C&A8 · ¿Cómo funciona Moody?: arriba, lo esencial se reproduce solo; debajo,
/// cada parte con su dibujo y su regla.
class HowMoodyWorksScreen extends StatelessWidget {
  const HowMoodyWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return ListPage(
      key: const ValueKey('how-moody'),
      title: '¿Cómo funciona Moody?',
      subtitle: 'Qué hace Moody por ti en cada parte',
      tone: StageTone.purple,
      children: [
        const _Intro(),
        SizedBox(height: context.px(10)),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
          child: Column(
            children: [
              for (final (i, section) in kHowSections.indexed) ...[
                if (i > 0) Divider(height: 1, color: moody.textPrimary.withValues(alpha: .08)),
                InkWell(
                  key: ValueKey('how-${section.id}'),
                  onTap: () => openHowSection(context, section.id),
                  child: Padding(
                    padding: context.pad(11, 9, 8, 9),
                    child: Row(
                      children: [
                        Container(
                          width: context.px(22),
                          height: context.px(22),
                          decoration: BoxDecoration(color: section.color.withValues(alpha: .15), borderRadius: BorderRadius.circular(context.px(7))),
                          child: Icon(section.icon, size: context.px(12), color: section.color),
                        ),
                        SizedBox(width: context.px(9)),
                        Expanded(child: Text(section.title, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)))),
                        Icon(Icons.chevron_right_rounded, color: moody.textMuted, size: context.px(16)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Abre una sección (C&A8b), por ejemplo desde «¿Cómo decido?».
Future<void> openHowSection(BuildContext context, String id) {
  final section = kHowSections.firstWhere((s) => s.id == id, orElse: () => kHowSections.first);
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _HowSectionPage(section: section)));
}

/// C&A8b · Una sección: en palabras, qué hace Moody y con qué regla.
class _HowSectionPage extends StatelessWidget {
  const _HowSectionPage({required this.section});

  final HowSection section;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    return ListPage(
      key: ValueKey('how-page-${section.id}'),
      title: section.title,
      tone: StageTone.purple,
      children: [
        Reveal(order: 0, child: _DrawingCard(child: _drawing(section.id))),
        if (section.id == 'pilares') const Reveal(order: 1, child: PillarTable()),
        for (final (i, block) in section.blocks.indexed)
          Reveal(
            order: i + 1,
            child: Container(
            margin: EdgeInsets.only(bottom: context.px(8)),
            padding: context.pad(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: block.rule ? Color.alphaBlend(AppColors.leaf.withValues(alpha: .10), MoodySurface.card(context)) : MoodySurface.card(context),
              borderRadius: BorderRadius.circular(context.px(14)),
              border: block.rule ? Border.all(color: green, width: 1.4) : null,
              boxShadow: MoodySurface.shadow(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(block.title, style: AppText.body.copyWith(color: block.rule ? green : moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(12))),
                SizedBox(height: context.px(4)),
                for (final line in block.lines)
                  Padding(
                    padding: EdgeInsets.only(bottom: context.px(3)),
                    child: Text(line, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11), height: 1.4)),
                  ),
              ],
            ),
            ),
          ),
      ],
    );
  }
}

Widget _drawing(String id) => switch (id) {
  'planificar' => const BarsDrawing(bars: [('Hoy por la tarde', 6.9, AppColors.electricBlue), ('Hoy por la noche', 5.6, AppColors.electricBlue), ('Mañana temprano', 8.4, AppColors.leaf)]),
  'reprogramar' => const FlowDrawing(
    steps: [
      (Icons.update_rounded, 'Quieres moverla', AppColors.amber),
      (Icons.search_rounded, 'Busco en los próximos 7 días, sin el lugar actual', AppColors.electricBlue),
      (Icons.event_available_rounded, 'Te recomiendo el mejor', AppColors.leaf),
      (Icons.lightbulb_rounded, 'Y te digo qué hacer con el espacio libre', Color(0xFF8660EE)),
    ],
  ),
  'atrasadas' => const FlowDrawing(
    steps: [
      (Icons.check_circle_rounded, 'A tiempo: hasta 1 h después', AppColors.leaf),
      (Icons.help_rounded, 'Sin marcar: te pregunto si la hiciste', AppColors.amber),
      (Icons.error_rounded, 'Atrasada: desde el día siguiente', Color(0xFFFF8A1F)),
    ],
  ),
  'cruces' || 'rutinas' => const CrossingDrawing(),
  'energia' => const EnergyDrawing(),
  'progreso' => const RingDrawing(),
  'notificaciones' => const FlowDrawing(
    steps: [
      (Icons.notifications_active_rounded, 'Antes, si lo pediste', AppColors.amber),
      (Icons.alarm_rounded, 'A la hora de cada actividad', AppColors.electricBlue),
      (Icons.bedtime_rounded, 'Nunca mientras duermes', Color(0xFF7A55E8)),
    ],
  ),
  'aprende' => const FlowDrawing(
    steps: [
      (Icons.sentiment_satisfied_rounded, 'Me dices cómo te fue y cuánto tardaste', AppColors.leaf),
      (Icons.storage_rounded, 'Lo guardo por categoría y jornada', Color(0xFF17A2B8)),
      (Icons.trending_up_rounded, 'La próxima vez recomiendo mejor', AppColors.electricBlue),
    ],
  ),
  _ => BarsDrawing(max: 3, decimals: 2, bars: [for (final pillar in kPillarTable) (pillar.name, pillar.max, pillar.color)]),
};

class _DrawingCard extends StatelessWidget {
  const _DrawingCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(bottom: context.px(9)),
    padding: context.pad(13, 13, 13, 13),
    decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: MoodySurface.shadow(context)),
    child: child,
  );
}

/// Lo esencial en cuatro pasos, que se reproduce solo al entrar.
class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) => const _DrawingCard(
    child: FlowDrawing(
      key: ValueKey('how-intro'),
      steps: [
        (Icons.edit_rounded, 'Me escribes qué tienes que hacer', AppColors.electricBlue),
        (Icons.filter_alt_rounded, 'Descarto lo imposible: sueño, rutinas y lo ocupado', Color(0xFFFF8A1F)),
        (Icons.calculate_rounded, 'Comparo lo que queda con 8 pilares y le pongo nota', Color(0xFF8660EE)),
        (Icons.eco_rounded, 'Te recomiendo el mejor lugar y por qué', AppColors.leaf),
        (Icons.person_rounded, 'Tú decides, y aprendo de cómo te fue', Color(0xFF17A2B8)),
      ],
    ),
  );
}
