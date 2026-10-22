import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/services/input_interpreter_service.dart';

void main() {
  final interpreter = InputInterpreterService(
    clock: () => DateTime(2026, 9, 29),
  );

  test('interprets a nearby weekday without changing the title', () {
    final task = interpreter.interpret('Ir con Pedro el viernes');

    expect(task.title, 'Ir con Pedro');
    expect(task.scheduledDate, DateTime(2026, 10, 2));
  });

  test('interprets natural Spanish time expressions', () {
    final task = interpreter.interpret(
      'Ir con Pedro el viernes a las 9 de la mañana',
    );

    expect(task.title, 'Ir con Pedro');
    expect(task.scheduledDate, DateTime(2026, 10, 2));
    expect(task.scheduledHour, 9);
    expect(task.scheduledMinute, 0);
  });

  test('does not treat “mañana” in a time expression as a date', () {
    final task = interpreter.interpret('Terminar a las 9 de la mañana');

    expect(task.title, 'Terminar');
    expect(task.scheduledDate, isNull);
    expect(task.scheduledHour, 9);
  });

  test('finds the next date that matches an explicit weekday and day', () {
    final task = interpreter.interpret('Entregar el lunes 15');

    expect(task.title, 'Entregar');
    expect(task.scheduledDate, DateTime(2027, 2, 15));
    expect(task.scheduledDate!.weekday, DateTime.monday);
  });

  test('validates an explicit weekday, day, and month together', () {
    final valid = interpreter.interpret('Revisar el lunes 15 de junio de 2026');
    final invalid = interpreter.interpret(
      'Revisar el martes 15 de junio de 2026',
    );

    expect(valid.scheduledDate, DateTime(2026, 6, 15));
    expect(invalid.scheduledDate, isNull);
  });

  test('accepts explicit 24-hour times', () {
    final task = interpreter.interpret('Llamar a las 21:30');

    expect(task.title, 'Llamar');
    expect(task.scheduledHour, 21);
    expect(task.scheduledMinute, 30);
  });

  test('removes punctuation from abbreviated meridiem', () {
    final task = interpreter.interpret('Reunión el jueves a las 9 p.m.');

    expect(task.title, 'Reunión');
    expect(task.scheduledHour, 21);
  });
}
