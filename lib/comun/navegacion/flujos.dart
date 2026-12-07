// Qué hace: Une las secciones: abrir el detalle (AG7), completar (AG6, MK2), no
//   asistí (EV5), reprogramar (P1–P3), atrasadas (AT) y poca energía (EN).
// Usado por: comun/navegacion/flujo_de_rutinas.dart,
//   pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: algoritmo/curva_de_energia.dart, algoritmo/espacios_libres.dart,
//   algoritmo/recomendar_al_planificar.dart, algoritmo/reglas_por_pilares.dart,
//   comun/componentes/anillo_de_energia.dart, comun/componentes/aviso_breve.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/emoji.dart,
//   comun/componentes/esfera_moody.dart, comun/componentes/hojas_y_ventanas.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/movimiento.dart,
//   comun/diseno/tema.dart, comun/navegacion/abrir_sesion_con_moody.dart,
//   comun/navegacion/destinos_de_animacion.dart,
//   comun/navegacion/flujo_de_rutinas.dart, estado/controlador_de_la_app.dart,
//   modelos/actividad.dart, pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/completar/pantallas/preguntas_de_moody.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart,
//   servicios/formato_de_hora.dart, servicios/sonidos.dart,
//   servicios/vibracion.dart, paquete provider
// Notas: Cada flujo decide qué pantalla de cada sección abrir y qué guardar.
import '../../pantallas/planificar/pantallas/espacio_libre.dart';
import 'flujo_de_rutinas.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../pantallas/energia/pantallas/poca_energia.dart';


import '../../algoritmo/espacios_libres.dart';
import '../../algoritmo/reglas_por_pilares.dart';
import 'package:provider/provider.dart';

import '../../algoritmo/curva_de_energia.dart';
import '../../algoritmo/recomendar_al_planificar.dart';
import '../../modelos/actividad.dart';
import '../../servicios/vibracion.dart';
import '../../servicios/sonidos.dart';
import '../../servicios/formato_de_hora.dart';
import '../../estado/controlador_de_la_app.dart';
import 'destinos_de_animacion.dart';
import '../../pantallas/completar/pantallas/hoja_como_te_fue.dart';
import '../componentes/anillo_de_energia.dart' show flySpendTo;
import '../../pantallas/completar/pantallas/preguntas_de_moody.dart';
import '../../pantallas/energia/pantallas/tu_energia.dart';
import '../../pantallas/planificar/pantallas/conversacion.dart';
import '../componentes/aviso_breve.dart';
import 'abrir_sesion_con_moody.dart';
import '../../pantallas/progreso/componentes/ventana_racha_del_dia.dart';
import '../diseno/luz_de_fondo.dart';
import '../componentes/esfera_moody.dart';
import '../diseno/escala.dart';
import '../diseno/movimiento.dart';
import '../componentes/sesion_con_moody.dart';
import '../../pantallas/agenda/pantallas/detalle_de_actividad.dart';
import '../componentes/botones_y_tarjetas.dart' show MoodyButton, MoodyButtonKind, TaskLabels;
import '../componentes/emoji.dart';
import '../componentes/hojas_y_ventanas.dart';
import '../diseno/tema.dart';

/// Flujos de interacción reutilizados por varias pantallas. Coordinan hojas,
/// confirmaciones y mensajes; las reglas viven en [AppController].
class AppFlows {
  AppFlows._();

  static AppController _controller(BuildContext context) =>
      context.read<AppController>();

  /// Dice lo que pasó sin tapar nada (ver aviso_breve.dart).
  static void showResult(BuildContext context, ActionResult result) => showBriefNotice(context, result.message, error: !result.ok);

  /// Guarda el texto como anotación, sin pasar por el algoritmo.
  static Future<bool> saveNote(BuildContext context, String title, {String? category}) async {
    final result = await _controller(context).addNote(title, category: category);
    if (context.mounted) showResult(context, result);
    return result.ok;
  }

