// Qué hace: Escenario sintético y determinista de un mes de uso, para validar el
//   algoritmo y generar el informe.
// Usado por: demostracion/cargar_datos_de_prueba.dart,
//   demostracion/modo_demostracion.dart
// Depende de: algoritmo/espacios_libres.dart, algoritmo/motor_de_horarios.dart,
//   algoritmo/reglas_de_categorias.dart, estado/controlador_de_la_app.dart,
//   modelos/actividad.dart, modelos/perfil.dart, modelos/registro_diario.dart
// Notas: Las métricas que produce son sintéticas: no describen a personas reales.
import '../algoritmo/reglas_de_categorias.dart';
import 'dart:math';

import '../algoritmo/espacios_libres.dart';
import '../algoritmo/motor_de_horarios.dart';
import '../modelos/registro_diario.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../estado/controlador_de_la_app.dart';

/// Métricas de una ejecución del escenario. Son SINTÉTICAS: describen el
/// comportamiento del algoritmo ante datos simulados, no el de personas
/// reales.
class ScenarioMetrics {
  int tasksCreated = 0;
  int recommended = 0;
  int manualScheduled = 0;
  int noViableSlot = 0;
  int completed = 0;
  int postponed = 0;
  int interrupted = 0;
  int replanningProposed = 0;
  int replanningApplied = 0;
  int replanningRejectedInvalid = 0;
  int conflictsDetected = 0;
  int fixedTasksMoved = 0;
  int fixedMoveRequestsDeclined = 0;
  int manualResolutions = 0;
  int userProposalsEvaluated = 0;
  int userProposalsKept = 0;
  final List<int> estimatedMinutes = [];
  final List<int> actualMinutes = [];
  final List<int> satisfaction = [];

  int get attempts => completed + postponed + interrupted;
  double get completionRate => attempts == 0 ? 0 : completed / attempts;
  double get meanAbsoluteDurationError {
    if (estimatedMinutes.isEmpty) return 0;
    var sum = 0;
    for (var i = 0; i < estimatedMinutes.length; i++) {
      sum += (actualMinutes[i] - estimatedMinutes[i]).abs();
    }
    return sum / estimatedMinutes.length;
  }

  double get meanSatisfaction => satisfaction.isEmpty
      ? 0
      : satisfaction.reduce((a, b) => a + b) / satisfaction.length;

  Map<String, Object> toMap() => {
    'tareasCreadas': tasksCreated,
    'agendadasConRecomendacion': recommended,
    'agendadasManualmente': manualScheduled,
    'sinEspacioViable': noViableSlot,
    'intentos': attempts,
    'completadas': completed,
    'pospuestas': postponed,
    'interrumpidas': interrupted,
    'tasaCompletado': completionRate.toStringAsFixed(3),
    'errorAbsMedioDuracionMin': meanAbsoluteDurationError.toStringAsFixed(1),
    'satisfaccionMedia': meanSatisfaction.toStringAsFixed(2),
    'replanificacionesPropuestas': replanningProposed,
    'replanificacionesAplicadas': replanningApplied,
    'replanificacionesInviables': replanningRejectedInvalid,
    'conflictosDetectados': conflictsDetected,
    'tareasFijasMovidasSinAutorizacion': fixedTasksMoved,
    'propuestasSobreFijasNoAutorizadas': fixedMoveRequestsDeclined,
    'conflictosResueltosManualmente': manualResolutions,
    'propuestasUsuarioEvaluadas': userProposalsEvaluated,
    'propuestasUsuarioRespetadas': userProposalsKept,
  };
}

/// Escenario reproducible de ~30 días de uso.
///
/// Usa los mismos casos de uso de la app ([AppController]) con un reloj
/// controlado y una semilla fija: crear tareas, pedir recomendaciones,
/// elegir, registrar el resultado (completada, pospuesta o interrumpida),
/// aceptar replanificaciones y alimentar el aprendizaje. Incluye rutinas,
/// eventos fijos, tareas reprogramables, fechas deseadas y límite, días con
/// poca disponibilidad, conflictos y días sin espacios viables.
///
/// La "persona simulada" rinde mejor en la mañana para Estudio y en la tarde
/// para Personal, y subestima la duración de Estudio en ~20 %. Así se puede
/// verificar si el historial aprendido refleja esos patrones.
class MonthScenario {
  MonthScenario({this.seed = 2026, this.days = 30});

  final int seed;
  final int days;

