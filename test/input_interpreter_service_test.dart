// Cubre: la interpretación del texto: fechas, horas, duraciones, rangos y las
// partes del texto que se resaltan.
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

  group('entrada conversacional', () {
    test('quita las muletillas y entiende horas escritas', () {
      final task = interpreter.interpret('Quiero ir a comer con Esmeralda mañana a las ocho de la noche');
      expect(task.title, 'Ir a comer con Esmeralda');
      expect(task.scheduledDate, DateTime(2026, 9, 30));
      expect(task.scheduledHour, 20);
      expect(task.durationMinutes, isNull, reason: 'no se inventa una duración');
    });

    test('entiende duraciones', () {
      final hours = interpreter.interpret('Tengo que estudiar programación durante dos horas');
      expect(hours.title, 'Estudiar programación');
      expect(hours.durationMinutes, 120);
      expect(interpreter.interpret('Leer por 45 minutos').durationMinutes, 45);
      expect(interpreter.interpret('Correr durante una hora y media').durationMinutes, 90);
      expect(interpreter.interpret('Meditar media hora').durationMinutes, 30);
    });

    test('un rango da inicio y duración', () {
      final task = interpreter.interpret('Clase de 8 a 10');
      expect(task.title, 'Clase');
      expect(task.scheduledHour, 8);
      expect(task.durationMinutes, 120);
      final night = interpreter.interpret('Turno de 8 a 10 de la noche');
      expect(night.scheduledHour, 20);
      expect(night.durationMinutes, 120);
    });

    test('la fecha límite no se confunde con el horario', () {
      final task = interpreter.interpret('Quiero terminar el informe antes del viernes');
      expect(task.title, 'Terminar el informe');
      expect(task.scheduledDate, isNull);
      expect(task.deadline, isNotNull);
    });

    group('partes resaltadas', () {
      String textOf(Interpretation result, TextPartKind kind) => result.partOf(kind)!.text;

      test('señala fecha y hora sobre el texto original', () {
        final result = interpreter.interpretWithParts('Estudiar mañana a las 9');
        expect(textOf(result, TextPartKind.date), 'mañana');
        expect(textOf(result, TextPartKind.time), 'a las 9');
        expect(result.task.title, 'Estudiar');
      });

      test('las horas escritas en palabras se señalan como las escribió el usuario', () {
        const text = 'Llamar a mamá hoy a las nueve';
        final result = interpreter.interpretWithParts(text);
        final time = result.partOf(TextPartKind.time)!;
        expect(time.text, 'a las nueve');
        expect(text.substring(time.start, time.end), 'a las nueve');
        expect(textOf(result, TextPartKind.date), 'hoy');
      });

      test('rango, duración y fecha límite', () {
        expect(textOf(interpreter.interpretWithParts('Taller de 8 a 10 el lunes'), TextPartKind.time), 'de 8 a 10');
        expect(textOf(interpreter.interpretWithParts('Leer durante 2 horas'), TextPartKind.duration), contains('2 horas'));
        expect(textOf(interpreter.interpretWithParts('Terminar el informe antes del viernes'), TextPartKind.deadline), 'antes del viernes');
      });

      test('sin expresiones no hay partes', () {
        expect(interpreter.interpretWithParts('Llamar a Pedro').parts, isEmpty);
      });

      test('quitar una parte la borra del texto y desaparece de la interpretación', () {
        const text = 'Estudiar mañana a las 9';
        final date = interpreter.interpretWithParts(text).partOf(TextPartKind.date)!;
        final without = InputInterpreterService.removePart(text, date);
        expect(without, 'Estudiar a las 9');
        final again = interpreter.interpretWithParts(without);
        expect(again.partOf(TextPartKind.date), isNull);
        expect(again.task.scheduledDate, isNull);
        expect(again.partOf(TextPartKind.time), isNotNull);
      });
    });

    test('una nota conserva el texto y quita las muletillas', () {
      expect(interpreter.cleanTitle('Necesito comprar un cuaderno mañana'), 'Comprar un cuaderno mañana');
    });
  });

  group('hora ambigua de hoy', () {
    InputInterpreterService at(int hour) => InputInterpreterService(clock: () => DateTime(2026, 9, 29, hour));

    test('«hoy a las 9» escrito por la tarde es a las 9 de la noche', () {
      final task = at(14).interpret('Llamar a mamá hoy a las 9');
      expect(task.scheduledHour, 21);
      expect(task.scheduledDate, DateTime(2026, 9, 29));
    });

    test('por la mañana se mantiene la hora de la mañana', () {
      expect(at(7).interpret('Llamar a mamá hoy a las 9').scheduledHour, 9);
    });

    test('si se dice «de la mañana», se respeta aunque ya haya pasado', () {
      expect(at(14).interpret('Llamar a mamá hoy a las 9 de la mañana').scheduledHour, 9);
    });

    test('otro día no cambia', () {
      expect(at(14).interpret('Llamar a mamá mañana a las 9').scheduledHour, 9);
    });

    test('a bare hour from 1 to 5 is in the afternoon, on any day', () {
      final event = at(10).interpret('Reunión el viernes de 3 a 4');
      expect(event.scheduledHour, 15);
      expect(event.durationMinutes, 60);
      expect(at(8).interpret('Llamar mañana a las 5').scheduledHour, 17);
      expect(at(8).interpret('Correr mañana a las 6').scheduledHour, 6, reason: 'las 6 de la mañana es común');
      expect(at(8).interpret('Dormir mañana a las 3 de la mañana').scheduledHour, 3);
    });
  });
}