  /// Conversa con el algoritmo para ubicar el borrador y guarda lo que el
  /// usuario elija. Devuelve `true` si quedó guardado. [startWithOptions]
  /// (reprogramar) vuelve a preguntar el día. [beforeSave] corre justo antes
  /// de guardar (por ejemplo, anotar una atrasada como no realizada).
  static Future<bool> plan(
    BuildContext context,
    Task draft, {
    bool startWithOptions = false,
    Future<bool> Function()? beforeSave,
  }) async {
    final controller = _controller(context);
    if (!controller.profileLoaded) {
      showResult(context, const ActionResult.error('Espera a que se cargue tu perfil.'));
      return false;
    }
    if (!context.mounted) return false;
    final targets = FlyTargets.maybeOf(context);
    // Un logro espera a que termine la conversación.
    final held = holdCelebrations.value;
    holdCelebrations.value = true;
    // Si la persona se va a otra sección con el menú, no se la regresa a Moody.
    final tapsBefore = stageHost?.menuTaps;
    final PlanOutcome? outcome;
    try {
      outcome = await showPlanConversation(context, draft, reschedule: startWithOptions, beforeSave: beforeSave);
    } finally {
      if (!held) holdCelebrations.value = false;
    }
    if (outcome == null || !context.mounted) return false;
    final left = stageHost != null && stageHost!.menuTaps != tapsBefore;
    // Al crear, se queda en Moody; lo demás vuelve a donde estaba.
    if (draft.id == null && !left) stayInMoody();
    final start = outcome.task?.scheduledStart;
    if (start != null) controller.say('Listo: ${TaskLabels.day(start, today: controller.now).toLowerCase()} a las ${TimeFormat.clock(start)}');
    final task = outcome.task;
    final freed = outcome.freed;
    if (freed != null && context.mounted) await _offerFreedSlot(context, freed, moved: task, from: draft.scheduledStart);
    // Después de «Listo» vuelve el reposo; la actividad vuela a la Agenda.
    if (task != null && draft.id == null && !left && context.mounted && targets != null) {
      targets.onNavigate(1);
    }
    return true;
  }

  /// Propone aprovechar el espacio que quedó libre. Se aplica solo si el usuario
  /// acepta, y aceptarlo no vuelve a proponer nada: no hay cadenas de cambios.
  static Future<void> _offerFreedSlot(BuildContext context, FreedSlotOffer freed, {Task? moved, DateTime? from}) async {
    final controller = _controller(context);
    final now = controller.now;
    final slot = freed.slot;
    String when(DateTime at) => '${TaskLabels.day(at, today: now).toLowerCase()} ${TimeFormat.clock(at)}';
    final range = '${TaskLabels.day(slot.start, today: now).toLowerCase()} de **${TimeFormat.clock(slot.start)}** a **${TimeFormat.clock(slot.end)}**';
    // P3: una es mejor y va recomendada. P3b: quedaron casi iguales.
    final chosen = await openMoodySession<List<FreedOption>>(
      context,
      (_) => FreedSlotSession(
        freed: freed,
        eyebrow: moved == null || from == null || moved.scheduledStart == null ? 'Espacio libre' : '${moved.title}: de ${when(from)} a ${when(moved.scheduledStart!)}',
        detail: 'Quedó libre $range. ${freed.options.length == 1 ? 'Te recomiendo adelantar esta' : 'Estas son mis recomendaciones'}:',
        notes: [for (final option in freed.options) _freedReason(option, slot, now)],
      ),
    );
    if (chosen == null || chosen.isEmpty || !context.mounted) return;
    var at = slot.start;
    ActionResult? result;
    for (final option in chosen) {
      result = await controller.applyPlanOption(
        option.task,
        PlanOption(
          kind: PlanOptionKind.recommended,
          label: '',
          reason: 'Aprovecha el espacio que quedó libre (${option.score.label}).',
          slot: AvailableSlot(start: at, end: at.add(Duration(minutes: option.minutes))),
        ),
      );
      at = at.add(Duration(minutes: option.minutes));
      if (!result.ok) break;
    }
    // Se ofrece una sola vez: aceptar no vuelve a proponer nada.
    if (context.mounted && result != null) showResult(context, result);
  }

  /// «Alta y vence el miércoles · ocupa la hora completa».
  static String _freedReason(FreedOption option, AvailableSlot slot, DateTime now) {
    final task = option.task;
    final importance = switch (task.importance) { 3 => 'Alta', 2 => 'Media', 1 => 'Baja', _ => 'Sin importancia' };
    final due = task.deadline == null ? 'sin límite' : 'vence ${TaskLabels.day(task.deadline!, today: now).toLowerCase()}';
    final full = option.minutes >= slot.end.difference(slot.start).inMinutes;
    final from = task.scheduledStart == null ? '' : ' · ahora está ${TaskLabels.day(task.scheduledStart!, today: now).toLowerCase()} ${TimeFormat.clock(task.scheduledStart!)}';
    return '$importance, $due$from${full ? ' · ocupa todo el espacio' : ''}';
  }

