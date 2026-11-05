// Cubre: la interpretación del texto: fechas, horas, duraciones, rangos y categoría
// sugerida.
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

    const categories = ['Trabajo', 'Estudio', 'Ocio y recreación', 'Deberes personales'];

    test('sugiere una categoría solo cuando hay indicios', () {
      expect(interpreter.suggestCategory('Quiero ir a comer con Esmeralda', categories), 'Ocio y recreación');
      expect(interpreter.suggestCategory('Estudiar programación', categories), 'Estudio');
      expect(interpreter.suggestCategory('Comprar pan', categories), 'Deberes personales');
      expect(interpreter.suggestCategory('Llamar a Pedro', categories), isNull);
      expect(interpreter.suggestCategory('', categories), isNull);
    });

    test('detecta por primera palabra, por palabras del nombre y por tema', () {
      const custom = ['Trabajo', 'Estudio', 'Ocio, recreación y redes'];
      expect(interpreter.suggestCategories('Tra', custom), ['Trabajo']);
      expect(interpreter.suggestCategories('Trabajo de campo', custom), ['Trabajo']);
      expect(interpreter.suggestCategories('Tiempo de ocio', custom), ['Ocio, recreación y redes']);
      expect(interpreter.suggestCategories('Jugar videojuegos un rato', custom), ['Ocio, recreación y redes']);
      expect(interpreter.suggestCategories('Revisar redes', custom), ['Ocio, recreación y redes']);
      expect(interpreter.suggestCategories('Estudiar', custom), ['Estudio'], reason: 'misma raíz');
      expect(interpreter.suggestCategories('RECREACIÓN', custom), ['Ocio, recreación y redes'], reason: 'sin distinguir mayúsculas ni tildes');
      expect(interpreter.suggestCategories('Llamar a Pedro', custom), isEmpty);
    });

    test('ofrece todas las coincidencias', () {
      const custom = ['Trabajo', 'Trabajo social', 'Ocio'];
      expect(interpreter.suggestCategories('Trabajo', custom), ['Trabajo', 'Trabajo social']);
    });

    test('solo sugiere categorías que existen', () {
      expect(interpreter.suggestCategory('Comprar pan', const ['Trabajo', 'Estudio', 'Salud']), isNull);
    });

    test('una nota conserva el texto y quita las muletillas', () {
      expect(interpreter.cleanTitle('Necesito comprar un cuaderno mañana'), 'Comprar un cuaderno mañana');
    });
  });
}
