// Qué hace: 10b · ¿Cómo funciona Moody? (C&A8): una sección por cada parte de la
//   app, y su página (C&A8b) con lo que hace Moody y con qué regla.
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart
// Depende de: comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart,
//   pantallas/como_funciona/pantallas/recorrido_del_algoritmo.dart
// Notas: «¿Cómo decido?» abre aquí la sección de su paso. El recorrido animado
//   sigue en recorrido_del_algoritmo.dart.
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/pagina_de_lista.dart';
import 'recorrido_del_algoritmo.dart';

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
}

/// El texto de C&A8 (sección 10b del artifact), una sección por cada parte de
/// la app. Escrito de tú, sin números salvo en los pilares.
const List<HowSection> kHowSections = [
  HowSection('planificar', Icons.event_available_rounded, 'Cuando planificas', [
    HowBlock('Como una secretaria', ['Miro tu agenda, te pregunto solo lo que falta y te propongo dónde. La hora la confirmas tú.']),
    HowBlock('Qué comparo', ['Los huecos libres de los días y jornadas que pediste. Cada hueco lleva su nota de 0 a 10.']),
    HowBlock('Te recomiendo la mayor nota', [
      'Si pediste una jornada y otra es 1 punto mejor o más, te dejo la tuya pero te recomiendo la otra.',
      'Si no cabe en lo que pediste, nunca me quedo en «no puedo»: te digo qué lo ocupa y te propongo otra jornada, otro día o mover algo.',
    ], rule: true),
    HowBlock('Si tú das la hora', ['La reviso. Si está a menos de 1 punto de la mejor, te digo «Está libre y me gusta»; si hay un lugar 1 punto mejor, te lo propongo y decides.']),
  ]),
  HowSection('reprogramar', Icons.update_rounded, 'Cuando reprogramas', [
    HowBlock('La misma nota, dos diferencias', ['Busco en los próximos 7 días, desde ahora.', 'Nunca te propongo el lugar actual, porque es el que quieres cambiar.'], rule: true),
    HowBlock('El espacio que queda libre', ['Si le sirve a otra tarea, te la propongo. Si quedan casi iguales, te digo «cualquiera de estas», y si caben dos juntas, también te lo ofrezco.']),
  ]),
  HowSection('atrasadas', Icons.alarm_rounded, 'Con las atrasadas', [
    HowBlock('Tres momentos', [
      'A tiempo: hasta 1 h después de que termina. La marcas con tu carita y el tiempo.',
      'Sin marcar: desde esa hora hasta la medianoche. Te pregunto «¿La hiciste?».',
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
  HowSection('energia', Icons.battery_charging_full_rounded, 'Con poca energía', [
    HowBlock('Tu energía sigue reglas fijas', [
      'Empiezas el día según cómo dormiste.',
      'Baja con las horas hasta 5 % a tu hora de dormir, a la mitad de velocidad en tus franjas productivas.',
      'Cada tarea completada resta 3 % y cada evento 6 %, más 2 % por hora. Lo aburrido resta más.',
    ]),
    HowBlock('Si respondes «Cansado»', [
      'Hazla hoy si vence hoy o mañana, o si es alta y no hay un lugar mejor antes de su límite.',
      'Muévela si es baja o media y hay un lugar al menos 1 punto mejor en los próximos 3 días.',
    ], rule: true),
    HowBlock('Nada se mueve solo', ['Siempre lo confirmas tú.']),
  ]),
  HowSection('progreso', Icons.insights_rounded, 'En Progreso', [
    HowBlock('Calidad de planificación', ['De lo que planificaste, cuánto hiciste como lo planeaste. Muy bien desde 85 %, bien desde 70 %, mejorable desde 55 %, regular desde 40 %.']),
    HowBlock('Racha y cumplimiento', ['Racha: días seguidos completando al menos una actividad.', 'Cumplimiento: completadas de las planificadas, en la semana o en 30 días.']),
    HowBlock('Lo que encontré', ['Comparo tus datos reales: tus horarios frente a los míos, tus franjas, tus prioridades, lo que se mueve, las cosas a la vez, tu sueño, marcar a tiempo y tus duraciones.']),
    HowBlock('No invento conclusiones', ['Necesito al menos 7 días de uso y 10 actividades resueltas. Antes te digo cuánto falta.'], rule: true),
  ]),
  HowSection('notificaciones', Icons.notifications_none_rounded, 'En las notificaciones', [
    HowBlock('A la hora', ['Te recuerdo cada actividad a la hora y, si quieres, hasta 2 veces antes (Cuenta y ajustes › Notificaciones).']),
    HowBlock('Sin molestar', ['Si tienes más de 3 tareas sin hora, te mando una sola notificación con todas. Nunca mientras duermes.'], rule: true),
  ]),
  HowSection('aprende', Icons.psychology_rounded, 'Qué aprende de ti', [
    HowBlock('Por categoría y jornada', ['Cuánto cumples. Es el pilar del historial y empieza a contar desde 5 registros.']),
    HowBlock('Tu gasto real y tus duraciones', [
      'Cuánta energía te gastan las tareas de cada categoría, según tu carita y tu tiempo.',
      'Si sueles tardar más de lo que planeas. Solo uso tiempos que tú diste: si eliges «No sé», no invento nada.',
    ]),
    HowBlock('Cuánto guardo', ['Todo se guarda 60 días con detalle; lo más antiguo se resume en el historial y en tu racha.'], rule: true),
  ]),
  HowSection('pilares', Icons.calculate_rounded, 'Los 9 pilares y sus puntos', [
    HowBlock('Dos pasos', ['Descarto lo imposible (tu sueño, tus rutinas, lo ocupado y lo que ya pasó) y califico lo que queda de 0 a 10.']),
    HowBlock('Los pilares, de lo que más pesa a lo que menos', [
      '1. Disponibilidad: si no cabe, nada más importa.',
      '2. Tu energía y tus franjas productivas: 3,0.',
      '3. Importancia: qué tan pronto, 1,5.',
      '3. La jornada que pediste: 1,5.',
      '4. Fecha límite: 1,0.',
      '4. No juntar lo exigente: 1,0.',
      '5. Carga del día: 0,75.',
      '5. Tu historial en esa jornada: 0,75.',
      '6. Variedad del día: 0,5.',
    ], rule: true),
    HowBlock('Cómo se lee la nota', ['La mejor es la recomendada; «posible» si queda a menos de 1 punto; «menos conveniente» si queda a 1 punto o más. Si dos empatan, gana la más temprana.']),
    HowBlock('¿Y la satisfacción?', ['Entra por la energía: lo que te aburre gasta 1,5 veces más. Por eso mando lo aburrido a tus horas con más energía.']),
  ]),
];

/// C&A8 · ¿Cómo funciona Moody?: qué hace Moody por ti en cada parte. Al
/// final, el recorrido animado.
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
                          decoration: BoxDecoration(color: MoodySurface.raised(context), borderRadius: BorderRadius.circular(context.px(7))),
                          child: Icon(section.icon, size: context.px(12), color: const Color(0xFF8660EE)),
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
        SizedBox(height: context.px(10)),
        Center(
          child: TextButton.icon(
            key: const ValueKey('how-tour'),
            onPressed: () => showAlgorithmTour(context),
            icon: Icon(Icons.play_circle_outline_rounded, size: context.px(13)),
            label: Text('Verlo paso a paso', style: AppText.pill.copyWith(fontSize: context.px(11))),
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
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF0B9A64);
    return ListPage(
      key: ValueKey('how-page-${section.id}'),
      title: section.title,
      tone: StageTone.purple,
      children: [
        for (final block in section.blocks)
          Container(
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
      ],
    );
  }
}