  /// Un compromiso fijo solo se mueve si el usuario le quita antes esa condición.
  static Future<bool> _confirmUnfix(BuildContext context, Task task) async {
    // P1: si es fija, primero pide permiso para moverla.
    final accepted = await showSessionQuestion<bool>(
      context,
      eyebrow: 'Reprogramar',
      message: '**${task.title}** es fija',
      detail: '¿Quieres quitarle esa condición para moverla?',
      orb: OrbMood.alert,
      tone: StageTone.orange,
      work: task,
      options: const [
        SessionOption('unfix-accept', 'Permitir moverla', true, button: MoodyButtonKind.primary),
        SessionOption('unfix-keep', 'Dejarla como está', false, button: MoodyButtonKind.secondary),
      ],
    );
    return accepted == true;
  }

  /// Reprograma una actividad existente con el flujo de la esfera.
  static Future<void> reschedule(BuildContext context, Task task) async {
    var draft = task;
    if (task.isFixed) {
      if (!await _confirmUnfix(context, task) || !context.mounted) return;
      draft = task.copyWith(schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable);
    }
    await plan(context, draft, startWithOptions: true);
  }

  /// «Tu energía»: la curva del día, lo gastado y los descansos.
  static Future<void> openEnergy(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EnergyPage()));
  }

  /// Sin energía o ya de noche: qué va a hacer.
  static Future<void> askExhausted(BuildContext context) async {
    final controller = _controller(context);
    final pending = controller.pendingTonight.isNotEmpty;
    final late = controller.inSleepTime || controller.minutesToBed <= AppController.lateMinutes;
    final choice = await showMoodyDialog<String>(
      context,
      maxWidth: 380,
      builder: (context) {
        final moody = context.moody;
        Widget gap() => SizedBox(height: context.px(6));
        return SingleChildScrollView(
          key: const ValueKey('exhausted'),
          padding: context.pad(18, 8, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: MoodyEmoji(Icons.bedtime_rounded, size: context.px(50))),
              SizedBox(height: context.px(8)),
              Text('¿Qué vas a hacer?', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(17))),
              SizedBox(height: context.px(14)),
              if (pending) ...[MoodyButton(key: const ValueKey('exhausted-review'), label: 'Revisar mis pendientes con Moody', onPressed: () => Navigator.pop(context, 'review')), gap()],
              if (!controller.inSleepTime) ...[MoodyButton.secondary(key: const ValueKey('exhausted-rest'), label: 'Tomar un descanso', onPressed: () => Navigator.pop(context, 'rest')), gap()],
              if (late) ...[MoodyButton.secondary(key: const ValueKey('exhausted-sleep'), label: 'Irme a dormir', onPressed: () => Navigator.pop(context, 'sleep')), gap()],
              if (controller.inSleepTime) MoodyButton.link(key: const ValueKey('exhausted-awake'), label: 'Ya me desperté', onPressed: () => Navigator.pop(context, 'awake')),
              MoodyButton.link(key: const ValueKey('exhausted-continue'), label: 'Continuar', onPressed: () => Navigator.pop(context)),
            ],
          ),
        );
      },
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'review':
        await lowEnergyPlan(context);
      case 'rest':
        await showMoodySheet<void>(
          context,
          builder: (sheet) => SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: sheet.pad(10, 0, 10, 6),
              child: RestCard(title: '¿Cuánto vas a descansar?', onRested: () => Navigator.of(sheet).maybePop()),
            ),
          ),
        );
      case 'sleep':
        final left = controller.pendingTonight.length;
        if (left > 0) {
          final review = await showMoodyDialog<bool>(
            context,
            maxWidth: 380,
            builder: (dialog) => SingleChildScrollView(
              key: const ValueKey('sleep-pending'),
              padding: dialog.pad(18, 8, 18, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: MoodyEmoji(Icons.bedtime_rounded, size: dialog.px(50))),
                  SizedBox(height: dialog.px(8)),
                  Text(left == 1 ? 'Te queda 1 pendiente de hoy' : 'Te quedan $left pendientes de hoy', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: dialog.moody.textPrimary, fontSize: dialog.px(17))),
                  SizedBox(height: dialog.px(5)),
                  Text(left == 1 ? 'Si la dejas así, mañana aparecerá como atrasada.' : 'Si las dejas así, mañana aparecerán como atrasadas.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: dialog.moody.textSecondary, fontSize: dialog.px(11))),
                  SizedBox(height: dialog.px(14)),
                  MoodyButton(key: const ValueKey('sleep-review'), label: 'Revisar con Moody', onPressed: () => Navigator.pop(dialog, true)),
                  SizedBox(height: dialog.px(6)),
                  MoodyButton.secondary(key: const ValueKey('sleep-leave'), label: left == 1 ? 'Dejarla así y dormir' : 'Dejarlas así y dormir', onPressed: () => Navigator.pop(dialog, false)),
                  MoodyButton.link(label: 'Cancelar', onPressed: () => Navigator.pop(dialog)),
                ],
              ),
            ),
          );
          if (review == null || !context.mounted) return;
          // Si se cierra sin terminar, todavía no se va a dormir.
          if (review) {
            if (!await lowEnergyPlan(context)) return;
          }
        }
        await controller.goToSleep();
      case 'awake':
        await controller.wakeUp();
    }
  }

  /// Con poca energía cerca de la hora de dormir y cosas pendientes, propone
  /// descansar o mover algo (una vez por día). Nunca bloquea ni mueve nada
  /// por su cuenta.
  static Future<void> maybeAskLowEnergy(BuildContext context) async {
    final controller = _controller(context);
    final next = controller.lowEnergyOffer;
    if (next == null) return;
    await controller.markLowEnergyOffered();
    if (!context.mounted) return;
    unawaited(Sounds.play(AppSound.notice));
    final choice = await showSlowDownDialog(context, next, energy: controller.displayedEnergy ?? 0);
    if (!context.mounted) return;
    switch (choice) {
      case SlowDownChoice.rest:
        await openEnergy(context);
      case SlowDownChoice.reorganize:
        await lowEnergyPlan(context);
      case null:
        break;
    }
  }

  /// EN1 y EN2: con poca energía, qué hacer hoy y qué mover, con la regla de la
  /// propuesta de diseño y la nota por pilares. Nada se mueve sin confirmar.
  /// Devuelve `true` si todo quedó decidido.
  static Future<bool> lowEnergyPlan(BuildContext context) async {
    final controller = _controller(context);
    final (_, bed) = controller.energyCurve.awakeRange;
    final minute = controller.now.hour * 60 + controller.now.minute;
    final moves = await showLowEnergyPlan(
      context,
      decisions: controller.lowEnergyDecisions(),
      energy: controller.displayedEnergy ?? 0,
      minutesToBed: bed - minute,
      onAccept: (context, move) async {
        final result = await _applyEnergyMove(controller, move);
        if (context.mounted) showResult(context, result);
        if (result.ok) await controller.markLowEnergyOffered();
        return result.ok;
      },
      onChoose: (context, task) async {
        final done = await plan(context, task.withoutSchedule().copyWith(durationMinutes: task.durationMinutes));
        if (done) await controller.markLowEnergyOffered();
        return done;
      },
    );
    if (moves == null) return false;
    ActionResult? result;
    for (final move in moves) {
      result = await _applyEnergyMove(controller, move);
      if (!result.ok) break;
    }
    // Solo se da por resuelto si se decidió: cerrar no quita el aviso.
    await controller.markLowEnergyOffered();
    if (context.mounted && result != null) showResult(context, result);
    return result?.ok ?? true;
  }

  static Future<ActionResult> _applyEnergyMove(AppController controller, EnergyDecision move) {
    final start = move.moveTo!.gap.start;
    return controller.applyPlanOption(
      move.task,
      PlanOption(
        kind: PlanOptionKind.recommended,
        label: '',
        reason: move.reason,
        slot: AvailableSlot(start: start, end: start.add(Duration(minutes: PillarRules.minutesOf(move.task)))),
      ),
    );
  }

  /// Completar (o reabrir) desde el control circular.
  static Future<void> toggleComplete(BuildContext context, Task task) =>
      task.isCompleted ? reopen(context, task) : complete(context, task);

  static Future<void> reopen(BuildContext context, Task task) async {
    final result = await _controller(context).reopenTask(task);
    if (result.ok) unawaited(Sounds.play(AppSound.reopen));
    if (context.mounted) showResult(context, result);
  }

  /// Completar responde al instante; después pregunta cómo se siente. Una tarea
  /// vencida primero aclara qué ocurrió con ella.
  static Future<void> complete(BuildContext context, Task task) async {
    final controller = _controller(context);
    if (controller.isPastDue(task)) {
      await _resolveOverdue(context, task);
      return;
    }
    unawaited(Sounds.play(AppSound.pop));
    final wasActive = controller.streak.activeToday;
    // La racha y los logros esperan al final: primero la energía.
    holdCelebrations.value = true;
    try {
      final done = await controller.markDone(task);
      if (!context.mounted) return;
      if (!done.ok) {
        showResult(context, done);
        return;
      }
      final current = controller.taskById(task.id) ?? task;
      final feeling = await showFeelingDialog(context, current, now: controller.now);
      // «No he terminado» o tocar fuera: vuelve a estar pendiente, sin más.
      if (feeling == null || feeling.cancelled) {
        final back = await controller.reopenTask(controller.taskById(task.id) ?? current);
        if (context.mounted && !back.ok) showResult(context, back);
        return;
      }
      if (!context.mounted) return;
      Haptics.success();
      unawaited(Sounds.play(AppSound.complete));
      final result = await controller.recordAttempt(
        controller.taskById(task.id) ?? current,
        feedback: feeling.feedback,
        actualDurationMinutes: feeling.actualMinutes,
        actualSatisfaction: feeling.actualSatisfaction,
        doneAt: feeling.doneAt,
      );
      if (!context.mounted) return;
      if (!result.ok) {
        showResult(context, result);
        return;
      }
      controller.say(current.isEvent ? '¡Qué bien que fuiste!' : '¡Bien hecho!');
      // El gasto vuela hasta el anillo de energía del encabezado.
      final ring = FlyTargets.maybeOf(context)?.energyRing;
      final spend = controller.lastSpend.value;
      final header = stageHost?.atSections ?? false;
      if (ring != null && spend != null && header) {
        final size = MediaQuery.sizeOf(context);
        unawaited(flySpendTo(
          context,
          label: '⚡ Gasto ${EnergyCurve.spendWord(spend.amount)}',
          from: Rect.fromCenter(center: Offset(size.width * 0.68, size.height * 0.62), width: 140, height: 36),
          target: ring,
        ));
      }
      // Lo primero del día: cuando la energía termina de bajar, la racha se
      // enciende en el encabezado y después se celebra.
      if (!wasActive && controller.streak.activeToday) {
        if (header) await waitFrames(context, const Duration(milliseconds: 2100));
        streakReleased.value = true;
        if (!context.mounted) return;
        if (header) await waitFrames(context, const Duration(milliseconds: 750));
        if (!context.mounted) return;
        await showStreakOfTheDay(context, controller.streak);
        if (!context.mounted) return;
      }
    } finally {
      streakReleased.value = false;
      holdCelebrations.value = false;
    }
    if (!context.mounted) return;
    // Se quedó en cero: no le conviene seguir.
    if ((controller.displayedEnergy ?? 100) < .5) {
      await askExhausted(context);
      return;
    }
    await maybeAskLowEnergy(context);
  }

  /// «¿La hiciste?». Reagendar no cambia nada hasta elegir un horario nuevo:
  /// si se cierra el panel sin elegir, vuelve la misma pregunta y la tarea
  /// queda exactamente como estaba.
  static Future<void> _resolveOverdue(BuildContext context, Task task) async {
    final controller = _controller(context);
    while (context.mounted) {
      final answer = await showOverdueDialog(context, task, now: controller.now);
      if (answer == null || !context.mounted) return;
      if (answer == OverdueAnswer.notDone) {
        final saved = await plan(
          context,
          task,
          startWithOptions: true,
          beforeSave: () async => (await controller.resolveOverdue(task, OverdueAnswer.notDone)).ok,
        );
        if (saved || !context.mounted) return;
        continue;
      }
      final wasActive = controller.streak.activeToday;
      final result = await controller.resolveOverdue(task, answer);
      if (!context.mounted) return;
      showResult(context, result);
      if (result.ok && answer == OverdueAnswer.done) {
        Haptics.success();
        unawaited(Sounds.play(AppSound.complete));
        if (!wasActive && controller.streak.activeToday) await showStreakOfTheDay(context, controller.streak);
      }
      return;
    }
  }

  /// Abre el detalle de una tarea y ejecuta la acción elegida.
  static Future<void> openTask(BuildContext context, Task task, {bool justCreated = false, FlyTargets? targets}) async {
    final controller = _controller(context);
    final routine = controller.routineById(task.routineId);
    var onlyThis = false;
    final result = await showTaskDetail(
      context,
      controller.taskById(task.id) ?? task,
      now: controller.now,
      categories: controller.activeCategories,
      justCreated: justCreated,
      routine: routine,
      better: (task.generatedByAlgorithm || justCreated) ? null : controller.betterSlotFor(controller.taskById(task.id) ?? task),
      // Guardar y reabrir no cierran el detalle.
      onSave: (edited) async {
        final original = controller.taskById(edited.id) ?? task;
        if (_scheduleChanged(original, edited) && edited.isActive && edited.scheduledDate != null) return (null, null);
        final saved = await controller.updateTask(edited);
        if (!saved.ok) return (null, saved.message);
        // El aviso sale cuando ya está en la nube.
        controller.announceSaved((message, error) {
          if (context.mounted) showBriefNotice(context, message, error: error);
        });
        return (controller.taskById(edited.id) ?? edited, null);
      },
      onSaveRoutine: routine == null
          ? null
          : (sheet, edited, rule) async {
              // Cambiar los días es cambiar la rutina.
              final all = rule != null ? true : await RoutineFlows.askAll(sheet);
              if (all == null || !sheet.mounted) return false;
              if (all) return await RoutineFlows.store(sheet, edited, rule ?? routine.rule, existing: routine) != null;
              onlyThis = true;
              final original = controller.taskById(edited.id) ?? task;
              // Otra hora pasa por Moody.
              if (_scheduleChanged(original, edited) && edited.isActive && edited.scheduledDate != null) return null;
              final saved = await controller.updateTask(edited);
              if (!saved.ok) {
                if (sheet.mounted) showResult(sheet, saved);
                return false;
              }
              controller.announceSaved((message, error) {
                if (context.mounted) showBriefNotice(context, message, error: error);
              });
              return true;
            },
      onReopen: (closed) async {
        final opened = await controller.reopenTask(closed);
        if (opened.ok) unawaited(Sounds.play(AppSound.reopen));
        return opened.ok ? (controller.taskById(closed.id) ?? closed, null) : (null, opened.message);
      },
    );
    if (result == null || !context.mounted) return;
    var current = controller.taskById(task.id) ?? task;
    if (result.saved) {
      if (!onlyThis && routine != null) await RoutineFlows.review(context, controller.routineById(routine.id) ?? routine);
      return;
    }
    if (routine != null && (result.action == TaskDetailAction.delete || (result.action == TaskDetailAction.save && !onlyThis))) {
      final delete = result.action == TaskDetailAction.delete;
      // Cambiar los días es cambiar la rutina.
      final all = result.rule != null ? true : await RoutineFlows.askAll(context, delete: delete);
      if (all == null || !context.mounted) return;
      if (delete) {
        final removed = all || task.scheduledDate == null ? await controller.deleteRoutine(routine.id) : await controller.skipRoutineDay(routine.id, routineDay(current) ?? task.scheduledDate!);
        if (context.mounted) showResult(context, removed);
        return;
      }
      if (all) {
        await RoutineFlows.save(context, result.task, result.rule ?? routine.rule, existing: routine);
        return;
      }
    }
    if (result.action == TaskDetailAction.delete) {
      final deleted = await controller.deleteTask(current);
      if (context.mounted) showResult(context, deleted);
      return;
    }
    // Un cambio de horario pasa por Moody; al terminar se vuelve al detalle.
    if (result.edited) {
      final saved = await _saveEdits(context, current, result.task);
      if (!context.mounted) return;
      if (result.action == TaskDetailAction.save) return openTask(context, controller.taskById(task.id) ?? current);
      if (saved == null) return;
      current = saved;
    }
    switch (result.action) {
      case TaskDetailAction.save || TaskDetailAction.delete:
        return;
      case TaskDetailAction.complete:
        await complete(context, current);
      case TaskDetailAction.reopen:
        await reopen(context, current);
      case TaskDetailAction.reschedule:
        await reschedule(context, current);
      case TaskDetailAction.plan:
        await plan(context, current.copyWith(isNote: false));
      case TaskDetailAction.notAttended:
        await notAttended(context, current);
    }
  }

  /// El día que le tocaba a una repetición, aunque se haya movido.
  static DateTime? routineDay(Task task) {
    final id = task.id;
    return id == null || id.length < 10 ? null : DateTime.tryParse(id.substring(id.length - 10));
  }

  static bool _scheduleChanged(Task original, Task edited) =>
      edited.scheduledDate != original.scheduledDate || edited.scheduledStart != original.scheduledStart || edited.durationMinutes != original.durationMinutes;

  /// «No asistí»: una sola pregunta de un toque. «Se canceló» no cuenta;
  /// «No pude ir» y «Lo olvidé» cuentan como planificado y no hecho.
  static Future<void> notAttended(BuildContext context, Task task) async {
    final controller = _controller(context);
    final picked = await openMoodySession<(OverdueAnswer, bool)>(context, (_) => MissedEventSession(task: task));
    if (picked == null || !context.mounted) return;
    final (answer, forgot) = picked;
    final result = await controller.resolveOverdue(task, answer);
    if (!context.mounted) return;
    showResult(context, result);
    // «Lo olvidé» 2 veces en 14 días sin avisos antes: Moody ofrece uno.
    if (forgot && await controller.recordForgotEvent() && context.mounted) {
      final accept = await showSessionQuestion<bool>(
        context,
        eyebrow: 'Lo olvidaste 2 veces esta semana',
        message: '¿Te aviso 30 min antes de cada actividad?',
        detail: 'Lo puedes cambiar en Cuenta y ajustes › Notificaciones.',
        orb: OrbMood.ask,
        options: const [
          SessionOption('forgot-lead-yes', 'Sí, avísame 30 min antes', true, recommended: true),
          SessionOption('forgot-lead-no', 'Ahora no', false),
        ],
      );
      if (accept == true) await controller.setLeads(30, null);
    }
  }

  /// Guarda las ediciones del panel. Un cambio de horario pasa por el algoritmo;
  /// los demás datos se guardan directo.
  static Future<Task?> _saveEdits(BuildContext context, Task original, Task edited) async {
    final controller = _controller(context);
    if (_scheduleChanged(original, edited) && edited.isActive && edited.scheduledDate != null) {
      final saved = await plan(context, edited);
      return saved ? controller.taskById(edited.id) : null;
    }
    final result = await controller.updateTask(edited);
    if (!context.mounted) return null;
    showResult(context, result);
    return result.ok ? controller.taskById(edited.id) ?? edited : null;
  }
}

