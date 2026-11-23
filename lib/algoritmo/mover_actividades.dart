// Qué hace: Propone mover actividades al posponer, interrumpir o chocar; valida que
//   el resultado no cree solapamientos.
// Usado por: algoritmo/recomendar_al_planificar.dart,
//   estado/controlador_de_la_app.dart
// Depende de: algoritmo/espacios_libres.dart, algoritmo/motor_de_horarios.dart,
//   modelos/actividad.dart, modelos/estado_de_energia.dart, modelos/perfil.dart,
//   servicios/formato_de_hora.dart
// Notas: Dart puro. Nunca aplica cambios: el usuario confirma.
import 'espacios_libres.dart';
import 'motor_de_horarios.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../modelos/estado_de_energia.dart';
import '../servicios/formato_de_hora.dart';

/// Motivo que origina una replanificación.
enum ReplanningTrigger {
  /// El usuario pospuso la tarea: se busca un horario posterior.
  postponed,

  /// La tarea se interrumpió: se busca un horario a partir de ahora.
  interrupted,

  /// La tarea quedó en una franja ocupada: se mueven las reprogramables que
  /// colisionan con ella.
  conflict,
}

/// Resultado de una propuesta de replanificación. Nunca se aplica sola: la
/// interfaz debe mostrarla y pedir confirmación.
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

  /// Alguna tarea fija se movería; requiere autorización explícita.
  bool get movesFixedTask => changes.any((change) => change.isFixed);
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

  String get formattedOld => _formatSlot(oldSlot);
  String get formattedNew => _formatSlot(newSlot);

  static String _formatSlot(AvailableSlot slot) {
    const days = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    final day = '${days[slot.start.weekday - 1]} ${slot.start.day}';
    return '$day · ${_formatTime(slot.start)}–${_formatTime(slot.end)}';
  }

  static String _formatTime(DateTime dt) => TimeFormat.clock(dt);
}

/// Replanificador heurístico de la agenda.
///
/// Reutiliza [ScheduleRecommendationEngine] para elegir horarios y
/// [AvailableSlotGenerator] para validar que la agenda resultante no tenga
/// solapamientos ni quede fuera de la disponibilidad. Las tareas fijas solo
/// se proponen para mover cuando son la tarea que el usuario pospuso o
/// interrumpió, y quedan marcadas para que la confirmación sea explícita.
class AgendaReplanner {
  AgendaReplanner({
    AvailableSlotGenerator? slotGenerator,
    ScheduleRecommendationEngine? recommendationEngine,
  }) : slotGenerator = slotGenerator ?? const AvailableSlotGenerator(),
       recommendationEngine =
           recommendationEngine ?? ScheduleRecommendationEngine();

  final AvailableSlotGenerator slotGenerator;
  final ScheduleRecommendationEngine recommendationEngine;