  static UserProfile profile() {
    WeeklyTimeRange range(Set<Weekday> days, int startHour, int endHour) =>
        WeeklyTimeRange(
          weekdays: days,
          startMinuteOfDay: startHour * 60,
          endMinuteOfDay: endHour * 60,
        );
    const weekdays = {
      Weekday.monday,
      Weekday.tuesday,
      Weekday.wednesday,
      Weekday.thursday,
      Weekday.friday,
    };
    return UserProfile(
      context: UserContext.studentAndWorker,
      categories: CategoryRules.defaults(),
      usualAvailability: [
        range(weekdays, 7, 21),
        range({Weekday.saturday}, 9, 14),
      ],
      fixedRoutines: [
        FixedRoutine(name: 'Clases', timeRange: range({Weekday.monday, Weekday.wednesday}, 10, 12)),
        FixedRoutine(name: 'Trabajo', timeRange: range({Weekday.tuesday, Weekday.thursday}, 14, 18)),
        FixedRoutine(name: 'Almuerzo', timeRange: range(weekdays, 12, 13)),
      ],
      perceivedHighEnergyPeriods: [range(weekdays, 7, 10)],
      perceivedLowEnergyPeriods: [range(weekdays, 14, 16)],
      taskDistributionPreferences: const TaskDistributionPreferences(
        spreadTasksAcrossDay: true,
        preferredBreakMinutes: 10,
      ),
      preferredFocusMinutes: 45,
      onboardingCompletedAt: DateTime(2026, 1, 1),
      questionnaire: const {
        'contexto': 'Estudio y trabajo',
        'dias': 'Lun, Mar, Mié, Jue, Vie, Sáb',
        'horario': '07:00–21:00 (sábado 09:00–14:00)',
        'energia_alta': 'Mañana',
        'energia_baja': 'Tarde',
        'concentracion': '45 min',
        'organizacion': 'Repartir en el día',
        'pausa': '10 min',
        'rutinas': 'Almuerzo, clases y trabajo',
      },
    );
  }

  static const _templates = [
    ('Estudiar cálculo', 'Estudio', 60, 3, 4, 3),
    ('Leer artículo de investigación', 'Estudio', 45, 2, 3, 4),
    ('Preparar entrega del proyecto', 'Estudio', 90, 3, 5, 3),
    ('Repasar apuntes', 'Estudio', 30, 2, 2, 3),
    ('Responder correos', 'Trabajo', 30, 2, 1, 2),
    ('Informe semanal', 'Trabajo', 60, 3, 3, 2),
    ('Revisar pendientes del equipo', 'Trabajo', 45, 2, 2, 3),
    ('Salir a caminar', 'Personal', 30, 1, 1, 5),
    ('Llamar a la familia', 'Personal', 30, 2, 1, 5),
    ('Meditar', 'Personal', 30, 1, 1, 4),
    ('Ordenar el escritorio', 'Casa', 30, 1, 2, 3),
    ('Hacer mercado', 'Casa', 60, 2, 2, 2),
  ];

