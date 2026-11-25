// Qué hace: Crear, cambiar y quitar rutinas: resuelve sus choques y pregunta si el
//   cambio es solo en esta o en las que siguen.
// Usado por: comun/navegacion/flujos.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: algoritmo/choques_de_rutinas.dart,
//   comun/componentes/aviso_breve.dart, comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/emoji.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/hojas_y_ventanas.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/tema.dart,
//   comun/navegacion/abrir_sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart, modelos/rutina.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   servicios/formato_de_hora.dart, paquete provider
// Notas: Nunca bloquea: siempre se pueden dejar juntas.
import '../componentes/aviso_breve.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../algoritmo/choques_de_rutinas.dart';
import '../../estado/controlador_de_la_app.dart';
import '../../modelos/actividad.dart';
import '../../modelos/rutina.dart';
import '../../pantallas/completar/pantallas/lista_de_atrasadas.dart';
import '../../servicios/formato_de_hora.dart';
import '../componentes/botones_y_tarjetas.dart';
import '../componentes/emoji.dart';
import '../componentes/esfera_moody.dart';
import '../componentes/hojas_y_ventanas.dart';
import '../componentes/sesion_con_moody.dart';
import '../diseno/escala.dart';
import '../diseno/luz_de_fondo.dart';
import '../diseno/tema.dart';
import 'abrir_sesion_con_moody.dart';
import 'flujos.dart';

/// Crear, cambiar y quitar rutinas. Moody avisa con qué chocan y propone, pero
/// nunca bloquea: siempre se pueden dejar juntas.
class RoutineFlows {
  RoutineFlows._();

  static String _clock(int minute) => TimeFormat.clockMinutes(minute);

  /// Lo que se repite, sin nada de una repetición en particular.
  static Task templateOf(Task task, DateTime day) => Task(
    id: null,
    title: task.title,
    description: task.description,
    type: task.type,
    category: task.category,
    importance: task.importance,
    complexity: task.complexity,
    satisfaction: task.satisfaction,
    mood: task.mood,
    allDay: task.allDay,
    scheduledDate: day,
    scheduledHour: task.allDay ? null : task.scheduledHour,
    scheduledMinute: task.allDay ? null : task.scheduledMinute,
    durationMinutes: task.allDay ? null : task.durationMinutes,
    schedulingFlexibility: task.schedulingFlexibility,
  );

  /// Una rutina nueva: empieza hoy, o mañana si su hora ya pasó.
  static Routine build(Task draft, RoutineRule rule, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final late = draft.scheduledHour != null && !draft.allDay && draft.scheduledHour! * 60 + (draft.scheduledMinute ?? 0) <= now.hour * 60 + now.minute;
    final from = late ? DateTime(today.year, today.month, today.day + 1) : today;
    return Routine(id: DateTime.now().microsecondsSinceEpoch.toRadixString(36), template: templateOf(draft, from), rule: rule, from: from);
  }

  /// Guarda una rutina nueva o los cambios de [existing]: primero los cruces
  /// con otras rutinas; después, uno por uno, los de actividades sueltas.
  static Future<bool> save(BuildContext context, Task draft, RoutineRule rule, {Routine? existing}) async {
    final saved = await store(context, draft, rule, existing: existing);
    if (saved == null) return false;
    // Primero se ve el aviso; después, los choques.
    unawaited(Future<void>.delayed(const Duration(milliseconds: 900), () async {
      if (context.mounted) await review(context, saved);
    }));
    return true;
  }

  /// Guarda y avisa, sin revisar las actividades sueltas.
  static Future<Routine?> store(BuildContext context, Task draft, RoutineRule rule, {Routine? existing}) async {
    final controller = context.read<AppController>();
    final wanted = existing == null ? build(draft, rule, controller.now) : existing.copyWith(template: templateOf(draft, existing.from), rule: rule);
    final (wake, bed) = controller.energyCurve.awakeRange;
    final routine = await settle(
      context,
      wanted,
      clashes: () => controller.routineClashes(),
      wake: wake,
      bed: bed,
      onOther: (other) => controller.saveRoutine(other),
    );
    if (routine == null || !context.mounted) return null;
    final result = await controller.saveRoutine(routine);
    if (!result.ok) {
      if (context.mounted) AppFlows.showResult(context, result);
      return null;
    }
    final (message, waiting) = await controller.confirmSaved(done: '${routine.rule.compact}: guardado.');
    if (context.mounted) showBriefNotice(context, message, error: waiting);
    return result.ok ? routine : null;
  }

  /// Las actividades sueltas con las que se cruza, si hay.
  static Future<void> review(BuildContext context, Routine routine) async {
    final loose = context.read<AppController>().routineClashes().withTasks(routine);
    if (loose.isNotEmpty) await _reviewLoose(context, routine, loose);
  }

