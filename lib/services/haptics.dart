// Qué hace: Respuesta táctil escasa e intencional, que se puede desactivar.
// Usado por: main.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/carrete.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s00_lenguaje_visual/ruedas.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart, pantallas/s01_reposo/reposo.dart,
//   pantallas/s02_escribir/barra.dart, pantallas/s02_escribir/variables.dart,
//   pantallas/s03_planificar/conversacion.dart,
//   pantallas/s03_planificar/por_que.dart, pantallas/s06_marcar/completar.dart,
//   pantallas/s06_marcar/pagina_energia.dart, pantallas/s07_agenda/agenda.dart,
//   pantallas/s07_agenda/detalle.dart, pantallas/s07_agenda/dia.dart,
//   pantallas/s08_listas/listas.dart, pantallas/s09_progreso/logro.dart,
//   pantallas/s09_progreso/partes.dart, pantallas/s09_progreso/racha_del_dia.dart,
//   pantallas/s10_cuenta/bienvenida.dart, pantallas/s10_cuenta/categorias.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/eliminar_cuenta.dart, pantallas/s10_cuenta/tutorial.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Respuesta táctil intencional y escasa.
///
/// Usa el canal de plataforma de Flutter ([HapticFeedback]): funciona en
/// Android e iOS y respeta los ajustes del sistema (en iOS, por ejemplo, no
/// vibra si el usuario desactivó la háptica del sistema). En web y escritorio
/// no hace nada. El usuario puede desactivarla en Perfil; en ese caso
/// [enabled] es `false` y ninguna llamada llega a la plataforma.
class Haptics {
  Haptics._();

  static bool enabled = true;

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> _run(Future<void> Function() effect) async {
    if (!enabled || !_supported) return;
    try {
      await effect();
    } on PlatformException catch (error) {
      debugPrint('Háptica no disponible: $error');
    }
  }

  /// Cambiar de sección o tocar la esfera.
  static Future<void> selection() => _run(HapticFeedback.selectionClick);

  /// Elegir una recomendación o activar un control importante.
  static Future<void> light() => _run(HapticFeedback.lightImpact);

  /// Completar una tarea o confirmar una replanificación.
  static Future<void> success() => _run(HapticFeedback.mediumImpact);
}
