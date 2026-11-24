// Cubre: las rutinas: cuándo se repiten, qué entiende el texto y los choques.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/choques_de_rutinas.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/rutina.dart';
import 'package:moodydo/servicios/interprete_de_texto.dart';

void main() {
  final now = DateTime(2026, 11, 23, 10); // lunes
  final today = DateTime(2026, 11, 23);
  Interpretation read(String text) => InputInterpreterService(clock: () => now).interpretWithParts(text);

  Routine routine(String id, RoutineRule rule, {int hour = 18, int minutes = 60}) => Routine(
    id: id,
    template: Task(id: null, title: id, scheduledDate: today, scheduledHour: hour, durationMinutes: minutes, category: 'Estudio'),
    rule: rule,
    from: today,
  );

  group('lo que entiende', () {
    test('días de la semana', () {
      expect(read('Comer cada martes').rule!.weekdays, {2});
      expect(read('Gimnasio todos los lunes, miércoles y viernes a las 18:00').rule!.weekdays, {1, 3, 5});
      expect(read('Bañarme los martes a las 10').rule!.weekdays, {2});
      expect(read('Leer cada sábado').rule!.weekdays, {6});
      expect(read('Correr los domingos').rule!.weekdays, {7});
      expect(read('Trabajar entre semana').rule!.weekdays, {1, 2, 3, 4, 5});
      expect(read('Meditar cada día').rule!.weekdays, hasLength(7));
    });

    test('días del mes, solo con cada o todos los', () {
      expect(read('Pagar arriendo cada 15').rule!.monthDays, {15});
      expect(read('Pagar todos los 5 y 20').rule!.monthDays, {5, 20});
      expect(read('Comprar los 15 tenis').rule, isNull);
      expect(read('Regar cada 15 días').rule, isNull, reason: 'no es el día 15');
      expect(read('Tomar agua cada 2 horas').rule, isNull);
    });

    test('la hora se toma tal cual y el título queda limpio', () {
      final task = read('Gimnasio cada martes a las 9').task;
      expect(task.title, 'Gimnasio');
      expect(task.scheduledHour, 9, reason: 'no es hoy: no pasa a las 21');
      expect(read('Gimnasio el martes').rule, isNull, reason: 'un solo día');
    });

    test('un día suelto y una rutina se distinguen', () {
      final both = read('Correr cada martes mañana');
      expect(both.rule!.weekdays, {2});
      expect(both.partOf(TextPartKind.date)!.text, 'mañana');
    });
  });

  group('cuándo se repite', () {
    test('por semana, un mes; por día del mes, tres', () {
      expect(routine('a', RoutineRule(weekdays: const [2])).daysFrom(today), hasLength(4));
      expect(routine('b', RoutineRule(monthDays: const [15])).daysFrom(today), hasLength(3));
    });

    test('el 31 cae en el último día de los meses cortos', () {
      expect(RoutineRule(monthDays: const [31]).occursOn(DateTime(2026, 11, 30)), isTrue);
      expect(RoutineRule(monthDays: const [31]).occursOn(DateTime(2026, 12, 30)), isFalse);
    });

    test('se guarda y se lee igual', () {
      final original = routine('a', RoutineRule(weekdays: const [2], monthDays: const [15])).copyWith(skipped: {'2026-11-24'});
      final copy = Routine.fromJson(original.toJson())!;
      expect(copy.rule, original.rule);
      expect(copy.skipped, original.skipped);
      expect(copy.occursOn(DateTime(2026, 11, 24)), isFalse, reason: 'se quitó ese día');
    });
  });

  group('choques', () {
    final clase = routine('Clase', RoutineRule(weekdays: const [2]));
    RoutineClashes clashes(List<Routine> routines, [List<Task> tasks = const []]) => RoutineClashes(routines: routines, tasks: tasks, now: now);

    test('siempre, o solo algunos días', () {
      final always = clashes([clase]).withRoutines(routine('Gym', RoutineRule(weekdays: const [2]))).single;
      expect(always.always, isTrue);
      expect(always.when, 'cada martes');
      final partial = clashes([clase]).withRoutines(routine('Gym', RoutineRule(weekdays: const [2, 4]))).single;
      expect(partial.partial, isTrue);
      expect(partial.when, 'cada martes');
      expect(clashes([clase]).withRoutines(routine('Gym', RoutineRule(weekdays: const [4]))), isEmpty);
    });

    test('por día del mes se cuentan las veces', () {
      final found = clashes([routine('Diario', RoutineRule(weekdays: const [1, 2, 3, 4, 5, 6, 7]))]).withRoutines(routine('Pago', RoutineRule(monthDays: const [15]))).single;
      expect(found.when, '3 veces en 3 meses');
    });

    test('la hora propuesta está libre todos sus días', () {
      final gym = routine('Gym', RoutineRule(weekdays: const [2]));
      final loose = Task(id: 'x', title: 'Cita', scheduledDate: DateTime(2026, 12, 1), scheduledHour: 17, durationMinutes: 60);
      final checker = clashes([clase], [loose]);
      expect(checker.freeMinute(gym, wake: 7 * 60, bed: 23 * 60), 19 * 60, reason: 'a las 17 hay una cita un martes');
      expect(checker.withTasks(gym.at(17 * 60)).single.id, 'x');
    });

    test('sin hora común no inventa una', () {
      final full = routine('Todo', RoutineRule(weekdays: const [2]), hour: 7, minutes: 16 * 60);
      expect(clashes([full]).freeMinute(routine('Gym', RoutineRule(weekdays: const [2])), wake: 7 * 60, bed: 23 * 60), isNull);
    });
  });
}
