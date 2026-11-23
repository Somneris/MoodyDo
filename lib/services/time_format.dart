// Qué hace: Formatea horas en 12 o 24 horas según la preferencia del usuario.
// Usado por: algorithm/agenda_replanner.dart, algorithm/pillar_rules.dart,
//   algorithm/placement_advisor.dart, algorithm/plan_advisor.dart,
//   algorithm/plan_explainer.dart, main.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/ruedas.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart, pantallas/s01_reposo/reposo.dart,
//   pantallas/s02_escribir/barra.dart, pantallas/s02_escribir/campos.dart,
//   pantallas/s02_escribir/variables.dart,
//   pantallas/s03_planificar/conversacion.dart,
//   pantallas/s03_planificar/por_que.dart, pantallas/s06_marcar/energia.dart,
//   pantallas/s06_marcar/pagina_energia.dart, pantallas/s07_agenda/detalle.dart,
//   pantallas/s07_agenda/dia.dart, pantallas/s07_agenda/mes.dart,
//   pantallas/s07_agenda/tarjeta_detalle.dart,
//   pantallas/s08_listas/hoja_lista.dart, pantallas/s08_listas/lista_rapida.dart,
//   pantallas/s08_listas/notas.dart, pantallas/s09_progreso/progreso.dart,
//   pantallas/s09_progreso/racha.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/editores.dart, pantallas/s10_cuenta/preferencias.dart,
//   pantallas/s10_cuenta/rutinas.dart, pantallas/s11_notificaciones/panel.dart,
//   services/notification_service.dart, state/device_preferences.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: Dart puro. Toda hora visible pasa por aquí.
class TimeFormat {
  TimeFormat._();

  static bool use24Hours = true;

  /// `9:30`, `14:30` o `2:30 p. m.` (sin cero inicial, como en el artifact)
  static String parts(int hour, int minute) {
    final mm = minute.toString().padLeft(2, '0');
    if (use24Hours) return '$hour:$mm';
    return '${hour12(hour)}:$mm ${isPm(hour) ? 'p. m.' : 'a. m.'}';
  }

  static String clock(DateTime value) => parts(value.hour, value.minute);

  /// Corta, para resúmenes como «L–V 7–8»: `7`, `12:30`, `7a` o `12:30p`.
  static String compact(int hour, int minute) {
    final h = hour % 24;
    final mm = minute == 0 ? '' : ':${minute.toString().padLeft(2, '0')}';
    if (use24Hours) return '$h$mm';
    return '${hour12(h)}$mm${isPm(h) ? 'p' : 'a'}';
  }

  /// A partir de minutos desde medianoche; 1440 se muestra como fin de día.
  static String clockMinutes(int minutes) {
    final wrapped = minutes % (24 * 60);
    return parts(wrapped ~/ 60, wrapped % 60);
  }

  /// Hora en punto corta, para los ejes: `14:00` o `2 p. m.`
  static String hour(int hour) {
    final wrapped = hour % 24;
    if (use24Hours) return '$wrapped:00';
    return '${hour12(wrapped)} ${isPm(wrapped) ? 'p. m.' : 'a. m.'}';
  }

  static int hour12(int hour) {
    final value = hour % 12;
    return value == 0 ? 12 : value;
  }

  static bool isPm(int hour) => hour >= 12;

  /// Convierte hora de 12 horas y mitad del día a 0–23.
  static int to24(int hour12, {required bool pm}) => (hour12 % 12) + (pm ? 12 : 0);
}