  /// Ejecuta el escenario desde `today - days` hasta ayer y deja tareas
  /// pendientes para hoy. [setClock] mueve el reloj del controlador.
  Future<ScenarioMetrics> run(
    AppController controller, {
    required DateTime today,
    required void Function(DateTime) setClock,
  }) async {
    final random = Random(seed);
    final metrics = ScenarioMetrics();
    final start = DateTime(today.year, today.month, today.day - days);

    setClock(start.add(const Duration(hours: 6)));
    await controller.saveProfile(profile());

    for (var offset = 0; offset <= days; offset++) {
      final day = DateTime(start.year, start.month, start.day + offset);
      final isToday = offset == days;
      setClock(day.add(const Duration(hours: 6, minutes: 30)));
      // Registro de inicio del día (energía y, a veces, ánimo).
      await controller.saveDailyCheckIn(
        energy: 55 + random.nextInt(35).toDouble(),
        mood: random.nextBool() ? DailyMood.values[random.nextInt(DailyMood.values.length)] : null,
      );

      // Día sin espacios viables: un viaje fijo ocupa toda la disponibilidad.
      final travelDay = offset % 11 == 7;
      if (travelDay) {
        await _addManual(controller, metrics, Task(
          id: null,
          title: 'Viaje familiar',
          type: TaskType.event,
          category: 'Personal',
          scheduledDate: day,
          scheduledHour: 7,
          scheduledMinute: 0,
          durationMinutes: 14 * 60,
          importance: 3,
        ));
      }

      // Eventos fijos semanales.
      if (day.weekday == DateTime.tuesday && !travelDay) {
        await _addManual(controller, metrics, Task(
          id: null,
          title: 'Reunión con el profe',
          type: TaskType.event,
          category: 'Estudio',
          scheduledDate: day,
          scheduledHour: 9,
          scheduledMinute: 0,
          durationMinutes: 60,
          importance: 3,
          mood: Mood.neutral,
        ));
      }
      if ((day.weekday == DateTime.monday || day.weekday == DateTime.thursday) && !travelDay) {
        await _addManual(controller, metrics, Task(
          id: null,
          title: 'Gimnasio',
          type: TaskType.event,
          category: 'Personal',
          scheduledDate: day,
          scheduledHour: 18,
          scheduledMinute: 0,
          durationMinutes: 60,
          importance: 2,
          mood: Mood.happy,
          schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
        ));
      }

      // Conflicto deliberado cada 9 días: una tarea manual encima de otra.
      if (offset % 9 == 4 && !travelDay) {
        await _addManual(controller, metrics, Task(
          id: null,
          title: 'Ordenar el escritorio',
          category: 'Casa',
          scheduledDate: day,
          scheduledHour: 19,
          scheduledMinute: 0,
          durationMinutes: 30,
          importance: 1,
          schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
        ));
        await _addManual(controller, metrics, Task(
          id: null,
          title: 'Llamada importante',
          type: TaskType.event,
          category: 'Trabajo',
          scheduledDate: day,
          scheduledHour: 19,
          scheduledMinute: 0,
          durationMinutes: 30,
          importance: 3,
        ));
      }

      // Tareas del día: pocas en sábado, ninguna el domingo.
      final count = switch (day.weekday) {
        DateTime.sunday => 0,
        DateTime.saturday => 1,
        _ => 2 + random.nextInt(2),
      };
      for (var i = 0; i < count; i++) {
        final t = _templates[random.nextInt(_templates.length)];
        final withDeadline = random.nextDouble() < 0.3;
        final withProposal = random.nextDouble() < 0.25;
        final draft = Task(
          id: null,
          title: t.$1,
          category: t.$2,
          durationMinutes: t.$3,
          importance: t.$4,
          complexity: t.$5,
          satisfaction: t.$6,
          mood: Mood.values[random.nextInt(Mood.values.length)],
          // En días de viaje la primera tarea vence ese mismo día: no hay
          // ningún espacio viable y la app debe decirlo sin inventar horas.
          deadline: travelDay && i == 0
              ? day.add(const Duration(hours: 20))
              : withDeadline
              ? day.add(Duration(days: 1 + random.nextInt(3), hours: 20))
              : null,
          scheduledDate: withProposal ? day : null,
          scheduledHour: withProposal ? 8 + random.nextInt(11) : null,
          scheduledMinute: withProposal ? 0 : null,
          schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
        );
        metrics.tasksCreated++;
        final options = controller.recommendationsFor(draft);
        if (withProposal) metrics.userProposalsEvaluated++;
        final selectable = options.where((o) => o.isSelectable).toList();
        if (selectable.isEmpty) {
          metrics.noViableSlot++;
          // Queda sin fecha, como haría la app si no hay espacio.
          await controller.addTask(draft.withoutSchedule());
          continue;
        }
        // La persona elige su propuesta si es viable; si no, la mejor.
        // (Puede venir como "Tu propuesta" o fusionada con la mejor opción.)
        final wanted = draft.scheduledStart;
        final proposal = wanted == null
            ? const <ScheduleRecommendation>[]
            : selectable.where((o) => o.slot.start == wanted).toList();
        final choice = proposal.isNotEmpty ? proposal.first : selectable.first;
        if (proposal.isNotEmpty) metrics.userProposalsKept++;
        final result = await controller.scheduleWithRecommendation(draft, choice);
        if (result.ok) metrics.recommended++;
      }

      if (isToday) break;

      // Cerrar el día: registrar el resultado de cada tarea agendada hoy.
      final scheduledToday = controller
          .tasksOn(day)
          .where((task) => !task.isCompleted && task.title != 'Viaje familiar')
          .toList();
      for (final task in scheduledToday) {
        final start = task.scheduledStart;
        if (start == null) continue;
        setClock(task.scheduledEnd!.add(const Duration(minutes: 5)));
        final fit = _hiddenFit(task, start);
        final roll = random.nextDouble();
        final outcome = roll < 0.55 + 0.35 * fit
            ? TaskAttemptOutcome.completed
            : roll < 0.93
            ? TaskAttemptOutcome.postponed
            : TaskAttemptOutcome.interrupted;
        final feedback = fit > 0.75
            ? TaskEnergyFeedback.good
            : fit > 0.5
            ? TaskEnergyFeedback.normal
            : fit > 0.3
            ? TaskEnergyFeedback.tired
            : TaskEnergyFeedback.bad;
        final estimated = task.durationMinutes ?? 60;
        final factor = task.category == 'Estudio' ? 1.2 : 1.0;
        final actual = (estimated * factor + (random.nextInt(11) - 5)).round();
        final satisfaction = (1 + (fit * 4).round()).clamp(1, 5);

        final attempt = await controller.recordAttempt(
          task,
          feedback: feedback,
          outcome: outcome,
          actualDurationMinutes: outcome == TaskAttemptOutcome.completed ? actual : null,
          actualSatisfaction: outcome == TaskAttemptOutcome.postponed ? null : satisfaction,
        );
        switch (outcome) {
          case TaskAttemptOutcome.completed:
            metrics.completed++;
            metrics.estimatedMinutes.add(estimated);
            metrics.actualMinutes.add(actual);
            metrics.satisfaction.add(satisfaction);
          case TaskAttemptOutcome.postponed:
            metrics.postponed++;
          case TaskAttemptOutcome.interrupted:
            metrics.interrupted++;
            metrics.satisfaction.add(satisfaction);
        }
        final replanning = attempt.replanning;
        if (replanning != null) {
          metrics.replanningProposed++;
          if (!replanning.isValid) {
            metrics.replanningRejectedInvalid++;
          } else if (replanning.movesFixedTask) {
            // La persona simulada no autoriza mover actividades fijas.
            metrics.fixedMoveRequestsDeclined++;
          } else {
            final applied = await controller.applyReplanning(replanning);
            if (applied.ok) metrics.replanningApplied++;
          }
        }
      }
    }
    setClock(DateTime(today.year, today.month, today.day, today.hour, today.minute));
    return metrics;
  }

