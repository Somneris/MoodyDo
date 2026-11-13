// Qué hace: Flujos de interacción: planificar con la esfera, reprogramar,
//   completar, vencidas, energía baja y descansos.
// Usado por: screens/calendar_screen.dart, screens/category_detail_screen.dart,
//   screens/home_screen.dart, screens/notes_screen.dart,
//   screens/profile_screen.dart, screens/quick_lists_screen.dart,
//   screens/shell_screen.dart, screens/streak_screen.dart
// Depende de: algorithm/plan_advisor.dart, models/task.dart,
//   motion/fly_to_target.dart, services/haptics.dart, services/sound_service.dart,
//   services/time_format.dart, state/app_controller.dart,
//   widgets/daily_check_in.dart, widgets/home_components.dart,
//   widgets/moody_dialogs.dart, widgets/recommendation_panel.dart,
//   widgets/sheets.dart, widgets/task_sheets.dart, widgets/ui_kit.dart, paquete
//   provider
// Notas: Coordina diálogos y mensajes; las reglas viven en AppController y en el
//   algoritmo.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/plan_advisor.dart';
import '../models/task.dart';
import '../services/haptics.dart';
import '../services/sound_service.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../motion/fly_to_target.dart';
import '../widgets/daily_check_in.dart';
import '../widgets/home_components.dart' show InlineCompletion;
import '../widgets/moody_dialogs.dart';
import '../widgets/recommendation_panel.dart';
import '../widgets/sheets.dart';
import '../widgets/task_sheets.dart';
import '../widgets/ui_kit.dart' show TaskLabels;

/// Flujos de interacción reutilizados por varias pantallas. Coordinan hojas,
/// confirmaciones y mensajes; las reglas viven en [AppController].
class AppFlows {
  AppFlows._();

  static AppController _controller(BuildContext context) =>
      context.read<AppController>();

