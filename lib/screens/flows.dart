import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/agenda_replanner.dart';
import '../algorithm/schedule_recommendation_engine.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../widgets/availability_setup_sheet.dart';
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
    final before = controller.tasks.map((task) => task.id).toSet();
    final result = await controller.addTask(draft);
    if (!context.mounted) return result.ok;
    showResult(context, result);
    if (!result.ok) return false;
    final saved = controller.tasks.where((task) => !before.contains(task.id)).firstOrNull;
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
      final configured = await editAvailability(context, required: true);
      if (!configured || !context.mounted) return false;
    }
    if (!context.mounted) return false;
    final selected = await showMoodySheet<ScheduleRecommendation>(
      context,
      builder: (_) => RecommendationSheet(
        task: draft,
        compute: () => controller.recommendationsFor(draft),
      ),
    );
    if (selected == null || !context.mounted) return false;
    final result = await controller.scheduleWithRecommendation(draft, selected);
    if (context.mounted) showResult(context, result);
    return result.ok;
  }

  static Future<bool> editAvailability(BuildContext context, {bool required = false}) async {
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
    final action = await showMoodySheet<TaskDetailAction>(
      context,
      builder: (_) => TaskDetailSheet(task: task),
    );
    if (action == null || !context.mounted) return;
    final controller = _controller(context);
    final current = controller.taskById(task.id) ?? task;
    switch (action) {
      case TaskDetailAction.complete:
        await complete(context, current);
      case TaskDetailAction.reopen:
        await reopen(context, current);
      case TaskDetailAction.edit:
        await edit(context, current);
      case TaskDetailAction.reschedule:
        await recommend(context, current);
      case TaskDetailAction.delete:
        final result = await controller.deleteTask(current);
        if (context.mounted) showResult(context, result);
    }
  }

  static Future<void> edit(BuildContext context, Task task) async {
    final edited = await showMoodySheet<Task>(
      context,
      builder: (_) => TaskEditSheet(task: task),
    );
    if (edited == null || !context.mounted) return;
    final scheduleChanged = edited.scheduledStart != task.scheduledStart ||
        edited.durationMinutes != task.durationMinutes;
    final result = await _controller(context).updateTask(
      scheduleChanged ? edited.copyWith(generatedByAlgorithm: false, clearAiReason: true) : edited,
    );
    if (!context.mounted) return;
    showResult(context, result);
    if (result.ok && scheduleChanged && edited.scheduledStart != null) {
      await _offerConflictResolution(context, edited);
    }
  }
}