  Future<Task?> _addManual(
    AppController controller,
    ScenarioMetrics metrics,
    Task draft,
  ) async {
    final before = controller.tasks.map((t) => t.id).toSet();
    final result = await controller.addTask(draft);
    if (!result.ok) return null;
    metrics.manualScheduled++;
    final saved = controller.tasks.firstWhere((t) => !before.contains(t.id));
    // Igual que la app: si el horario manual choca, se propone mover las
    // reprogramables afectadas y la persona simulada acepta.
    final proposal = controller.conflictsFor(saved);
    if (proposal.hasChanges || !proposal.isValid) metrics.conflictsDetected++;
    if (proposal.isValid && proposal.hasChanges) {
      metrics.replanningProposed++;
      if (proposal.movesFixedTask) {
        metrics.fixedMoveRequestsDeclined++;
      } else {
        final applied = await controller.applyReplanning(proposal);
        if (applied.ok) metrics.replanningApplied++;
      }
    } else if (!proposal.isValid) {
      // Sin solución automática: la persona quita la hora a las tareas
      // reprogramables afectadas (pasan a "Sin fecha").
      for (final other in controller.tasks.toList()) {
        if (other.id == saved.id || other.isCompleted || other.isFixed) continue;
        final start = other.scheduledStart;
        if (start == null) continue;
        if (start.isBefore(saved.scheduledEnd!) && other.scheduledEnd!.isAfter(saved.scheduledStart!)) {
          await controller.updateTask(other.withoutSchedule());
          metrics.manualResolutions++;
        }
      }
    }
    return saved;
  }

  /// Preferencia oculta de la persona simulada (0-1).
  static double _hiddenFit(Task task, DateTime start) {
    final hour = start.hour;
    return switch (task.category) {
      'Estudio' => hour < 12 ? 0.9 : hour < 16 ? 0.45 : 0.3,
      'Personal' => hour >= 17 ? 0.9 : 0.55,
      'Trabajo' => hour >= 8 && hour < 17 ? 0.7 : 0.4,
      _ => 0.6,
    };
  }

  /// Comprueba que ninguna tarea agendada y pendiente se solape con otra.
  static List<(Task, Task)> overlaps(Iterable<Task> tasks) {
    final scheduled = tasks
        .where((t) => !t.isCompleted && t.scheduledStart != null)
        .toList()
      ..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    final result = <(Task, Task)>[];
    for (var i = 0; i < scheduled.length; i++) {
      for (var j = i + 1; j < scheduled.length; j++) {
        if (!scheduled[j].scheduledStart!.isBefore(scheduled[i].scheduledEnd!)) break;
        result.add((scheduled[i], scheduled[j]));
      }
    }
    return result;
  }

  /// Comprueba que una tarea agendada respete disponibilidad y rutinas.
  static bool respectsProfile(Task task, UserProfile profile) {
    final start = task.scheduledStart;
    if (start == null) return true;
    final end = task.scheduledEnd!;
    final probe = task.withoutSchedule().copyWith(clearDeadline: true, isCompleted: false);
    final windows = const AvailableSlotGenerator(horizonDays: 2).generate(
      task: probe,
      profile: profile,
      agenda: const [],
      now: DateTime(start.year, start.month, start.day),
    );
    return windows.any((w) => !start.isBefore(w.start) && !end.isAfter(w.end));
  }
}
