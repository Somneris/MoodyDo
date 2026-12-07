// Qué hace: La opción que la persona eligió al planificar: a qué hora (o solo qué
//   día) se guarda una actividad y por qué.
// Usado por: comun/navegacion/flujos.dart, estado/controlador_de_la_app.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart
// Depende de: algoritmo/espacios_libres.dart
// Notas: Solo datos. Quien decide la opción es la conversación con Moody.
import 'espacios_libres.dart';

enum PlanOptionKind {
  /// El horario pedido por el usuario.
  requested,

  /// Recomendado por el algoritmo.
  recommended,

  /// Guardar en su fecha, sin hora.
  dateOnly,
}

class PlanOption {
  const PlanOption({required this.kind, required this.label, required this.reason, this.slot, this.date, this.outsideHours});

  final PlanOptionKind kind;
  final String label;

  /// Resumen breve de por qué conviene este horario.
  final String reason;

  /// Horario resultante; `null` en [PlanOptionKind.dateOnly].
  final AvailableSlot? slot;
  final DateTime? date;

  /// `sleep` o `routine` si el usuario la quiere en su horario de sueño o dentro
  /// de una rutina. Se permite, pero el algoritmo nunca lo propone.
  final String? outsideHours;
}