/// EV5: ¿qué pasó con el evento al que no asististe?
/// EV5 · «¿Qué pasó?»: una sola pregunta de un toque, sin recomendación.
/// Devuelve la respuesta y si fue «Lo olvidé».
class MissedEventSession extends StatelessWidget {
  const MissedEventSession({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final start = task.scheduledStart;
    final end = task.scheduledEnd;
    final when = start == null
        ? null
        : '${TaskLabels.day(start)} ${TimeFormat.clock(start)}${end == null ? '' : '–${TimeFormat.clock(end)}'}';
    Widget option(String key, String label, String detail, (OverdueAnswer, bool) answer) => Padding(
      padding: EdgeInsets.only(bottom: context.px(DesignSizes.optionGap)),
      child: MoodyOption(key: ValueKey(key), label: label, detail: detail, onTap: () => Navigator.pop(context, answer)),
    );
    return SessionScaffold(
      eyebrow: when,
      message: '¿Qué pasó con **${task.title}**?',
      confirmClose: false,
      work: task,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          option('missed-cancelled', 'Se canceló', 'no cuenta', (OverdueAnswer.cancelled, false)),
          option('missed-cant', 'No pude ir', 'cuenta como no realizado', (OverdueAnswer.notDone, false)),
          option('missed-forgot', 'Lo olvidé', 'no realizado · te ofrezco un aviso antes', (OverdueAnswer.notDone, true)),
        ],
      ),
    );
  }
}
