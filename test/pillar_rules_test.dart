// Cubre: las reglas de la propuesta de diseño que usan la nota por pilares: el espacio
// liberado (P3, P3b), la poca energía (EN1) y la mejor hora (AV4).
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/espacios_libres.dart';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:moodydo/algoritmo/reglas_por_pilares.dart';
import 'package:moodydo/algoritmo/recomendar_lugar.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

void main() {
  // Lunes 9 de noviembre de 2026, 15:00.
  final now = DateTime(2026, 11, 9, 15);
  final advisor = PlacementAdvisor();
  final profile = UserProfile(
    categories: CategoryRules.defaults(),
    sleepWindow: const SleepWindow(bedtimeEarliest: 22 * 60 + 30, bedtimeLatest: 23 * 60 + 30, wakeEarliest: 6 * 60, wakeLatest: 7 * 60),
  );

  Task task(String title, {int? hour, int day = 9, int? minutes = 60, int importance = 2, bool fixed = false, DateTime? deadline, TaskType type = TaskType.task}) => Task(
    id: title,
    title: title,
    type: type,
    category: 'Estudio',
    importance: importance,
    satisfaction: 3,
    durationMinutes: minutes,
    deadline: deadline,
    scheduledDate: hour == null ? null : DateTime(2026, 11, day),
    scheduledHour: hour,
    scheduledMinute: hour == null ? null : 0,
    schedulingFlexibility: fixed ? TaskSchedulingFlexibility.fixed : TaskSchedulingFlexibility.reprogrammable,
  );

  group('P3 · el espacio que quedó libre', () {
    final freed = AvailableSlot(start: DateTime(2026, 11, 9, 16), end: DateTime(2026, 11, 9, 17));

    test('propone lo que cabe, sin hora o más tarde, y nunca eventos ni fijas', () {
      final agenda = [
        task('Sin hora', minutes: 30),
        task('Mañana', hour: 9, day: 10, minutes: 45),
        task('Larga', minutes: 120),
        task('Fija', hour: 10, day: 10, fixed: true),
        task('Evento', hour: 11, day: 10, type: TaskType.event),
      ];
      final offer = advisor.freedSlotOffer(freed: freed, agenda: agenda, profile: profile, now: now)!;
      final titles = offer.options.map((o) => o.task.title).toSet();
      expect(titles, isNot(contains('Larga')), reason: 'no cabe en 1 h');
      expect(titles, isNot(contains('Fija')));
      expect(titles, isNot(contains('Evento')));
      expect(titles, contains('Sin hora'));
      expect(offer.slot.start, freed.start);
    });

    test('si quedan a menos de 1 punto dice «cualquiera de estas» y ofrece las dos si caben', () {
      final agenda = [task('Correo', minutes: 20), task('Banco', minutes: 15)];
      final offer = advisor.freedSlotOffer(freed: freed, agenda: agenda, profile: profile, now: now)!;
      expect(offer.anyOf, isTrue, reason: 'son casi iguales');
      expect(offer.both, isNotNull, reason: '20 + 15 min caben en 1 h');
    });

    test('un espacio que ya pasó no se ofrece', () {
      final past = AvailableSlot(start: DateTime(2026, 11, 9, 10), end: DateTime(2026, 11, 9, 11));
      expect(advisor.freedSlotOffer(freed: past, agenda: [task('Sin hora')], profile: profile, now: now), isNull);
    });
  });

  group('EN1 · poca energía', () {
    test('lo que vence hoy o mañana se hace hoy', () {
      final due = task('Entrega', hour: 20, deadline: DateTime(2026, 11, 10, 23));
      final plan = advisor.lowEnergyPlan(pending: [due], agenda: [due], profile: profile, now: now);
      expect(plan.single.today, isTrue);
      expect(plan.single.reason, contains('Vence mañana'));
    });

    test('lo bajo o medio se mueve si hay un lugar 1 punto mejor en 3 días; la razón da las notas', () {
      final late = task('Leer', hour: 22, importance: 1);
      final plan = advisor.lowEnergyPlan(pending: [late], agenda: [late], profile: profile, now: now);
      final decision = plan.single;
      if (!decision.today) {
        expect(decision.moveTo!.day.isAfter(DateTime(2026, 11, 9)), isTrue);
        expect(decision.moveScore! - (decision.stayScore ?? 0), greaterThanOrEqualTo(kRecommendGap));
        expect(decision.reason, contains('Es baja'));
        expect(decision.reason, isNot(contains('Leer')), reason: 'no razona con el título');
      } else {
        expect(decision.reason, contains('1 punto mejor'));
      }
    });
  });

  group('AV4 · otra hora es mejor', () {
    test('un evento o algo fijo nunca recibe otra hora', () {
      final event = task('Clase', hour: 22, type: TaskType.event);
      expect(advisor.betterPlace(task: event, agenda: [event], profile: profile, now: now), isNull);
      final fixed = task('Fija', hour: 22, fixed: true);
      expect(advisor.betterPlace(task: fixed, agenda: [fixed], profile: profile, now: now), isNull);
    });
  });

  group('6 · marcar a tiempo', () {
    Task done(DateTime marked, {int? hour = 10}) => task('X', hour: hour).copyWith(isCompleted: true, completedAt: marked, confirmedAt: marked);

    test('con hora: tarde si se marca más de 1 h después del fin', () {
      expect(AppController.isMarkedLate(done(DateTime(2026, 11, 9, 11, 50))), isFalse, reason: 'terminó 11:00, margen hasta 12:00');
      expect(AppController.isMarkedLate(done(DateTime(2026, 11, 9, 12, 30))), isTrue);
    });

    test('sin hora: tarde si se marca otro día', () {
      final untimed = task('Y').copyWith(scheduledDate: DateTime(2026, 11, 9), isCompleted: true, confirmedAt: DateTime(2026, 11, 10, 8), completedAt: DateTime(2026, 11, 10, 8));
      expect(AppController.isMarkedLate(untimed), isTrue);
    });

    test('los avisos antes, el recordatorio y los olvidos se guardan', () {
      const settings = AppSettings(leads: [30, 10], markReminderOn: true, forgotEvents: ['2026-11-09']);
      final back = AppSettings.fromJson(settings.toJson());
      expect(back.leads, [30, 10]);
      expect(back.markReminderOn, isTrue);
      expect(back.forgotEvents, ['2026-11-09']);
      expect(AppSettings.fromJson(const {}).leads, isEmpty, reason: '«Ninguno» por defecto');
    });
  });
}
