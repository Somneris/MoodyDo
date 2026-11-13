// Qué hace: Textos de cada parte del algoritmo (planificación, porqué, energía,
//   calidad, recomendaciones, memoria, origen y vencidas): qué hace, su regla y
//   cómo comprobarlo.
// Usado por: screens/profile_screen.dart, widgets/moody_badge.dart,
//   widgets/moody_dialogs.dart, widgets/plan_conversation.dart,
//   widgets/task_sheets.dart
// Depende de: algorithm/category_memory.dart, algorithm/energy_curve.dart,
//   algorithm/insights.dart, algorithm/plan_advisor.dart,
//   algorithm/plan_explainer.dart, algorithm/slot_scorer.dart
// Notas: Las cifras salen de las constantes reales del código.
import 'category_memory.dart';
import 'energy_curve.dart';
import 'insights.dart';
import 'plan_advisor.dart';
import 'plan_explainer.dart';
import 'slot_scorer.dart';

/// Partes de la app que son del algoritmo (lo fundamental del proyecto). Cada
/// una se marca con la insignia «Moody» y explica cómo funciona. Las cifras
/// salen de las constantes reales del código, no se escriben a mano.
enum AlgorithmTopic { planning, why, energy, quality, insights, memory, origin, overdue }

class TopicText {
  const TopicText({required this.title, required this.what, required this.rule, required this.check});

  final String title;

  /// Qué hace, en una frase.
  final String what;

  /// La regla heurística que aplica, con sus números.
  final String rule;

  /// Cómo comprobarlo en la app.
  final String check;
}

String _percent(double value) => '${(value * 100).round()} %';