  static void showResult(BuildContext context, ActionResult result) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result.message)));
  }

  /// Guarda el texto como anotación, sin pasar por el algoritmo.
  static Future<bool> saveNote(BuildContext context, String title) async {
    final result = await _controller(context).addNote(title);
    if (context.mounted) showResult(context, result);
    return result.ok;
  }

  /// Envía el borrador al algoritmo y guarda lo que el usuario elija. Devuelve
  /// `true` si quedó guardado. [startWithOptions] empieza en las opciones de
  /// MoodyDo (reprogramar). [apply] reemplaza cómo se guarda la elección.
  static Future<bool> plan(
    BuildContext context,
    Task draft, {
    bool startWithOptions = false,
    Future<PlanOutcome> Function(Task task, PlanOption option)? apply,
  }) async {
    final controller = _controller(context);
    if (!controller.profileLoaded) {
      showResult(context, const ActionResult.error('Espera a que se cargue tu perfil.'));
      return false;
    }
    if (!context.mounted) return false;
    final targets = FlyTargets.maybeOf(context);
    final choice = await showRecommendationPanel(
      context,
      task: draft,
      startWithOptions: startWithOptions,
      now: () => controller.now,
      decide: controller.planDecisionFor,
      decideAround: controller.planDecisionAround,
      dayLoad: controller.dayLoad,
      onApply: apply ?? controller.applyPlanOption,
      onRejected: controller.recordPlanRejected,
    );
    if (choice == null || !context.mounted) return false;
    final outcome = choice.outcome;
    showResult(context, outcome);
    final start = outcome.task?.scheduledStart;
    if (start != null) controller.say('Listo: ${TaskLabels.day(start, today: controller.now).toLowerCase()} a las ${TimeFormat.clock(start)}');
    unawaited(Sounds.play(outcome.task?.generatedByAlgorithm == true ? AppSound.accept : AppSound.confirm));
    final task = outcome.task;
    final freed = outcome.freed;
    if (freed != null && context.mounted) await _offerFreedSlot(context, freed);
    // Se muestra la actividad recién guardada para comprobar que quedó bien.
    // Una actividad nueva se muestra para comprobar que quedó bien. Sin esperar:
    // la barra se limpia mientras el detalle está abierto.
    if (task != null && draft.id == null && context.mounted) {
      unawaited(openTask(context, task, justCreated: true, targets: targets));
    }
    return true;
  }

  /// Propone aprovechar el espacio que quedó libre. Se aplica solo si el usuario
  /// acepta, y aceptarlo no vuelve a proponer nada: no hay cadenas de cambios.
  static Future<void> _offerFreedSlot(BuildContext context, FreedSlotSuggestion freed) async {
    final accepted = await showMoodyDialog<bool>(
      context,
      maxWidth: 420,
      builder: (dialogContext) => SheetScaffold(
        title: 'Te quedó un espacio libre',
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Ahora no')),
          FilledButton(
            key: const ValueKey('freed-accept'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Adelantarla'),
          ),
        ],
        children: [Text(freed.message, textAlign: TextAlign.center)],
      ),
    );
    if (accepted != true || !context.mounted) return;
    final result = await _controller(context).applyPlanOption(
      freed.task,
      PlanOption(
        kind: PlanOptionKind.recommended,
        label: '',
        reason: 'Aprovecha el espacio que quedó libre.',
        slot: freed.slot,
      ),
    );
    if (context.mounted) showResult(context, result);
  }

  /// Un compromiso fijo solo se mueve si el usuario le quita antes esa condición.
  static Future<bool> _confirmUnfix(BuildContext context, Task task) async {
    final accepted = await showMoodyDialog<bool>(
      context,
      maxWidth: 420,
      builder: (dialogContext) => SheetScaffold(
        title: 'Es fija',
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Dejarla como está')),
          FilledButton(
            key: const ValueKey('unfix-accept'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Permitir moverla'),
          ),
        ],
        children: [
          Text(
            '«${task.title}» no se puede mover. ¿Quieres quitarle esa condición?',
            textAlign: TextAlign.center,
          ),
        ],
      ),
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

  /// Panel de energía: decir cómo se siente o registrar un descanso.
  static Future<void> openEnergy(BuildContext context) async {
    final controller = _controller(context);
    final choice = await showEnergyPanel(context, controller.displayedEnergy);
    if (!context.mounted) return;
    if (choice == EnergyPanelAction.report) {
      await showDailyCheckIn(context, editing: true);
    } else if (choice is FeelChoice) {
      // Un ajuste pequeño según cómo se siente; el registro diario lo guarda.
      final energy = ((controller.displayedEnergy ?? 60) + choice.delta).clamp(0.0, 100.0);
      final result = await controller.saveDailyCheckIn(energy: energy, mood: choice.mood);
      if (context.mounted) {
        showResult(context, result.ok ? ActionResult('Gracias. Tu energía queda en ${energy.round()} %.') : result);
      }
    } else if (choice is RestChoice) {
      await controller.registerRest(choice.kind, choice.minutes);
      if (context.mounted) showResult(context, const ActionResult('Descanso registrado.'));
    }
  }

  /// Pregunta por energía baja, una sola vez por día.
  static Future<void> maybeAskLowEnergy(BuildContext context) async {
    final controller = _controller(context);
    if (!controller.needsLowEnergyCheck) return;
    unawaited(Sounds.play(AppSound.notice));
    final answer = await showLowEnergyDialog(context);
    if (!context.mounted) return;
    await controller.answerLowEnergy(answer ?? TaskEnergyFeedback.normal);
    if (answer == TaskEnergyFeedback.tired && context.mounted) await _offerSlowDown(context);
  }

  /// Con cansancio y tareas exigentes por delante, ofrece descansar o moverlas.
  /// Nunca bloquea ni mueve nada por su cuenta.
  static Future<void> _offerSlowDown(BuildContext context) async {
    final controller = _controller(context);
    final demanding = controller.demandingPendingToday;
    if (demanding.isEmpty) return;
    final next = demanding.first;
    final choice = await showSlowDownDialog(context, next);
    if (!context.mounted) return;
    switch (choice) {
      case SlowDownChoice.rest:
        await openEnergy(context);
      case SlowDownChoice.reorganize:
        await plan(context, next.withoutSchedule());
      case null:
        break;
    }
  }

  /// Completar (o reabrir) desde el control circular.
  static Future<void> toggleComplete(BuildContext context, Task task) =>
      task.isCompleted ? reopen(context, task) : complete(context, task);

  static Future<void> reopen(BuildContext context, Task task) async {
    final result = await _controller(context).reopenTask(task);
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
    final done = await controller.markDone(task);
    if (!context.mounted) return;
    if (!done.ok) {
      showResult(context, done);
      return;
    }
    Haptics.success();
    unawaited(Sounds.play(AppSound.complete));
    final current = controller.taskById(task.id) ?? task;
    // Primero en la propia tarjeta; si no está a la vista, en una ventana.
    final (answeredInline, inline) = await InlineCompletion.ask(current);
    if (!context.mounted) return;
    final feeling = answeredInline ? inline : await showFeelingDialog(context, current);
    if (!context.mounted) return;
    if (feeling?.cancelled ?? false) {
      await reopen(context, controller.taskById(task.id) ?? current);
      return;
    }
    // Cerrar el diálogo equivale a "igual": no cambia la energía.
    final feedback = feeling?.feedback ?? TaskEnergyFeedback.normal;
    final result = await controller.recordAttempt(
      controller.taskById(task.id) ?? current,
      feedback: feedback,
      actualDurationMinutes: feeling?.actualMinutes,
      actualSatisfaction: feeling?.actualSatisfaction,
    );
    if (!context.mounted) return;
    if (!result.ok) showResult(context, result);
    if (result.ok) controller.say(current.isEvent ? '¡Qué bien que fuiste!' : '¡Bien hecho!');
    if (feedback == TaskEnergyFeedback.tired) {
      await _offerSlowDown(context);
    } else {
      await maybeAskLowEnergy(context);
    }
  }

  /// «¿La hiciste?». Reagendar no cambia nada hasta elegir un horario nuevo:
  /// si se cierra el panel sin elegir, vuelve la misma pregunta y la tarea
  /// queda exactamente como estaba.
  static Future<void> _resolveOverdue(BuildContext context, Task task) async {
    final controller = _controller(context);
    while (context.mounted) {
      final answer = await showOverdueDialog(context, task);
      if (answer == null || !context.mounted) return;
      if (answer == OverdueAnswer.notDone) {
        final saved = await plan(
          context,
          task,
          startWithOptions: true,
          apply: (draft, option) async {
            final resolved = await controller.resolveOverdue(task, OverdueAnswer.notDone);
            if (!resolved.ok) return PlanOutcome.error(resolved.message);
            final fresh = controller.taskById(task.id) ?? task;
            return controller.applyPlanOption(fresh, option);
          },
        );
        if (saved || !context.mounted) return;
        continue;
      }
      final result = await controller.resolveOverdue(task, answer);
      if (!context.mounted) return;
      showResult(context, result);
      if (result.ok && answer == OverdueAnswer.done) {
        Haptics.success();
        unawaited(Sounds.play(AppSound.complete));
      }
      return;
    }
  }

  /// Abre el detalle de una tarea y ejecuta la acción elegida.
  static Future<void> openTask(BuildContext context, Task task, {bool justCreated = false, FlyTargets? targets}) async {
    final controller = _controller(context);
    final result = await showTaskDetail(
      context,
      controller.taskById(task.id) ?? task,
      now: controller.now,
      categories: controller.activeCategories,
      justCreated: justCreated,
      better: (task.generatedByAlgorithm || justCreated) ? null : controller.betterSlotFor(controller.taskById(task.id) ?? task),
    );
    if (result == null || !context.mounted) return;
    var current = controller.taskById(task.id) ?? task;
    if (result.action == TaskDetailAction.delete) {
      final deleted = await controller.deleteTask(current);
      if (context.mounted) showResult(context, deleted);
      return;
    }
    // Las ediciones se guardan antes de cualquier otra acción.
    if (result.edited) {
      final saved = await _saveEdits(context, current, result.task);
      if (!context.mounted || saved == null) return;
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
    }
  }

  /// Guarda las ediciones del panel. Un cambio de horario pasa por el algoritmo;
  /// los demás datos se guardan directo.
  static Future<Task?> _saveEdits(BuildContext context, Task original, Task edited) async {
    final controller = _controller(context);
    final scheduleChanged =
        edited.scheduledDate != original.scheduledDate ||
        edited.scheduledStart != original.scheduledStart ||
        edited.durationMinutes != original.durationMinutes;
    if (scheduleChanged && edited.isActive && edited.scheduledDate != null) {
      final saved = await plan(context, edited);
      return saved ? controller.taskById(edited.id) : null;
    }
    final result = await controller.updateTask(edited);
    if (!context.mounted) return null;
    showResult(context, result);
    return result.ok ? controller.taskById(edited.id) ?? edited : null;
  }
}
