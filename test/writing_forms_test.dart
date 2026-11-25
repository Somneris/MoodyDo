// Cubre: las formas de escribir el día, la hora, el rango, la duración y la rutina.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/servicios/interprete_de_texto.dart';

void main() {
  // Miércoles 25 de noviembre de 2026, 3 p. m.
  final service = InputInterpreterService(clock: () => DateTime(2026, 11, 25, 15));
  Interpretation read(String text) => service.interpretWithParts(text);
  (int?, int?, int?) time(String text) {
    final t = read(text).task;
    return (t.scheduledHour, t.scheduledMinute, t.durationMinutes);
  }

  test('days', () {
    expect(read('Pagar pasado mañana').task.scheduledDate, DateTime(2026, 11, 27));
    expect(read('Pagar pasado manana').task.scheduledDate, DateTime(2026, 11, 27));
    expect(read('Regar las plantas en 3 días').task.scheduledDate, DateTime(2026, 11, 28));
    expect(read('Regar dentro de dos días').task.title, 'Regar');
  });

  test('ranges are events, with the half of the day that is left', () {
    final today = read('Reunir al equipo hoy de 8 a 9');
    expect(today.isRange, isTrue);
    expect((today.task.scheduledHour, today.task.durationMinutes), (20, 60), reason: 'las 8 de la mañana ya pasaron');
    expect(time('Reunir mañana de 8 a 9'), (8, 0, 60));
    expect(time('Salir hoy de 5 a 6'), (17, 0, 60));
    expect(time('Turno mañana de 7 a 5'), (7, 0, 600));
    expect(time('Clase mañana de 2 pm a 4 pm'), (14, 0, 120));
    expect(time('Clase mañana de 8 a 9 pm'), (20, 0, 60));
    expect(time('Clase mañana de 11 am a 1 pm'), (11, 0, 120));
    expect(time('Turno mañana desde las 7 hasta las 5'), (7, 0, 600));
    expect(time('Cita mañana entre las 8 y las 9'), (8, 0, 60));
    expect(time('Fiesta mañana de 10 pm a 2 am'), (22, 0, 240));
    expect(time('Cenar mañana de 7 a 9 de la noche'), (19, 0, 120));
    expect(read('Leer de 2 y 3 libros').isRange, isFalse);
    final past = read('Salir hoy de 10 a 11 am').task;
    expect(past.scheduledHour, 10, reason: 'ya pasó: la conversación lo dice');
  });

  test('hours and durations', () {
    expect(time('Leer mañana a las 8 y media de la noche'), (20, 30, null));
    expect(time('Leer mañana a las 9 y cuarto'), (9, 15, null));
    expect(time('Almorzar mañana al mediodía'), (12, 0, null));
    expect(time('Leer mañana 30 minutos').$3, 30);
    expect(time('Estudiar hoy durante 2 horas').$3, 120);
    expect(read('Leer mañana 30 minutos').task.title, 'Leer');
  });

  test('deadlines and routines', () {
    expect(read('Entregar el ensayo antes del lunes').task.deadline!.day, 30);
    expect(read('Basura todos los lunes').rule!.weekdays, {1});
    expect(read('Gimnasio cada martes a las 6 pm').rule!.weekdays, {2});
    expect(read('Almorzar de lunes a viernes').rule!.weekdays, {1, 2, 3, 4, 5});
    expect(read('Correr de martes a jueves').rule!.weekdays, {2, 3, 4});
    expect(read('Correr de martes a jueves').task.title, 'Correr');
    expect(read('Turno de viernes a lunes').rule!.weekdays, {5, 6, 7, 1});
    final oil = read('Revisar el aceite los lunes martes miércoles jueves y sábado');
    expect(oil.rule!.weekdays, {1, 2, 3, 4, 6});
    expect(oil.task.title, 'Revisar el aceite');
  });
}
