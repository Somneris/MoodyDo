// Cubre: las explicaciones de cada horario (hechos con datos reales de la
// agenda, la energía, el historial y la carga), la comparación con la mejor
// opción y la búsqueda alrededor de un día elegido en el calendario.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/espacios_libres.dart';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:moodydo/algoritmo/recomendar_al_planificar.dart';
import 'package:moodydo/algoritmo/explicar_recomendacion.dart';
import 'package:moodydo/algoritmo/nota_de_un_horario.dart';
import 'package:moodydo/modelos/categoria.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';

void main() {
  // Lunes 9 de noviembre de 2026, 07:00.
  final now = DateTime(2026, 11, 9, 7);
  const explainer = PlanExplainer();
  final scorer = SlotScorer();
  final advisor = PlanAdvisor();

  UserProfile profileWith({List<CategoryStats> stats = const [], Set<ProductivePeriod> periods = const {}}) => UserProfile(
    categories: CategoryRules.defaults(),
    usualAvailability: [
      WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: 7 * 60, endMinuteOfDay: 22 * 60),
    ],
    productivePeriods: periods,
    history: UserProfileHistory(categoryStats: stats),
  );

  Task task(String title, {int? hour, int day = 9, int minutes = 60, int importance = 2, int satisfaction = 3, int? complexity, DateTime? deadline}) => Task(
    id: title,
    title: title,
    category: 'Estudio',
    importance: importance,
    satisfaction: satisfaction,
    complexity: complexity,
    durationMinutes: minutes,
    deadline: deadline,
    scheduledDate: hour == null ? null : DateTime(2026, 11, day),
    scheduledHour: hour,
    scheduledMinute: hour == null ? null : 0,
  );

  SlotExplanation explain(Task draft, DateTime start, List<Task> agenda, {UserProfile? profile, DateTime? requested}) {
    final using = profile ?? profileWith();
    final slot = AvailableSlot(start: start, end: start.add(Duration(minutes: draft.durationMinutes!)));
    final breakdown = scorer.score(task: draft, slot: slot, profile: using, agenda: agenda, now: now);
    return explainer.explain(task: draft, slot: slot, breakdown: breakdown, agenda: agenda, profile: using, now: now, requested: requested);
  }

  Iterable<String> texts(SlotExplanation explanation) => explanation.facts.map((fact) => fact.text);

  test('names what is right before and after, with its real time', () {
    final parcial = task('Parcial', hour: 8, minutes: 120, complexity: 5);
    final informe = task('Informe', hour: 12, complexity: 2);
    final result = explain(task('Repaso'), DateTime(2026, 11, 9, 10), [parcial, informe]);
    expect(texts(result), contains(contains('Antes tienes «Parcial» (8:00–10:00), que es exigente')));
    expect(texts(result), contains(contains('Después tienes «Informe» a las 12:00')));
    expect(result.before?.title, 'Parcial');
    expect(result.after?.title, 'Informe');
  });

  test('an important task before something demanding is explained as doing the important thing first', () {
    final dificil = task('Turno', hour: 11, complexity: 5);
    final result = explain(task('Entrega', importance: 3), DateTime(2026, 11, 9, 9), [dificil]);
    final fact = result.facts.firstWhere((f) => f.kind == FactKind.importantFirst);
    expect(fact.tone, FactTone.positive);
    expect(fact.text, contains('lo importante queda hecho primero'));
    expect(result.tellsOrder, isTrue);
  });

  test('history by period uses the real counts of the category', () {
    final stats = CategoryStats(category: 'Estudio', completedByPeriod: const {'night': 1}, missedByPeriod: const {'night': 4});
    final result = explain(task('Leer'), DateTime(2026, 11, 9, 20), const [], profile: profileWith(stats: [stats]));
    final fact = result.facts.firstWhere((f) => f.kind == FactKind.history);
    expect(fact.tone, FactTone.negative);
    expect(fact.text, 'En esta franja solo completaste 1 de 5 tareas de Estudio.');
  });

  test('with less than three samples in the period it says nothing about history', () {
    final stats = CategoryStats(category: 'Estudio', completedByPeriod: const {'night': 1}, missedByPeriod: const {'night': 1});
    final result = explain(task('Leer'), DateTime(2026, 11, 9, 20), const [], profile: profileWith(stats: [stats]));
    expect(result.facts.where((f) => f.kind == FactKind.history), isEmpty);
  });

  test('a busy next day is a reason to do it today', () {
    final tomorrow = [for (var h = 8; h < 13; h++) task('Mañana $h', hour: h, day: 10)];
    final result = explain(task('Adelantar'), DateTime(2026, 11, 9, 15), tomorrow);
    final fact = result.facts.firstWhere((f) => f.kind == FactKind.tomorrow);
    expect(fact.text, contains('5 actividades'));
    expect(result.tomorrowCount, 5);
  });

  test('the productive period and the requested hour are stated', () {
    final result = explain(
      task('Estudiar'),
      DateTime(2026, 11, 9, 9),
      const [],
      profile: profileWith(periods: {ProductivePeriod.morning}),
      requested: DateTime(2026, 11, 9, 9),
    );
    expect(texts(result), contains('Es la hora que me dijiste.'));
    expect(texts(result), contains(contains('franjas productivas')));
    expect(result.summary, isNotEmpty);
  });

  test('a clearly worse option says why, with data', () {
    final heavy = [for (var h = 8; h < 13; h++) task('Ocupado $h', hour: h, complexity: 5)];
    final good = explain(task('Leer'), DateTime(2026, 11, 10, 15), heavy);
    final bad = explain(task('Leer'), DateTime(2026, 11, 9, 13), heavy);
    final reasons = explainer.compare(bad, good);
    if (good.score - bad.score >= PlanExplainer.noticeableGap) {
      expect(reasons.first, contains('puntos'));
      expect(reasons.length, greaterThan(1));
    } else {
      expect(reasons, isEmpty);
    }
  });

  test('every option of the advisor carries its explanation and the best is identified', () {
    final decision = advisor.evaluate(draft: task('Repasar'), agenda: const [], profile: profileWith(), now: now);
    final timed = decision.options.where((option) => option.slot != null).toList();
    expect(timed, isNotEmpty);
    for (final option in timed) {
      expect(option.explanation, isNotNull);
      expect(option.reason, isNot(startsWith('Conveniente por')));
    }
    expect(decision.best, isNotNull);
  });

  group('alrededor de un día', () {
    test('a loaded day is described and a neighbour day can be proposed', () {
      final busy = [for (var h = 7; h < 22; h += 2) task('Clase $h', hour: h, day: 11, minutes: 110, complexity: 4)];
      final decision = advisor.evaluateAround(draft: task('Proyecto'), day: DateTime(2026, 11, 11), agenda: busy, profile: profileWith(), now: now);
      expect(decision.message, contains('El miércoles 11 tienes'));
      expect(decision.options, isNotEmpty);
      expect(decision.options.length, lessThanOrEqualTo(3));
      final days = decision.options.map((option) => option.slot!.start.day).toSet();
      expect(days.difference({10, 11, 12}), isEmpty, reason: 'solo el día elegido y los de al lado');
      expect(decision.options.every((option) => option.explanation != null), isTrue);
    });

    test('a free day keeps at least one option on that day', () {
      final decision = advisor.evaluateAround(draft: task('Proyecto'), day: DateTime(2026, 11, 12), agenda: const [], profile: profileWith(), now: now);
      expect(decision.message, contains('lo tienes libre'));
      expect(decision.options.any((option) => option.slot!.start.day == 12), isTrue);
    });

    test('the day before is not offered when it already passed', () {
      final decision = advisor.evaluateAround(draft: task('Proyecto'), day: DateTime(2026, 11, 9), agenda: const [], profile: profileWith(), now: now);
      expect(decision.options.every((option) => option.slot!.start.day >= 9), isTrue);
    });
  });
}
