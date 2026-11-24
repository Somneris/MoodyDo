// Cubre: los indicadores del Perfil (calidad, semana, mejor día, reparto,
// días y franjas), sus recomendaciones y los registros de eliminadas y de
// actividades agendadas fuera de horario.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:moodydo/algoritmo/conclusiones.dart';
import 'package:moodydo/algoritmo/recomendar_al_planificar.dart';
import 'package:moodydo/algoritmo/indicadores_de_progreso.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

import 'support/memory_storage.dart';

// Jueves 15 de octubre de 2026, mediodía.
final _now = DateTime(2026, 10, 15, 12);

Task _done(String title, DateTime at, {String category = 'Estudio', int minutes = 60, DateTime? planned}) => Task(
  id: title,
  title: title,
  category: category,
  durationMinutes: minutes,
  scheduledDate: planned == null ? null : DateTime(planned.year, planned.month, planned.day),
  scheduledHour: planned?.hour,
  isCompleted: true,
  completedAt: at,
);

ProfileIndicators _compute(List<Task> tasks, {UserProfile? profile}) =>
    ProfileIndicators.compute(tasks: tasks, profile: profile ?? UserProfile(categories: CategoryRules.defaults()), now: _now);

void main() {
  test('sin datos no hay cifras', () {
    final indicators = _compute(const []);
    expect(indicators.quality.rate, isNull);
    expect(indicators.weekly.rate, isNull);
    expect(indicators.bestDay, isNull);
    expect(indicators.busiestWeekday, isNull);
    expect(indicators.realBestPeriod, isNull);
    expect(indicators.shares.every((share) => share.minutes == 0), isTrue);
  });

  test('la calidad compara lo planificado con lo que ocurrió y lista cada caso', () {
    final profile = UserProfile(
      categories: CategoryRules.defaults(),
      history: UserProfileHistory(deletedLog: [
        ActivityRecord(title: 'Borrada', at: DateTime(2026, 10, 14), scheduledAt: DateTime(2026, 10, 14, 9)),
        // Sin horario no cuenta como planificada.
        ActivityRecord(title: 'Idea', at: DateTime(2026, 10, 14)),
      ]),
    );
    final indicators = _compute([
      _done('A tiempo', DateTime(2026, 10, 13, 10), planned: DateTime(2026, 10, 13, 9)),
      _done('Otra a tiempo', DateTime(2026, 10, 14, 10), planned: DateTime(2026, 10, 14, 9)),
      Task(id: 'm', title: 'Movida', scheduledDate: DateTime(2026, 10, 16), scheduledHour: 9, rescheduleCount: 1, originalScheduledStart: DateTime(2026, 10, 14, 9)),
      Task(id: 'n', title: 'No hecha', scheduledDate: DateTime(2026, 10, 12), scheduledHour: 9, resolution: TaskResolution.notDone, resolvedAt: DateTime(2026, 10, 13)),
      Task(id: 'x', title: 'Nota', isNote: true),
    ], profile: profile);
    final quality = indicators.quality;
    expect(quality.onPlan.map((t) => t.title), ['A tiempo', 'Otra a tiempo']);
    expect(quality.rescheduled.single.title, 'Movida');
    expect(quality.notDone.single.title, 'No hecha');
    expect(quality.deleted.single.title, 'Borrada');
    expect(quality.rate, 2 / 5);
  });

  test('el cumplimiento semanal va del lunes a hoy y muestra en qué días se completó', () {
    final indicators = _compute([
      _done('Lunes', DateTime(2026, 10, 12, 9)),
      _done('Miércoles', DateTime(2026, 10, 14, 18)),
      _done('Semana pasada', DateTime(2026, 10, 9, 9)),
      Task(id: 'p', title: 'Pendiente de ayer', scheduledDate: DateTime(2026, 10, 14)),
      Task(id: 'f', title: 'Del viernes', scheduledDate: DateTime(2026, 10, 16)),
    ]);
    final weekly = indicators.weekly;
    expect(weekly.completed.map((t) => t.title), ['Lunes', 'Miércoles']);
    expect(weekly.pending.single.title, 'Pendiente de ayer', reason: 'lo de días futuros aún no cuenta');
    expect(weekly.rate, 2 / 3);
    expect(weekly.byDay.keys, [DateTime(2026, 10, 12), DateTime(2026, 10, 14)]);
  });

  test('el mejor día es el de más completadas', () {
    final indicators = _compute([
      _done('a', DateTime(2026, 10, 10, 9)),
      _done('b', DateTime(2026, 10, 10, 11)),
      _done('c', DateTime(2026, 10, 12, 9)),
    ]);
    expect(indicators.bestDay, DateTime(2026, 10, 10));
    expect(indicators.bestDayTasks.map((t) => t.title), ['a', 'b']);
  });

  test('el reparto usa la semana y compara con lo deseado', () {
    final indicators = _compute([
      _done('Mucho trabajo', DateTime(2026, 10, 13, 9), category: 'Trabajo', minutes: 180),
      _done('Un poco de estudio', DateTime(2026, 10, 14, 9), minutes: 60),
    ]);
    expect(indicators.sharesAreWeekly, isTrue);
    final trabajo = indicators.shares.firstWhere((share) => share.name == 'Trabajo');
    expect(trabajo.realPercent, 75);
    expect(trabajo.difference, 50, reason: 'quería el 25 %');
    expect(trabajo.tasks.single.title, 'Mucho trabajo');
    expect(indicators.shares.firstWhere((share) => share.name == 'Ocio y recreación').minutes, 0);
  });

  test('sin tiempo esta semana el reparto mira los últimos 30 días', () {
    final indicators = _compute([_done('Antes', DateTime(2026, 10, 1, 9))]);
    expect(indicators.sharesAreWeekly, isFalse);
    expect(indicators.shares.first.name, 'Estudio');
  });

  test('días y franjas reales salen de cuándo se terminó', () {
    final profile = UserProfile(categories: CategoryRules.defaults(), productivePeriods: {ProductivePeriod.night});
    final indicators = _compute([
      for (var i = 0; i < 3; i++) _done('Mañana $i', DateTime(2026, 10, 13, 9 + i), planned: DateTime(2026, 10, 13, 21)),
      _done('Noche', DateTime(2026, 10, 14, 21)),
    ], profile: profile);
    expect(indicators.busiestWeekday, DateTime.tuesday);
    expect(indicators.realBestPeriod, ProductivePeriod.morning);
    expect(indicators.insideDeclaredRate, 1 / 4);
  });

  group('recomendaciones', () {
    test('compara el reparto de la semana con lo previsto, en puntos', () {
      final indicators = _compute([
        _done('Trabajo', DateTime(2026, 10, 13, 9), category: 'Trabajo', minutes: 180),
        _done('Estudio', DateTime(2026, 10, 14, 9), minutes: 60),
      ]);
      final texts = const InsightEngine().forIndicators(indicators).map((insight) => insight.text);
      expect(texts, contains('Esta semana dedicaste un 50 % más a trabajo de lo que habías previsto.'));
    });

    test('con poco tiempo en la semana no compara', () {
      final indicators = _compute([_done('Poco', DateTime(2026, 10, 13, 9), category: 'Trabajo', minutes: 30)]);
      expect(const InsightEngine().forIndicators(indicators), isEmpty);
    });

    test('sugiere revisar el sueño si se agenda ahí a menudo', () {
      final profile = UserProfile(
        categories: CategoryRules.defaults(),
        history: UserProfileHistory(outOfHoursLog: [
          for (var i = 0; i < 3; i++)
            ActivityRecord(title: 'Tarde $i', at: DateTime(2026, 10, 10 + i), scheduledAt: DateTime(2026, 10, 10 + i, 23, 30), reason: 'sleep'),
        ]),
      );
      final insight = const InsightEngine().forIndicators(_compute(const [], profile: profile)).single;
      expect(insight.text, contains('horario de sueño'));
      expect(insight.evidence, contains('3 en los últimos 30 días'));
    });
  });

  group('registros', () {
    late MemoryStorage storage;
    var clock = DateTime(2026, 10, 19, 8);
    AppController controller() => AppController(
      taskRepository: TaskRepository(storage: storage, clock: () => clock),
      profileRepository: UserProfileRepository(storage: storage),
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
      clock: () => clock,
    );

    setUp(() {
      storage = MemoryStorage();
      clock = DateTime(2026, 10, 19, 8);
    });

    test('eliminar una actividad la recuerda; una nota no', () async {
      final app = controller();
      await app.load();
      await app.addTask(Task(id: null, title: 'Reunión', category: 'Trabajo', scheduledDate: DateTime(2026, 10, 20), scheduledHour: 9, durationMinutes: 30));
      await app.addNote('Idea');
      for (final task in [...app.tasks]) {
        await app.deleteTask(task);
      }
      final record = app.profile.history.deletedLog.single;
      expect(record.title, 'Reunión');
      expect(record.scheduledAt, DateTime(2026, 10, 20, 9));
      expect(record.at, clock);
      app.dispose();
    });

    test('confirmar un horario de sueño se registra y el primer horario se recuerda', () async {
      final app = controller();
      await app.load();
      await app.savePlanningPreferences(app.profile.copyWith(
        categories: CategoryRules.defaults(),
        sleepWindow: const SleepWindow(bedtimeEarliest: 23 * 60, bedtimeLatest: 23 * 60, wakeEarliest: 7 * 60, wakeLatest: 7 * 60),
        onboardingCompletedAt: clock,
      ));
      final draft = Task(
        id: null,
        title: 'Entrega urgente',
        category: 'Estudio',
        importance: 3,
        satisfaction: 3,
        durationMinutes: 30,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 23,
        scheduledMinute: 30,
      );
      final decision = app.planDecisionFor(draft);
      final option = decision.options.firstWhere((option) => option.outsideHours == 'sleep');
      final outcome = await app.applyPlanOption(draft, option);
      expect(outcome.task!.originalScheduledStart, DateTime(2026, 10, 19, 23, 30));
      final record = app.profile.history.outOfHoursLog.single;
      expect(record.reason, 'sleep');
      expect(record.title, 'Entrega urgente');
      expect(decision.options.where((option) => option.kind != PlanOptionKind.requested).every((option) => option.outsideHours == null), isTrue);
      app.dispose();
    });
  });

  test('compares this period with the one before, or says nothing without data', () {
    Task task(DateTime day, {bool done = true}) => Task(id: '$day$done', title: 't', scheduledDate: day, isCompleted: done, completedAt: done ? day : null);
    final now = DateTime(2026, 11, 13, 12); // viernes
    final tasks = [
      for (var i = 9; i <= 12; i++) task(DateTime(2026, 11, i)),
      for (var i = 2; i <= 5; i++) task(DateTime(2026, 11, i), done: i.isEven),
    ];
    expect(compareWithBefore(tasks, now, month: false), 50);
    expect(compareWithBefore(tasks.take(4), now, month: false), isNull);
  });
}