  /// Los cruces con otras rutinas: uno por patrón. Devuelve la rutina como
  /// quedó, o `null` si se cerró sin decidir.
  static Future<Routine?> settle(
    BuildContext context,
    Routine routine, {
    required RoutineClashes Function() clashes,
    required int wake,
    required int bed,
    required Future<Object?> Function(Routine other) onOther,
  }) async {
    var current = routine;
    final together = <String>{};
    while (true) {
      final found = clashes().withRoutines(current).where((clash) => !together.contains(clash.other.id)).toList();
      if (found.isEmpty) return current;
      final clash = found.first;
      final free = clashes().freeMinute(current, wake: wake, bed: bed);
      // La otra, sin que esta la estorbe en su sitio nuevo.
      final around = clashes();
      final otherFree = RoutineClashes(
        routines: [...around.routines.where((r) => r.id != current.id), current],
        tasks: around.tasks,
        now: around.now,
      ).freeMinute(clash.other, wake: wake, bed: bed);
      if (!context.mounted) return null;
      final mine = current.template.title, other = clash.other.template.title;
      final start = current.startMinute > clash.other.startMinute ? current.startMinute : clash.other.startMinute;
      final ends = [current.startMinute + current.minutes, clash.other.startMinute + clash.other.minutes]..sort();
      final choice = await showSessionQuestion<String>(
        context,
        eyebrow: 'Dos rutinas',
        message: '**$mine** y **$other** chocan ${clash.when}',
        detail: 'De **${_clock(start % 1440)}** a **${_clock(ends.first % 1440)}**. ${free == null ? 'No encontré otra hora libre en todos sus días.' : 'Lo que decidas vale para todas.'}',
        orb: OrbMood.alert,
        tone: StageTone.orange,
        options: [
          if (free != null) SessionOption('clash-move', 'Pasar $mine a las ${_clock(free)}', 'move', detail: 'libre todos sus días', icon: Icons.schedule_rounded, recommended: true),
          if (otherFree != null) SessionOption('clash-other', 'Pasar $other a las ${_clock(otherFree)}', 'other', detail: 'libre todos sus días', icon: Icons.swap_horiz_rounded, recommended: free == null),
          if (clash.partial) SessionOption('clash-days', 'No hacerla ${RoutineRule.weekdaysText(clash.weekdays)}', 'days', icon: Icons.event_busy_rounded),
          if (!clash.partial && !clash.always) SessionOption('clash-skip', 'Saltar ${clash.days.length == 1 ? 'ese día' : 'esos ${clash.days.length} días'}', 'skip', icon: Icons.event_busy_rounded),
          const SessionOption('clash-keep', 'Dejarlas juntas', 'keep', icon: Icons.done_all_rounded),
        ],
      );
      switch (choice) {
        case 'move':
          current = current.at(free!);
        case 'other':
          await onOther(clash.other.at(otherFree!));
        case 'days':
          current = current.copyWith(rule: RoutineRule(weekdays: current.rule.weekdays.difference(clash.weekdays), monthDays: current.rule.monthDays));
        case 'skip':
          current = current.copyWith(skipped: {...current.skipped, for (final day in clash.days) Routine.dayKey(day)});
        case 'keep':
          together.add(clash.other.id);
        default:
          return null;
      }
      if (!context.mounted) return null;
    }
  }

  /// Las actividades sueltas que se cruzan, con la misma lista de las atrasadas.
  static Future<void> _reviewLoose(BuildContext context, Routine routine, List<Task> loose) {
    final kept = <String>{};
    bool pending(AppController controller, Task task) => !kept.contains(task.id) && controller.routineClashes().withTasks(controller.routineById(routine.id) ?? routine).any((t) => t.id == task.id);
    return openMoodySession<void>(
      context,
      (_) => OverdueListSession(
        tasks: loose,
        eyebrow: routine.template.title,
        title: (left) => 'Choca con $left ${left == 1 ? 'actividad' : 'actividades'}',
        done: 'Revisada',
          leaveText: 'Lo que no revises seguirá chocando con ${routine.template.title}.',
        pending: pending,
        onResolve: (context, task) async {
          final controller = context.read<AppController>();
          final choice = await showSessionQuestion<String>(
            context,
            eyebrow: TaskLabels.when(task),
            message: '**${routine.template.title}** y **${task.title}** chocan',
            detail: 'Te recomiendo revisar cada una: solo cambia ese día.',
            orb: OrbMood.alert,
            tone: StageTone.orange,
            work: task,
            options: [
              SessionOption('loose-move', 'Mover ${task.title}', 'move', icon: Icons.event_repeat_rounded, recommended: !task.isFixed),
              SessionOption('loose-skip', 'No hacer ${routine.template.title} ese día', 'skip', icon: Icons.event_busy_rounded, recommended: task.isFixed),
              const SessionOption('loose-keep', 'Dejarlas juntas', 'keep', icon: Icons.done_all_rounded),
            ],
          );
          if (!context.mounted) return;
          switch (choice) {
            case 'move':
              await AppFlows.reschedule(context, task);
            case 'skip':
              await controller.skipRoutineDay(routine.id, task.scheduledDate!);
            case 'keep':
              kept.add(task.id!);
          }
        },
      ),
    );
  }

  /// Un cambio en una repetición: ¿solo esta o las que siguen? `null` si se
  /// cierra.
  static Future<bool?> askAll(BuildContext context, {bool delete = false}) => showMoodyDialog<bool>(
    context,
    maxWidth: 380,
    builder: (context) {
      final moody = context.moody;
      return SingleChildScrollView(
        key: const ValueKey('routine-scope'),
        padding: context.pad(18, 8, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: MoodyEmoji(Icons.calendar_month_rounded, size: context.px(44))),
            SizedBox(height: context.px(8)),
            Text(delete ? '¿Cuál quieres quitar?' : '¿Solo esta o todas las que siguen?', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(16))),
            SizedBox(height: context.px(5)),
            Text('Lo que ya pasó no cambia.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11))),
            SizedBox(height: context.px(14)),
            MoodyButton(key: const ValueKey('routine-scope-one'), label: 'Solo esta', onPressed: () => Navigator.pop(context, false)),
            SizedBox(height: context.px(6)),
            MoodyButton.secondary(key: const ValueKey('routine-scope-all'), label: 'Esta y las que siguen', onPressed: () => Navigator.pop(context, true)),
            MoodyButton.link(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
          ],
        ),
      );
    },
  );
}
