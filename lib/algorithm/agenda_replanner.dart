import 'available_slot_generator.dart';
import 'schedule_recommendation_engine.dart';
import 'slot_scorer.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../models/energy_state.dart';

/// Resultado de una propuesta de replanificación
class ReplanningProposal {
  const ReplanningProposal({
    required this.changes,
    required this.explanation,
    required this.isValid,
    this.validationError,
  });

  /// Lista de cambios propuestos
  final List<ReplanningChange> changes;

  /// Explicación legible de la propuesta
  final String explanation;

  /// Si la propuesta es válida globalmente (sin nuevos conflictos)
  final bool isValid;

  /// Error de validación si no es válida
  final String? validationError;

  bool get hasChanges => changes.isNotEmpty;
}

/// Un cambio individual en la replanificación
class ReplanningChange {
  const ReplanningChange({
    required this.taskId,
    required this.taskTitle,
    required this.oldSlot,
    required this.newSlot,
    required this.reason,
    this.isFixed = false,
  });

  final String taskId;
  final String taskTitle;
  final AvailableSlot oldSlot;
  final AvailableSlot newSlot;
  final String reason;
  final bool isFixed;

  String get formattedOld =>
      '${_formatTime(oldSlot.start)}–${_formatTime(oldSlot.end)}';
  String get formattedNew =>
      '${_formatTime(newSlot.start)}–${_formatTime(newSlot.end)}';

  static String _formatTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

/// Motor de replanificación inteligente de agenda
class AgendaReplanner {
  AgendaReplanner({
    AvailableSlotGenerator? slotGenerator,
    ScheduleRecommendationEngine? recommendationEngine,
    SlotScorer? slotScorer,
  }) : slotGenerator = slotGenerator ?? AvailableSlotGenerator(),
       recommendationEngine = recommendationEngine ?? ScheduleRecommendationEngine(),
       slotScorer = slotScorer ?? SlotScorer();

  final AvailableSlotGenerator slotGenerator;
  final ScheduleRecommendationEngine recommendationEngine;
  final SlotScorer slotScorer;

