// Qué hace: Formatea horas en 12 o 24 horas según la preferencia del usuario.
// Usado por: algoritmo/explicar_recomendacion.dart,
//   algoritmo/mover_actividades.dart, algoritmo/recomendar_al_planificar.dart,
//   algoritmo/recomendar_lugar.dart, algoritmo/reglas_por_pilares.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/ruedas_de_hora.dart, comun/componentes/sesion_con_moody.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, estado/preferencias_del_dispositivo.dart,
//   main.dart, pantallas/agenda/componentes/datos_de_actividad.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/agenda/componentes/tarjeta_de_agenda.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart,
//   pantallas/progreso/pantallas/tu_racha.dart,
//   servicios/notificaciones_del_sistema.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: Dart puro. Toda hora visible pasa por aquí.
class TimeFormat {
  TimeFormat._();

  static bool use24Hours = true;

  /// `9:30`, `14:30` o `2:30 p.m.` (sin cero inicial, como en el artifact)
  static String parts(int hour, int minute) {
    final mm = minute.toString().padLeft(2, '0');
    if (use24Hours) return '$hour:$mm';
    return '${hour12(hour)}:$mm ${isPm(hour) ? 'p.m.' : 'a.m.'}';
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

  /// Hora en punto corta, para los ejes: `14:00` o `2 p.m.`
  static String hour(int hour) {
    final wrapped = hour % 24;
    if (use24Hours) return '$wrapped:00';
    return '${hour12(wrapped)} ${isPm(wrapped) ? 'p.m.' : 'a.m.'}';
  }

  static int hour12(int hour) {
    final value = hour % 12;
    return value == 0 ? 12 : value;
  }

  static bool isPm(int hour) => hour >= 12;

  /// Convierte hora de 12 horas y mitad del día a 0–23.
  static int to24(int hour12, {required bool pm}) => (hour12 % 12) + (pm ? 12 : 0);
}