  ReplanningProposal replan({
    required Task triggerTask,
    required ReplanningTrigger trigger,
    required List<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    if (triggerTask.id == null) {
      return const ReplanningProposal(
        changes: [],
        explanation: 'La tarea aún no está guardada.',
        isValid: false,
        validationError: 'Tarea sin identificador.',
      );
    }
    return switch (trigger) {
      ReplanningTrigger.postponed || ReplanningTrigger.interrupted =>
        _rescheduleTrigger(
          triggerTask: triggerTask,
          trigger: trigger,
          agenda: agenda,
          profile: profile,
          now: now,
          energyState: energyState,
        ),
      ReplanningTrigger.conflict => _resolveConflicts(
        triggerTask: triggerTask,
        agenda: agenda,
        profile: profile,
        now: now,
        energyState: energyState,
      ),
    };
  }

  ReplanningProposal _rescheduleTrigger({
    required Task triggerTask,
    required ReplanningTrigger trigger,
    required List<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final oldSlot = _taskToSlot(triggerTask);
    // Posponer implica "más tarde": no se vuelve a proponer la misma franja.
    var searchFrom = now;
    if (trigger == ReplanningTrigger.postponed && oldSlot != null) {
      if (oldSlot.end.isAfter(searchFrom)) searchFrom = oldSlot.end;
    }

    final recommendations = recommendationEngine.recommend(
      task: triggerTask.withoutSchedule(),
      profile: profile,
      agenda: agenda.where((task) => task.id != triggerTask.id),
      now: searchFrom,
      energyState: energyState,
    );
    final best = recommendations.where((r) => r.isSelectable).firstOrNull;
    if (best == null) {
      return ReplanningProposal(
        changes: const [],
        explanation:
            'No hay horarios viables para "${triggerTask.title}" en los próximos '
            '${slotGenerator.horizonDays} días.',
        isValid: false,
        validationError:
            'Sin espacios libres dentro de tu disponibilidad. Puedes elegir un horario manualmente.',
      );
    }

    final label = trigger == ReplanningTrigger.postponed
        ? 'pospuesta'
        : 'interrumpida';
    final change = ReplanningChange(
      taskId: triggerTask.id!,
      taskTitle: triggerTask.title,
      oldSlot: oldSlot ?? best.slot,
      newSlot: best.slot,
      reason: 'Tarea $label. ${best.explanation}',
      isFixed: triggerTask.isFixed,
    );
    return _validated(
      changes: [change],
      agenda: agenda,
      profile: profile,
      now: now,
      explanation: triggerTask.isFixed
          ? '"${triggerTask.title}" es fija: solo se moverá si lo autorizas.'
          : 'Se propone mover "${triggerTask.title}" al siguiente horario conveniente.',
    );
  }

  ReplanningProposal _resolveConflicts({
    required Task triggerTask,
    required List<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    EnergyState? energyState,
  }) {
    final triggerSlot = _taskToSlot(triggerTask);
    if (triggerSlot == null) {
      return const ReplanningProposal(
        changes: [],
        explanation: 'La tarea no tiene horario asignado.',
        isValid: true,
      );
    }

    final affected = agenda.where((task) {
      if (task.id == triggerTask.id || !task.isActive) return false;
      final slot = _taskToSlot(task);
      return slot != null && _overlaps(slot, triggerSlot);
    }).toList()..sort(_byStart);

    if (affected.isEmpty) {
      return const ReplanningProposal(
        changes: [],
        explanation: 'No se detectaron conflictos que requieran replanificación.',
        isValid: true,
      );
    }

    final fixed = affected.where((task) => task.isFixed).toList();
    if (fixed.isNotEmpty) {
      final names = fixed.map((task) => '"${task.title}"').join(', ');
      return ReplanningProposal(
        changes: const [],
        explanation: 'Coincide con $names, que es fija y no se moverá.',
        isValid: false,
        validationError:
            'Conflicto con una actividad fija; elige otro horario manualmente.',
      );
    }

    final changes = <ReplanningChange>[];
    var simulated = List<Task>.of(agenda);
    for (final task in affected) {
      final recommendations = recommendationEngine.recommend(
        task: task.withoutSchedule(),
        profile: profile,
        agenda: simulated.where((other) => other.id != task.id),
        now: now,
        energyState: energyState,
      );
      final best = recommendations.where((r) => r.isSelectable).firstOrNull;
      if (best == null) {
        return ReplanningProposal(
          changes: const [],
          explanation: 'No se encontraron horarios viables para "${task.title}".',
          isValid: false,
          validationError: 'Sin espacios libres para una tarea reprogramable.',
        );
      }
      changes.add(
        ReplanningChange(
          taskId: task.id!,
          taskTitle: task.title,
          oldSlot: _taskToSlot(task)!,
          newSlot: best.slot,
          reason: 'Coincidía con "${triggerTask.title}". ${best.explanation}',
        ),
      );
      simulated = [
        for (final other in simulated)
          other.id == task.id ? other.scheduledAt(best.slot.start) : other,
      ];
    }

    final count = changes.length;
    return _validated(
      changes: changes,
      agenda: agenda,
      profile: profile,
      now: now,
      explanation:
          'Se moverán $count tarea${count > 1 ? 's' : ''} reprogramable${count > 1 ? 's' : ''} '
          'para liberar el horario de "${triggerTask.title}".',
    );
  }

  /// Aplica los cambios sobre una copia de la agenda y comprueba que cada
  /// tarea movida quede en un espacio libre real (disponibilidad, rutinas y
  /// sin solapamientos con el resto de la agenda resultante).
  ReplanningProposal _validated({
    required List<ReplanningChange> changes,
    required List<Task> agenda,
    required UserProfile profile,
    required DateTime now,
    required String explanation,
  }) {
    final byId = {for (final change in changes) change.taskId: change};
    final result = [
      for (final task in agenda)
        byId.containsKey(task.id)
            ? task.scheduledAt(byId[task.id]!.newSlot.start)
            : task,
    ];

    for (final change in changes) {
      final moved = result.firstWhere((task) => task.id == change.taskId);
      final windows = slotGenerator.generate(
        task: moved.withoutSchedule(),
        profile: profile,
        agenda: result.where((task) => task.id != change.taskId),
        now: now,
      );
      final fits = windows.any(
        (window) =>
            !change.newSlot.start.isBefore(window.start) &&
            !change.newSlot.end.isAfter(window.end),
      );
      if (!fits) {
        final error =
            'El nuevo horario de "${change.taskTitle}" generaría un conflicto.';
        return ReplanningProposal(
          changes: changes,
          explanation: error,
          isValid: false,
          validationError: error,
        );
      }
    }

    return ReplanningProposal(
      changes: List.unmodifiable(changes),
      explanation: explanation,
      isValid: true,
    );
  }

  static int _byStart(Task a, Task b) =>
      a.scheduledStart!.compareTo(b.scheduledStart!);

  static bool _overlaps(AvailableSlot a, AvailableSlot b) =>
      a.start.isBefore(b.end) && a.end.isAfter(b.start);

  static AvailableSlot? _taskToSlot(Task task) {
    final start = task.scheduledStart;
    if (start == null) return null;
    return AvailableSlot(start: start, end: task.scheduledEnd!);
  }
}
