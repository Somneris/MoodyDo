import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/agenda_replanner.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../motion/fly_to_target.dart';
import '../widgets/availability_setup_sheet.dart';
import '../widgets/recommendation_panel.dart';
import '../widgets/sheets.dart';
import '../widgets/task_sheets.dart';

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

  /// Guarda un borrador escrito en la barra. Si su horario manual choca con
  /// otras tareas, ofrece resolverlo (sin moverlas sin confirmación).
  static Future<bool> addTask(BuildContext context, Task draft) async {
    final controller = _controller(context);
    final targets = FlyTargets.maybeOf(context);
    final from = targets == null ? null : rectOf(targets.inputBar);
    final before = controller.tasks.map((task) => task.id).toSet();
    final result = await controller.addTask(draft);
    if (!context.mounted) return result.ok;
    showResult(context, result);
    if (!result.ok) return false;
    final saved = controller.tasks.where((task) => !before.contains(task.id)).firstOrNull;
    if (saved != null && from != null) {
      unawaited(_flyToDestination(context, targets, saved, from));
    }
    if (saved?.scheduledStart != null) {
      await _offerConflictResolution(context, saved!);
    }
    return true;
  }

  static Future<void> _offerConflictResolution(BuildContext context, Task task) async {
    final proposal = _controller(context).conflictsFor(task);
    if (proposal.isValid && !proposal.hasChanges) return;
    if (!context.mounted) return;
    await _confirmReplanning(context, proposal);
  }

  /// Pide hasta tres horarios y guarda el elegido. Devuelve `true` si se
  /// guardó la tarea.
  static Future<bool> recommend(BuildContext context, Task draft) async {
    final controller = _controller(context);
    if (!controller.profileLoaded) {
      showResult(context, const ActionResult.error('Espera a que se cargue tu perfil.'));
      return false;
    }
    if (controller.needsAvailability) {
      final configured = await editAvailability(context);
      if (!configured || !context.mounted) return false;
    }
    if (!context.mounted) return false;
    final targets = FlyTargets.maybeOf(context);
    final choice = await showRecommendationPanel(
      context,
      task: draft,
      suggestedDuration: controller.suggestedDuration,
      compute: controller.recommendationsFor,
      onConfirm: controller.scheduleWithRecommendation,
    );
    if (choice == null || !context.mounted) return false;
    showResult(context, const ActionResult('Horario seleccionado y tarea guardada.'));
    await _flyToDestination(context, targets, choice.task, choice.from);
    return true;
  }

  /// Lleva visualmente la tarea a su destino real (calendario, hoy o
  /// pendientes). Solo se llama tras un guardado exitoso.
  static Future<void> _flyToDestination(
    BuildContext context,
    FlyTargets? targets,
    Task task,
    Rect from,
  ) async {
    if (targets == null || from == Rect.zero) return;
    final controller = _controller(context);
    final target = targets.targetFor(task, controller.now);
    if (target != targets.calendarNav) {
      targets.onNavigate(1);
      await Future<void>.delayed(const Duration(milliseconds: 340));
      if (!context.mounted) return;
    }
    await flyTaskTo(context, task: task, from: from, target: target);
  }

  static Future<bool> editAvailability(BuildContext context) async {
    final controller = _controller(context);
    final updated = await showMoodySheet<UserProfile>(
      context,
      builder: (_) => AvailabilitySetupSheet(profile: controller.profile),
    );
    if (updated == null || !context.mounted) return false;
    final result = await controller.saveProfile(updated, message: 'Disponibilidad guardada.');
    if (context.mounted) showResult(context, result);
    return result.ok && !controller.needsAvailability;
  }

  static Future<void> reportEnergy(BuildContext context) async {
    final controller = _controller(context);
    final level = await showMoodySheet<double>(
      context,
      builder: (_) => EnergySheet(initial: controller.displayedEnergy),
    );
    if (level == null) return;
    await controller.reportEnergy(level);
  }

  /// Completar (o reabrir) desde el control circular.
  static Future<void> toggleComplete(BuildContext context, Task task) =>
      task.isCompleted ? reopen(context, task) : complete(context, task);

  static Future<void> reopen(BuildContext context, Task task) async {
    final result = await _controller(context).reopenTask(task);
    if (context.mounted) showResult(context, result);
  }

  /// Retroalimentación breve; si se pospone o interrumpe, propone un horario
  /// nuevo que solo se aplica con confirmación.
  static Future<void> complete(BuildContext context, Task task) async {
    final feedback = await showMoodySheet<FeedbackResult>(
      context,
      builder: (_) => FeedbackSheet(task: task),
    );
    if (feedback == null || !context.mounted) return;
    final result = await _controller(context).recordAttempt(
      task,
      feedback: feedback.feedback,
      actualDurationMinutes: feedback.actualDurationMinutes,
      actualSatisfaction: feedback.actualSatisfaction,
      outcome: feedback.outcome,
    );
    if (!context.mounted) return;
    if (result.ok && feedback.outcome == TaskAttemptOutcome.completed) {
      Haptics.success();
    }
    showResult(context, result);
    final proposal = result.replanning;
    if (proposal != null) await _confirmReplanning(context, proposal);
  }

  static Future<void> _confirmReplanning(BuildContext context, ReplanningProposal proposal) async {
    final confirmed = await showMoodySheet<bool>(
      context,
      builder: (_) => ReplanningSheet(proposal: proposal),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await _controller(context).applyReplanning(proposal);
    if (context.mounted) showResult(context, result);
  }

  /// Abre el detalle de una tarea y ejecuta la acción elegida.
  static Future<void> openTask(BuildContext context, Task task) async {
    final controller = _controller(context);
    final result = await showTaskDetail(context, task, now: controller.now);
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
        await recommend(context, current);
    }
  }

  /// Guarda las ediciones del panel. Si el horario cambió a mano deja de
  /// figurar como recomendado y se revisan los conflictos.
  static Future<Task?> _saveEdits(BuildContext context, Task original, Task edited) async {
    final controller = _controller(context);
    final scheduleChanged =
        edited.scheduledStart != original.scheduledStart || edited.durationMinutes != original.durationMinutes;
    final result = await controller.updateTask(
      scheduleChanged ? edited.copyWith(generatedByAlgorithm: false, clearAiReason: true) : edited,
    );
    if (!context.mounted) return null;
    showResult(context, result);
    if (!result.ok) return null;
    final saved = controller.taskById(edited.id) ?? edited;
    if (scheduleChanged && saved.scheduledStart != null) {
      await _offerConflictResolution(context, saved);
    }
    return saved;
  }
}
