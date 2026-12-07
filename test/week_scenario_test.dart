// Validación del algoritmo con el escenario reproducible de la semana
// (9–15 nov 2026). Son pruebas de lógica: verifican restricciones y
// propiedades, no recomendaciones exactas. La navegación semanal/mensual se
// prueba en widget_test.dart y el funcionamiento sin conexión en
// sync_service_test.dart; aquí se cubre la persistencia local sin red.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/curva_de_energia.dart';
import 'package:moodydo/algoritmo/espacios_libres.dart';
import 'package:moodydo/algoritmo/nota_de_un_horario.dart';
import 'package:moodydo/demostracion/escenario_de_una_semana.dart';
import 'package:moodydo/modelos/estado_de_energia.dart';
import 'package:moodydo/modelos/actividad.dart';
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
  final scorer = SlotScorer();

  Task byId(String id) => agenda.firstWhere((task) => task.id == '${WeekScenario.idPrefix}$id');

  EnergyState energyFor(int dayOffset, {DateTime? at}) => EnergyState(
    currentEnergy: WeekScenario.energyByDay[dayOffset],
    updatedAt: at ?? now,
  );

  SlotScoreBreakdown scoreAt(Task task, DateTime start, {EnergyState? energy}) => scorer.score(
    task: task,
    slot: AvailableSlot(start: start, end: start.add(Duration(minutes: task.durationMinutes ?? 60))),
    profile: profile,
    agenda: agenda,
    now: now,
    energyState: energy ?? energyFor(0),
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