TopicText topicText(AlgorithmTopic topic) {
  final weights = SlotScoringWeights();
  switch (topic) {
    case AlgorithmTopic.planning:
      return TopicText(
        title: 'Cómo elijo un horario',
        what: 'Primero descarto lo imposible y después puntúo cada espacio libre de 0 a 100.',
        rule:
            'Restricciones duras: tus horas de sueño, tus rutinas, lo que ya tienes, el pasado y la fecha límite. '
            'Puntaje = suma de cada criterio por su peso: prioridad ${_percent(weights.priority)}, energía ${_percent(weights.energyCompatibility)}, '
            'urgencia ${_percent(weights.urgency)}, hora deseada ${_percent(weights.temporalIntent)}, satisfacción ${_percent(weights.satisfaction)}, '
            'preferencias ${_percent(weights.preferences)} y equilibrio entre categorías ${_percent(weights.categoryBalance)}. Te muestro como máximo 3 opciones.',
        check: 'Toca «Ver por qué» en una opción: verás el puntaje de cada criterio y los datos de tu agenda que usé.',
      );
    case AlgorithmTopic.why:
      return TopicText(
        title: 'Por qué te lo recomiendo',
        what: 'Cada razón sale de un dato real: tu agenda, tu energía estimada o tu historial.',
        rule:
            'Miro lo que tienes justo antes y después (hasta ${PlanExplainer.neighbourWindow.inHours} h), si algo es exigente, tu energía a esa hora, '
            'tus franjas productivas, cuánto cumples en esa franja (con al menos ${PlanExplainer.minPeriodSamples} casos), '
            'si el día o el siguiente están cargados (${PlanExplainer.busyCount} actividades o ${PlanExplainer.busyMinutes ~/ 60} h) y tu fecha límite. '
            'Si eliges algo con ${PlanExplainer.noticeableGap.round()} puntos menos que lo mejor, te digo en qué pierde.',
        check: 'Abre el calendario de ese día y compara: lo que menciono debe estar ahí.',
      );
    case AlgorithmTopic.energy:
      return TopicText(
        title: 'Cómo calculo tu energía',
        what: 'Son reglas fijas, como en un juego: no te la pregunto durante el día.',
        rule:
            'Empiezas con ${EnergyCurve.morningGreat.round()} %, ${EnergyCurve.morningNormal.round()} % o ${EnergyCurve.morningTired.round()} % según «¿Cómo amaneciste?» '
            'y bajas en línea recta hasta ${EnergyCurve.endOfDay.round()} % a tu hora de dormir. En tus franjas productivas (modo Focus) bajas a la mitad. '
            'Completar una tarea gasta ${EnergyCurve.taskCost.round()} %; un evento ${EnergyCurve.eventBase.round()} % más ${EnergyCurve.eventPerHour.round()} % por hora '
            '(hasta ${EnergyCurve.eventMax.round()} %). Terminar «normal» gasta un 25 % más y «aburrida», un 50 % más. '
            'Descansar suma ${EnergyCurve.restPer30.round()} % cada 30 minutos, hasta ${EnergyCurve.restMaxPerDay.round()} % al día. '
            'Al recomendar, comparo la energía que tendrás en cada momento con lo que suele gastar esa categoría.',
        check: 'Abre el panel de energía: verás la curva del día, cuánto baja por hora y lo que gastaste hoy.',
      );
    case AlgorithmTopic.quality:
      return const TopicText(
        title: 'Calidad de planificación',
        what: 'Cuánto de lo que planificaste en los últimos 30 días ocurrió como estaba previsto.',
        rule:
            'Cuento lo completado en su horario frente a lo reprogramado, lo no realizado y lo eliminado. '
            'Muy bien desde 85 %, bien desde 70 %, mejorable desde 55 %, regular desde 40 %.',
        check: 'Abre la calidad para ver cada lista con sus actividades.',
      );
    case AlgorithmTopic.insights:
      return TopicText(
        title: 'De dónde salen mis recomendaciones',
        what: 'Comparo lo que declaraste con lo que de verdad hiciste.',
        rule:
            'Solo hablo con al menos ${InsightEngine.minSamples} registros. Comparo el tiempo real de cada categoría con el que quieres darle, '
            'tus franjas declaradas con las horas en que terminas, y cuántas veces agendas en tu sueño o tus rutinas '
            '(desde ${InsightEngine.outOfHoursPattern} veces te sugiero revisarlos). Nunca cambio tu perfil sola.',
        check: 'Cada recomendación muestra las cifras de las que sale.',
      );
    case AlgorithmTopic.memory:
      return TopicText(
        title: 'Lo que aprendo de cada categoría',
        what: 'Guardo promedios y conteos, no tus tareas, así que sobrevive a la limpieza de datos.',
        rule:
            'Con ${CategoryMemory.minDurationSamples} o más tareas terminadas sugiero su duración real y dejo margen si sueles tardar más '
            '(máximo ${CategoryMemory.maxMarginMinutes} min). Con ${CategoryMemory.minPatternSamples} registros y ${_percent(CategoryMemory.reschedulePatternRate)} o más '
            'reprogramadas, te aviso que esa categoría se mueve mucho. Sin duración, busco con ${PlanAdvisor.nominalMinutes} min, pero no se guarda.',
        check: 'Al completar, dime cuánto tardaste: después verás la duración sugerida.',
      );
    case AlgorithmTopic.origin:
      return const TopicText(
        title: 'Quién eligió el horario',
        what: 'Distingo lo que yo recomendé de lo que tú elegiste.',
        rule:
            'Si lo elegiste tú y hoy veo un horario con al menos 10 puntos más, te digo cuál y por qué. '
            'Si lo recomendé yo, guardo la razón que te di en ese momento.',
        check: 'Abre una actividad que hayas puesto a mano y compara con lo que te propongo.',
      );
    case AlgorithmTopic.overdue:
      return const TopicText(
        title: 'Lo que quedó sin hacer',
        what: 'Una actividad se considera atrasada desde el día siguiente al programado.',
        rule:
            'Te pregunto qué pasó: hecha, no hecha o ya no la necesitas. Si la reagendas, nada cambia hasta que eliges un horario nuevo. '
            'Reprogramar (antes) y reagendar (después) se cuentan por separado y alimentan la calidad y la memoria.',
        check: 'Mira «Reprogramadas» en el inicio: verás el horario original frente al nuevo.',
      );
  }
}