  /// Analiza y propone una replanificación para acomodar un cambio
  ///
  /// [triggerTask] - La tarea que provocó el cambio (pospuesta, duración cambiada, etc.)
  /// [triggerChange] - Descripción del cambio que originó la replanificación
  /// [agenda] - Todas las tareas actuales
  /// [profile] - Perfil del usuario
  /// [now] - Momento actual
  /// [energyState] - Estado energético actual
  ///
  /// Retorna una propuesta de replanificación (válida o con error)
  ReplanningProposal replan({
    required Task triggerTask,
    required String triggerChange,
    required List<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final allTasks = agenda.toList(growable: false);

    // 1. Identificar tareas afectadas (conflictos directos con el trigger)
    final affectedTasks = _findAffectedTasks(
      triggerTask: triggerTask,
      triggerChange: triggerChange,
      agenda: allTasks,
      now: now,
    );

    if (affectedTasks.isEmpty) {
      return ReplanningProposal(
        changes: const [],
        explanation: 'No se detectaron conflictos que requieran replanificación.',
        isValid: true,
      );
    }

    // 2. Clasificar: fijas vs reprogramables
    affectedTasks
        .where((t) => t.schedulingFlexibility == TaskSchedulingFlexibility.fixed)
        .toList(); // Fixed tasks identified but not moved
    final reprogrammableTasks = affectedTasks
        .where((t) => t.schedulingFlexibility == TaskSchedulingFlexibility.reprogrammable)
        .toList();

    if (reprogrammableTasks.isEmpty) {
      return ReplanningProposal(
        changes: const [],
        explanation:
            'Las tareas afectadas son fijas y no pueden moverse automáticamente.',
        isValid: false,
        validationError: 'Solo tareas fijas afectadas; se requiere intervención manual.',
      );
    }

    // 3. Calcular nuevos slots para tareas reprogramables
    final changes = <ReplanningChange>[];
    var currentAgenda = allTasks;

    for (final task in reprogrammableTasks) {
      // Generar recomendaciones para esta tarea
      final recommendations = recommendationEngine.recommend(
        task: task.copyWith(
          // Quitar horario actual para buscar nuevo
          scheduledDate: null,
          scheduledHour: null,
          scheduledMinute: null,
        ),
        profile: profile,
        agenda: currentAgenda.where((t) => t.id != task.id).toList(),
        now: now,
        energyState: energyState,
      );

      if (recommendations.isEmpty) {
        return ReplanningProposal(
          changes: const [],
          explanation:
              'No se encontraron horarios viables para "${task.title}".',
          isValid: false,
          validationError: 'Sin slots disponibles para tarea reprogramable.',
        );
      }

      // Usar la mejor recomendación
      final bestRec = recommendations.first;
      final oldSlot = _taskToSlot(task);
      final newSlot = bestRec.slot;

      if (oldSlot == null) continue; // Skip if no current slot

      changes.add(ReplanningChange(
        taskId: task.id!,
        taskTitle: task.title,
        oldSlot: oldSlot,
        newSlot: newSlot,
        reason: 'Reubicada por: $triggerChange',
      ));

      // Actualizar agenda simulada para siguiente iteración
      currentAgenda = currentAgenda.map((t) {
        if (t.id == task.id) {
          return t.copyWith(
            scheduledDate: DateTime(newSlot.start.year, newSlot.start.month, newSlot.start.day),
            scheduledHour: newSlot.start.hour,
            scheduledMinute: newSlot.start.minute,
          );
        }
        return t;
      }).toList();
    }

    // 4. Verificar viabilidad global (sin nuevos conflictos en cadena)
    final validation = _validateGlobalViability(
      changes: changes,
      currentAgenda: currentAgenda,
      profile: profile,
      now: now,
    );

    if (!validation.isValid) {
      return ReplanningProposal(
        changes: changes,
        explanation: validation.error!,
        isValid: false,
        validationError: validation.error,
      );
    }

    // 5. Generar explicación
    final explanation = _generateExplanation(changes, triggerChange);

    return ReplanningProposal(
      changes: changes,
      explanation: explanation,
      isValid: true,
    );
  }

  /// Encuentra tareas que colisionan con el cambio del trigger
  List<Task> _findAffectedTasks({
    required Task triggerTask,
    required String triggerChange,
    required List<Task> agenda,
    required DateTime now,
  }) {
    final affected = <Task>[];
    final triggerSlot = _taskToSlot(triggerTask);
    if (triggerSlot == null) return affected;

    for (final task in agenda) {
      if (task.id == triggerTask.id || task.isCompleted) continue;
      final taskSlot = _taskToSlot(task);
      if (taskSlot == null) continue;

      // Verificar solapamiento
      if (triggerSlot.start.isBefore(taskSlot.end) &&
          triggerSlot.end.isAfter(taskSlot.start)) {
        affected.add(task);
      }
    }

    return affected;
  }

  /// Convierte una tarea programada a AvailableSlot
  AvailableSlot? _taskToSlot(Task task) {
    if (task.scheduledDate == null || task.scheduledHour == null) return null;
    final start = DateTime(
      task.scheduledDate!.year,
      task.scheduledDate!.month,
      task.scheduledDate!.day,
      task.scheduledHour!,
      task.scheduledMinute ?? 0,
    );
    final duration = task.durationMinutes ?? 60;
    final end = start.add(Duration(minutes: duration));
    return AvailableSlot(start: start, end: end);
  }

  /// Valida que la replanificación no cree nuevos conflictos
  _ValidationResult _validateGlobalViability({
    required List<ReplanningChange> changes,
    required List<Task> currentAgenda,
    required UserProfile profile,
    required DateTime now,
  }) {
    // Verificar que no hay solapamientos entre tareas movidas
    final movedSlots = <AvailableSlot>[];
    for (final change in changes) {
      for (final existing in movedSlots) {
        if (change.newSlot.start.isBefore(existing.end) &&
            change.newSlot.end.isAfter(existing.start)) {
          return _ValidationResult(
            isValid: false,
            error: 'Conflicto en cadena: "${change.taskTitle}" se solapa con otra tarea movida.',
          );
        }
      }
      movedSlots.add(change.newSlot);
    }

    // Verificar contra tareas fijas no movidas
    for (final change in changes) {
      for (final task in currentAgenda) {
        if (task.id == change.taskId) continue;
        if (task.schedulingFlexibility == TaskSchedulingFlexibility.fixed) {
          final taskSlot = _taskToSlot(task);
          if (taskSlot != null &&
              change.newSlot.start.isBefore(taskSlot.end) &&
              change.newSlot.end.isAfter(taskSlot.start)) {
            return _ValidationResult(
              isValid: false,
              error: 'Conflicto con tarea fija "${task.title}".',
            );
          }
        }
      }
    }

    // Verificar que los nuevos slots caben en disponibilidad
    for (final change in changes) {
      final freeWindows = slotGenerator.generate(
        task: currentAgenda.firstWhere((t) => t.id == change.taskId),
        profile: profile,
        agenda: currentAgenda.where((t) => t.id != change.taskId).toList(),
        now: now,
      );
      bool fits = false;
      for (final window in freeWindows) {
        if (!change.newSlot.start.isBefore(window.start) &&
            !change.newSlot.end.isAfter(window.end)) {
          fits = true;
          break;
        }
      }
      if (!fits) {
        return _ValidationResult(
          isValid: false,
          error: 'Nuevo horario para "${change.taskTitle}" fuera de disponibilidad.',
        );
      }
    }

    return _ValidationResult(isValid: true);
  }

  String _generateExplanation(List<ReplanningChange> changes, String triggerChange) {
    if (changes.isEmpty) return 'Sin cambios necesarios.';

    final taskNames = changes.map((c) => c.taskTitle).join(', ');
    final count = changes.length;
    return 'Se moverán $count tarea${count > 1 ? 's' : ''} ($taskNames) debido a: $triggerChange.';
  }
}

class _ValidationResult {
  const _ValidationResult({required this.isValid, this.error});
  final bool isValid;
  final String? error;
}