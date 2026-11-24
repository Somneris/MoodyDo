// Qué hace: 6 · Preguntas de Moody: «¿La hiciste?» (MK1, AT2) y poca energía (EN1,
//   EN2).
// Usado por: comun/navegacion/flujos.dart
// Depende de: algoritmo/curva_de_energia.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/luz_de_fondo.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart
import 'package:flutter/material.dart';

import '../../../algoritmo/curva_de_energia.dart';
import '../../../modelos/actividad.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/componentes/sesion_con_moody.dart';

/// AT2 / MK1: «¿La hiciste?». Solo pregunta, sin recomendar nada: solo la
/// persona sabe si la hizo. Reagendar abre después la recomendación.
Future<OverdueAnswer?> showOverdueDialog(BuildContext context, Task task, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final end = task.scheduledEnd ?? task.deadline ?? task.scheduledDate;
  final days = end == null ? 0 : DateTime(at.year, at.month, at.day).difference(DateTime(end.year, end.month, end.day)).inDays;
  final since = days <= 0 ? 'Terminó hoy y sigue sin marcar.' : days == 1 ? 'Pasó 1 día desde que terminó, sin marcarla.' : 'Pasaron $days días desde que terminó, sin marcarla.';
  return showSessionQuestion<OverdueAnswer>(
    context,
    eyebrow: days <= 0 ? 'Sin marcar' : 'Atrasada',
    message: '¿Hiciste **${task.title}**?',
    detail: task.reagendaCount > 0 ? '$since Ya la habías movido antes.' : since,
    orb: OrbMood.alert,
    tone: StageTone.orange,
    work: task,
    options: [
      SessionOption('overdue-done', 'Sí, la hice', OverdueAnswer.done, icon: Icons.check_rounded, detail: 'carita, tiempo y hora'),
      SessionOption('overdue-not-done', 'No, reagendarla', OverdueAnswer.notDone, icon: Icons.event_repeat_rounded, detail: 'te digo cuándo'),
      SessionOption('overdue-cancel', 'Ya no la necesito', OverdueAnswer.cancelled, icon: Icons.close_rounded),
    ],
  );
}

/// Qué hacer si queda poca energía cerca de dormir y aún hay pendientes.
enum SlowDownChoice { rest, reorganize }

/// EN: con poca energía, descansar o mover algo para mañana.
Future<SlowDownChoice?> showSlowDownDialog(BuildContext context, Task next, {required double energy}) => showSessionQuestion<SlowDownChoice>(
  context,
  eyebrow: 'Energía ${energy.round()} %',
  message: 'Te queda poca energía. ¿Movemos algo para mañana y descansas?',
  detail: 'Tu energía es ${EnergyCurve.levelWord(energy)} (${energy.round()} %) y aún tienes **${next.title}**.',
  orb: OrbMood.alert,
  tone: StageTone.orange,
  work: next,
  options: [
    SessionOption('slow-reorganize', 'Mover ${next.title}', SlowDownChoice.reorganize, icon: Icons.event_repeat_rounded, recommended: (next.importance ?? 2) < 3),
    SessionOption('slow-rest', 'Tomar un descanso', SlowDownChoice.rest, icon: Icons.self_improvement_rounded),
    const SessionOption('slow-continue', 'Sigo como voy', null, icon: Icons.bolt_rounded),
  ],
);
