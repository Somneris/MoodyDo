// Validación del algoritmo con el escenario reproducible de la semana
// (9–15 nov 2026). Son pruebas de lógica: verifican restricciones y
// propiedades, no recomendaciones exactas. La navegación semanal/mensual se
// prueba en widget_test.dart y el funcionamiento sin conexión en
// sync_service_test.dart; aquí se cubre la persistencia local sin red.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/curva_de_energia.dart';
import 'package:moodydo/algoritmo/espacios_libres.dart';
import 'package:moodydo/algoritmo/recomendar_al_planificar.dart';
import 'package:moodydo/algoritmo/motor_de_horarios.dart';
import 'package:moodydo/algoritmo/nota_de_un_horario.dart';
import 'package:moodydo/demostracion/escenario_de_una_semana.dart';
import 'package:moodydo/modelos/estado_de_energia.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

import 'support/memory_storage.dart';

void main() {
  // Lunes 9 de noviembre, 07:00: inicio de la semana del escenario.
  final now = WeekScenario.start;
  final profile = WeekScenario.profile();
  final agenda = WeekScenario.all();
  final engine = ScheduleRecommendationEngine();
  final scorer = SlotScorer();

  Task byId(String id) => agenda.firstWhere((task) => task.id == '${WeekScenario.idPrefix}$id');

  EnergyState energyFor(int dayOffset, {DateTime? at}) => EnergyState(
    currentEnergy: WeekScenario.energyByDay[dayOffset],
    updatedAt: at ?? now,
  );

  List<ScheduleRecommendation> recommend(Task task, {EnergyState? energy, Iterable<Task>? on}) =>
      engine.recommend(
        task: task.withoutSchedule(),
        profile: profile,
        agenda: (on ?? agenda).where((other) => other.id != task.id),
        now: now,
        energyState: energy ?? energyFor(0),
      );

  bool overlaps(AvailableSlot slot, Task other) {
    final start = other.scheduledStart;
    final end = other.scheduledEnd;
    if (start == null || end == null) return false;
    return slot.start.isBefore(end) && start.isBefore(slot.end);
  }

  SlotScoreBreakdown scoreAt(Task task, DateTime start, {EnergyState? energy}) => scorer.score(
    task: task,
    slot: AvailableSlot(start: start, end: start.add(Duration(minutes: task.durationMinutes ?? 60))),
    profile: profile,
    agenda: agenda,
    now: now,
    energyState: energy ?? energyFor(0),
  );

  final schedulable = agenda.where(
    (task) => !task.isEvent && !task.isCompleted && task.hasKnownDuration && !task.isOverdueAt(now),
  );

  test('el escenario es válido y reproducible', () {
    expect(agenda.every((task) => task.validate() == null), isTrue);
    expect(agenda.every((task) => task.id!.startsWith(WeekScenario.idPrefix)), isTrue);
    expect(agenda.map((task) => task.id).toSet(), hasLength(agenda.length), reason: 'ids únicos');
    expect(WeekScenario.all().map((t) => t.toJson()), agenda.map((t) => t.toJson()));
    // Cobertura pedida: sin duración, sin hora, vencida, completada, fija y flexible.
    expect(agenda.any((t) => !t.isEvent && !t.hasKnownDuration), isTrue);
    expect(agenda.any((t) => t.scheduledDate != null && t.scheduledHour == null), isTrue);
    expect(agenda.any((t) => t.isOverdueAt(now)), isTrue);
    expect(agenda.any((t) => t.isCompleted), isTrue);
    expect(agenda.any((t) => !t.isEvent && t.isFixed), isTrue);
    expect(agenda.any((t) => !t.isEvent && !t.isFixed && t.scheduledHour != null), isTrue);
  });

  test('1. prioridad: a igual franja, más importancia puntúa más', () {
    final start = DateTime(2026, 11, 9, 11);
    final high = scoreAt(byId('lectura-fisica').copyWith(importance: 3), start);
    final low = scoreAt(byId('lectura-fisica').copyWith(importance: 1), start);
    expect(high.priority, greaterThan(low.priority));
    expect(high.score, greaterThan(low.score));
  });

  test('2. urgencia: la fecha límite cercana pesa más y nunca se supera', () {
    final start = DateTime(2026, 11, 9, 11);
    final urgent = scoreAt(byId('proyecto-final'), start);
    final relaxed = scoreAt(byId('proyecto-final').copyWith(clearDeadline: true), start);
    expect(urgent.urgency, greaterThan(relaxed.urgency));

    for (final id in ['proyecto-final', 'parcial-calculo', 'diapositivas']) {
      final task = byId(id);
      final options = recommend(task);
      expect(options, isNotEmpty, reason: id);
      for (final option in options) {
        expect(option.slot.end.isAfter(task.deadline!), isFalse, reason: '$id termina antes del límite');
      }
    }
  });

  test('3. ninguna recomendación se solapa con eventos ni tareas agendadas', () {
    for (final task in schedulable) {
      for (final option in recommend(task)) {
        final clash = agenda.where((other) => other.id != task.id && !other.isCompleted && overlaps(option.slot, other));
        expect(clash, isEmpty, reason: '${task.title} @ ${option.slot.start} choca con ${clash.map((t) => t.title)}');
        expect(option.slot.start.isBefore(now), isFalse, reason: 'nunca en el pasado');
      }
    }
  });

  test('4. la duración cabe en el tiempo disponible y en la disponibilidad declarada', () {
    for (final task in schedulable) {
      for (final option in recommend(task)) {
        expect(option.slot.end.difference(option.slot.start).inMinutes, task.durationMinutes);
        final weekday = Weekday.values[option.slot.start.weekday - 1];
        final startMinute = option.slot.start.hour * 60 + option.slot.start.minute;
        final endMinute = startMinute + task.durationMinutes!;
        final inside = profile.planningAvailability.any(
          (range) => range.weekdays.contains(weekday) &&
              range.startMinuteOfDay <= startMinute &&
              endMinute <= range.endMinuteOfDay,
        );
        expect(inside, isTrue, reason: '${task.title} @ ${option.slot.start}');
        // La rutina de almuerzo también bloquea.
        final lunch = DateTime(option.slot.start.year, option.slot.start.month, option.slot.start.day, 12);
        final routineDay = weekday.index < 5;
        if (routineDay) {
          expect(option.slot.start.isBefore(lunch.add(const Duration(hours: 1))) && lunch.isBefore(option.slot.end), isFalse);
        }
      }
    }
    // Una tarea más larga que cualquier hueco libre no recibe propuestas.
    final huge = byId('lectura-fisica').copyWith(durationMinutes: 18 * 60);
    expect(recommend(huge), isEmpty);
  });

  test('5. la energía cambia la compatibilidad de una tarea exigente', () {
    final start = DateTime(2026, 11, 9, 11);
    final hard = byId('proyecto-final');
    final energetic = scoreAt(hard, start, energy: energyFor(5));
    // Con 35 % la compatibilidad ya puede saturar a 100; se compara con agotamiento.
    final tired = scoreAt(hard, start, energy: EnergyState(currentEnergy: 10, updatedAt: now));
    expect(energetic.energyCompatibility, greaterThan(tired.energyCompatibility));
    expect(energetic.score, greaterThan(tired.score));
    // La dificultad ya no se pide: el gasto esperado sale del tipo o del historial.
    expect(energetic.estimatedTaskEnergyCost, EnergyCurve.baseSpend(hard));
  });

  test('6. la satisfacción esperada interviene en la puntuación', () {
    final start = DateTime(2026, 11, 9, 11);
    final task = byId('escritorio');
    final joyful = scoreAt(task.copyWith(satisfaction: 5), start);
    final annoying = scoreAt(task.copyWith(satisfaction: 1), start);
    expect(joyful.satisfaction, greaterThan(annoying.satisfaction));
    expect(joyful.score, greaterThan(annoying.score));
  });

  test('7. una tarea sin duración no recibe horario inventado ni bloquea la agenda', () {
    final call = byId('llamar-abuela');
    expect(call.hasKnownDuration, isFalse);
    expect(recommend(call), isEmpty);
    // Sin duración no ocupa espacio: el sábado sigue teniendo horas libres.
    final saturday = recommend(byId('escritorio').copyWith(
      deadline: DateTime(2026, 11, 15),
    ));
    expect(saturday, isNotEmpty);
  });

  test('8. una tarea sin hora no bloquea huecos ni cuenta como vencida', () {
    final notebook = byId('cuaderno');
    expect(notebook.scheduledHour, isNull);
    expect(notebook.isOverdueAt(DateTime(2026, 11, 10, 9)), isFalse);
    final withoutIt = recommend(byId('lectura-fisica'), on: agenda.where((t) => t.id != notebook.id));
    final withIt = recommend(byId('lectura-fisica'));
    expect(withIt.map((o) => o.slot.start), withoutIt.map((o) => o.slot.start));
  });

  test('10. agenda saturada: sin huecos no hay propuestas ni errores', () {
    final blocked = [
      ...agenda,
      for (var d = 0; d < 14; d++)
        Task(
          id: 'full-$d',
          title: 'Ocupado',
          type: TaskType.event,
          scheduledDate: DateTime(2026, 11, 9 + d),
          scheduledHour: 0,
          scheduledMinute: 0,
          durationMinutes: 24 * 60 - 1,
        ),
    ];
    expect(recommend(byId('lectura-fisica'), on: blocked), isEmpty);
  });

  test('11. la tarea vencida se reconoce y no se agenda en el pasado', () {
    final overdue = byId('formulario-beca');
    expect(overdue.isOverdueAt(now), isTrue);
    for (final option in recommend(overdue)) {
      expect(option.slot.start.isBefore(now), isFalse);
    }
  });

  test('la semana incluye los casos pedidos y su jueves está sobrecargado', () {
    expect(agenda.any((t) => t.isEvent && !t.isFixed), isTrue, reason: 'evento flexible autorizado');
    expect(agenda.any((t) => t.isEvent && t.allDay), isTrue);
    expect(agenda.any((t) => !t.isEvent && t.rescheduleCount >= 3), isTrue);
    expect(agenda.any((t) => t.isCompleted && (t.actualDurationMinutes ?? 0) > (t.durationMinutes ?? 0)), isTrue);
    expect(agenda.any((t) => t.resolution == TaskResolution.notDone), isTrue);
    expect(agenda.any((t) => t.resolution == TaskResolution.cancelled), isTrue);
    expect(agenda.any((t) => t.isNote), isTrue);
    expect(profile.categories.fold<int>(0, (sum, c) => sum + c.sharePercent), 100);
    final thursday = Task(
      id: 'x',
      title: 'Una más',
      category: 'Estudio',
      importance: 2,
      satisfaction: 3,
      durationMinutes: 30,
      scheduledDate: WeekScenario.day(3),
      scheduledHour: 20,
      scheduledMinute: 30,
    );
    final decision = PlanAdvisor().evaluate(draft: thursday, agenda: agenda, profile: profile, now: now);
    expect(decision.overloaded, isTrue);
    expect(decision.notices.join(' '), contains('cargado'));
  });

  test('las recomendaciones son deterministas', () {
    for (final task in schedulable) {
      final first = recommend(task).map((o) => (o.slot.start, o.breakdown.score)).toList();
      final second = recommend(task).map((o) => (o.slot.start, o.breakdown.score)).toList();
      expect(second, first);
    }
  });

  group('con el controlador (almacenamiento local, sin red)', () {
    late MemoryStorage storage;
    var clock = now;

    AppController controllerFor() => AppController(
      taskRepository: TaskRepository(storage: storage, clock: () => clock),
      profileRepository: UserProfileRepository(storage: storage),
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
      clock: () => clock,
    );

    setUp(() async {
      clock = now;
      storage = MemoryStorage();
      await TaskRepository(storage: storage, clock: () => clock).saveTasks(WeekScenario.all());
      await UserProfileRepository(storage: storage).saveProfile(profile);
    });

    test('9. reprogramar la misma tarea repetidas veces no duplica ni solapa', () async {
      final controller = controllerFor();
      await controller.load();
      await controller.saveDailyCheckIn(energy: WeekScenario.energyByDay[0]);
      final id = '${WeekScenario.idPrefix}proyecto-final';
      final starts = <DateTime>{};
      for (var round = 0; round < 6; round++) {
        final task = controller.taskById(id)!;
        final options = controller.recommendationsFor(task).where((o) => o.isSelectable).toList();
        expect(options, isNotEmpty, reason: 'ronda $round');
        // Alterna entre alternativas para forzar cambios reales de horario.
        final choice = options[round % options.length];
        expect((await controller.scheduleWithRecommendation(task, choice)).ok, isTrue);
        final saved = controller.taskById(id)!;
        starts.add(saved.scheduledStart!);
        expect(controller.tasks.where((t) => t.id == id), hasLength(1));
        expect(controller.tasks.where((t) => t.routineId == null), hasLength(agenda.length));
        final clash = controller.tasks.where(
          (other) => other.id != id && !other.isCompleted && overlaps(AvailableSlot(start: saved.scheduledStart!, end: saved.scheduledEnd!), other),
        );
        expect(clash, isEmpty, reason: 'ronda $round');
        expect(saved.scheduledEnd!.isAfter(saved.deadline!), isFalse);
      }
      expect(starts.length, greaterThan(1));
    });

    test('11/12. vencidas en su grupo; las completadas no reaparecen como pendientes', () async {
      final controller = controllerFor();
      await controller.load();
      Set<String?> ids(Iterable<Task> list) => list.map((t) => t.id).toSet();
      expect(ids(controller.tasks.where(controller.isPastDue)), contains('${WeekScenario.idPrefix}formulario-beca'));
      final taller = '${WeekScenario.idPrefix}taller-2';
      expect(ids(controller.tasks.where((task) => task.isActive)), isNot(contains(taller)));
      // Recorriendo toda la semana, la completada nunca vuelve a "pendientes de hoy".
      for (var d = 0; d < 7; d++) {
        clock = WeekScenario.day(d).add(const Duration(hours: 12));
        expect(controller.pendingToday.map((t) => t.id), isNot(contains(taller)));
      }
    });

    test('13. sin conexión los datos persisten y se recargan iguales', () async {
      final first = controllerFor();
      await first.load();
      final task = first.taskById('${WeekScenario.idPrefix}escritorio')!;
      final option = first.recommendationsFor(task).firstWhere((o) => o.isSelectable);
      await first.scheduleWithRecommendation(task, option);

      final reloaded = controllerFor();
      await reloaded.load();
      expect(reloaded.tasks.map((t) => t.id).toSet(), first.tasks.map((t) => t.id).toSet());
      expect(reloaded.taskById(task.id)!.scheduledStart, option.slot.start);
      expect(reloaded.profile.displayName, 'Usuario de prueba');
    });

    test('14. cada día de la semana muestra sus eventos (base de la vista semanal)', () async {
      final controller = controllerFor();
      await controller.load();
      for (var d = 0; d < 7; d++) {
        final day = WeekScenario.day(d);
        final expected = agenda.where((t) => t.isEvent && t.scheduledDate == day).map((t) => t.id).toSet();
        final shown = controller.tasksOn(day).where((t) => t.isEvent && t.routineId == null).map((t) => t.id).toSet();
        expect(shown, expected, reason: 'día $d');
      }
    });
  });
}
