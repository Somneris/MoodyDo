// Cubre: modelo de planificación (anotaciones, estados, eventos de todo el día,
// datos antiguos compatibles) y reglas de categorías y porcentajes.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/espacios_libres.dart';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:moodydo/modelos/categoria.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';

void main() {
  group('Task', () {
    test('los datos antiguos sin campos nuevos se leen con valores seguros', () {
      final task = Task.fromJson({
        'id': 'viejo',
        'title': 'Tarea antigua',
        'type': 'task',
        'status': 'pending',
      });
      expect(task.isNote, isFalse);
      expect(task.allDay, isFalse);
      expect(task.resolution, isNull);
      expect(task.rescheduleCount, 0);
      expect(task.statsRecorded, isFalse);
    });

    test('los campos nuevos sobreviven a la ida y vuelta JSON', () {
      final original = Task(
        id: 'a',
        title: 'Cerrada',
        isNote: true,
        allDay: true,
        resolution: TaskResolution.cancelled,
        resolvedAt: DateTime(2026, 11, 9, 10),
        confirmedAt: DateTime(2026, 11, 9, 11),
        rescheduleCount: 2,
        reagendaCount: 1,
        statsRecorded: true,
      );
      final copy = Task.fromJson(original.toJson());
      expect(copy.isNote, isTrue);
      expect(copy.allDay, isTrue);
      expect(copy.resolution, TaskResolution.cancelled);
      expect(copy.resolvedAt, original.resolvedAt);
      expect(copy.confirmedAt, original.confirmedAt);
      expect(copy.rescheduleCount, 2);
      expect(copy.reagendaCount, 1);
      expect(copy.statsRecorded, isTrue);
    });

    test('el estado distingue completada, no realizada, cancelada y reprogramada', () {
      final date = DateTime(2026, 11, 9);
      expect(Task(id: 'a', title: 'x').status, TaskStatus.pending);
      expect(Task(id: 'a', title: 'x', scheduledDate: date).status, TaskStatus.scheduled);
      expect(
        Task(id: 'a', title: 'x', scheduledDate: date, rescheduleCount: 1).status,
        TaskStatus.rescheduled,
      );
      expect(Task(id: 'a', title: 'x', isCompleted: true).status, TaskStatus.completed);
      expect(
        Task(id: 'a', title: 'x', resolution: TaskResolution.notDone).status,
        TaskStatus.notDone,
      );
      expect(
        Task(id: 'a', title: 'x', resolution: TaskResolution.cancelled).status,
        TaskStatus.cancelled,
      );
    });

    test('una anotación no exige categoría ni vence', () {
      final note = Task(id: 'n', title: 'Comprar cuaderno', isNote: true, deadline: DateTime(2020));
      expect(note.validate(), isNull);
      expect(note.isActive, isFalse);
      expect(note.isOverdueAt(DateTime(2026)), isFalse);
    });

    test('planificar exige categoría, prioridad y satisfacción, pero admite duración desconocida', () {
      final base = Task(id: 't', title: 'Estudiar');
      expect(base.validateForPlanning(), isNotNull);
      expect(base.copyWith(category: 'Estudio').validateForPlanning(), isNotNull);
      expect(
        base.copyWith(category: 'Estudio', importance: 2).validateForPlanning(),
        isNotNull,
      );
      expect(
        base.copyWith(category: 'Estudio', importance: 2, satisfaction: 3).validateForPlanning(),
        isNull,
      );
    });

    test('un evento exige fin salvo que sea de todo el día', () {
      final event = Task(
        id: 'e',
        title: 'Clase',
        type: TaskType.event,
        scheduledDate: DateTime(2026, 11, 9),
        scheduledHour: 8,
        category: 'Estudio',
        importance: 3,
        satisfaction: 3,
      );
      expect(event.validateForPlanning(), isNotNull);
      expect(event.copyWith(durationMinutes: 120).validateForPlanning(), isNull);
      final allDay = Task(
        id: 'd',
        title: 'Viaje',
        type: TaskType.event,
        allDay: true,
        scheduledDate: DateTime(2026, 11, 9),
        category: 'Ocio y recreación',
        importance: 2,
        satisfaction: 5,
      );
      expect(allDay.validateForPlanning(), isNull);
    });

    test('el evento de todo el día bloquea el día; las cerradas y notas no bloquean', () {
      final profile = UserProfile(
        usualAvailability: [
          WeeklyTimeRange(
            weekdays: Weekday.values.toSet(),
            startMinuteOfDay: 8 * 60,
            endMinuteOfDay: 20 * 60,
          ),
        ],
      );
      final day = DateTime(2026, 11, 10);
      final draft = Task(id: 'x', title: 'Leer', durationMinutes: 60);
      bool freeThatDay(List<Task> agenda) => const AvailableSlotGenerator()
          .generate(task: draft, profile: profile, agenda: agenda, now: DateTime(2026, 11, 9, 7))
          .any((slot) => slot.start.day == day.day);

      Task allDay({TaskResolution? resolution, bool note = false}) => Task(
        id: 'd',
        title: 'Viaje',
        type: TaskType.event,
        allDay: true,
        scheduledDate: day,
        resolution: resolution,
        isNote: note,
      );
      expect(freeThatDay([allDay()]), isFalse);
      expect(freeThatDay([allDay(resolution: TaskResolution.cancelled)]), isTrue);
      expect(freeThatDay([allDay(note: true)]), isTrue);
    });
  });

  group('UserProfile', () {
    test('un perfil antiguo se lee y pide las preferencias nuevas sin perder historial', () {
      final old = UserProfile.fromJson({
        'onboardingCompletedAt': '2026-10-01T00:00:00.000',
        'history': {'processedFeedbackIds': ['a']},
      });
      expect(old.needsPlanningPreferences, isTrue);
      expect(old.history.processedFeedbackIds, ['a']);
      expect(old.graceMinutes, UserProfile.defaultGraceMinutes);
    });

    test('categorías, sueño, franjas y memoria sobreviven a la ida y vuelta JSON', () {
      final profile = UserProfile(
        categories: CategoryRules.defaults(),
        sleepWindow: const SleepWindow(
          bedtimeEarliest: 23 * 60,
          bedtimeLatest: 2 * 60,
          wakeEarliest: 6 * 60,
          wakeLatest: 9 * 60,
        ),
        productivePeriods: const {ProductivePeriod.morning, ProductivePeriod.night},
        history: UserProfileHistory(
          categoryStats: const [
            CategoryStats(category: 'Estudio', completed: 3, completedByPeriod: {'morning': 2}),
          ],
          restStats: const [RestStats(kind: RestKind.nap, count: 2, totalMinutes: 40)],
          preferenceChanges: 1,
        ),
      );
      final copy = UserProfile.fromJson(profile.toJson());
      expect(copy.categories.map((c) => c.name), CategoryRules.defaultNames);
      expect(copy.sleepWindow!.minHours, 4);
      expect(copy.sleepWindow!.maxHours, 10);
      expect(copy.productivePeriods, profile.productivePeriods);
      expect(copy.history.categoryStats.single.completedByPeriod['morning'], 2);
      expect(copy.history.restStats.single.kind, RestKind.nap);
      expect(copy.history.preferenceChanges, 1);
      expect(copy.needsPlanningPreferences, isFalse);
    });

    test('las franjas de antes pasan a la que las contiene', () {
      final profile = UserProfile.fromJson({'productivePeriods': ['earlyMorning', 'afterNoon']});
      expect(profile.productivePeriods, {ProductivePeriod.morning, ProductivePeriod.afternoon});
    });

    test('la franja productiva se obtiene de la hora', () {
      expect(ProductivePeriod.ofHour(4), ProductivePeriod.dawn);
      expect(ProductivePeriod.ofHour(13), ProductivePeriod.afternoon);
      expect(ProductivePeriod.ofHour(23), ProductivePeriod.night);
      expect(ProductivePeriod.ofHour(2), ProductivePeriod.lateNight);
    });
  });

  group('CategoryRules', () {
    int total(List<CategoryPreference> list) =>
        CategoryRules.active(list).fold(0, (sum, c) => sum + c.sharePercent);

    test('los valores iniciales son válidos', () {
      expect(CategoryRules.validate(CategoryRules.defaults()), isNull);
    });

    test('cambiar un porcentaje ajusta los demás y mantiene 100', () {
      for (final percent in [0, 7, 33, 60, 100]) {
        final next = CategoryRules.setShare(CategoryRules.defaults(), 'Trabajo', percent);
        expect(total(next), 100, reason: '$percent');
        expect(next.first.sharePercent, percent);
      }
    });

    test('el ajuste conserva la proporción entre las demás', () {
      final uneven = [
        const CategoryPreference(name: 'A', sharePercent: 50),
        const CategoryPreference(name: 'B', sharePercent: 30),
        const CategoryPreference(name: 'C', sharePercent: 20),
      ];
      final next = CategoryRules.setShare(uneven, 'A', 75);
      expect(next[1].sharePercent, greaterThan(next[2].sharePercent));
      expect(total(next), 100);
    });

    test('desde 100 % se puede volver a repartir', () {
      final all = CategoryRules.setShare(CategoryRules.defaults(), 'Trabajo', 100);
      final back = CategoryRules.setShare(all, 'Trabajo', 40);
      expect(total(back), 100);
      expect(back.skip(1).every((c) => c.sharePercent >= 20), isTrue);
    });

    test('hay un máximo de 10 activas y no se repiten nombres', () {
      var list = CategoryRules.defaults();
      expect(CategoryRules.add(list, 'trabajo'), isNull);
      expect(CategoryRules.add(list, '   '), isNull);
      for (var i = 0; i < 6; i++) {
        list = CategoryRules.add(list, 'Extra $i')!;
        expect(total(list), 100);
      }
      expect(CategoryRules.add(list, 'Una más'), isNull);
    });

    test('archivar conserva la categoría, reparte su parte y respeta el mínimo de 2', () {
      var list = CategoryRules.defaults();
      list = CategoryRules.archive(list, 'Trabajo')!;
      expect(list.firstWhere((c) => c.name == 'Trabajo').archived, isTrue);
      expect(total(list), 100);
      list = CategoryRules.archive(list, 'Estudio')!;
      expect(CategoryRules.archive(list, 'Ocio y recreación'), isNull);
      expect(CategoryRules.archive(list, 'Ocio y recreación', below: true), isNotNull, reason: 'al configurar sí; no deja continuar');
    });

    test('añadir una archivada la reactiva', () {
      final archived = CategoryRules.archive(CategoryRules.defaults(), 'Trabajo')!;
      final back = CategoryRules.add(archived, 'Trabajo')!;
      expect(back.where((c) => c.name == 'Trabajo'), hasLength(1));
      expect(back.first.archived, isFalse);
      expect(total(back), 100);
    });
  });
}
