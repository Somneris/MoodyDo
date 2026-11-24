// Qué hace: Respuesta táctil escasa e intencional, que se puede desactivar.
// Usado por: comun/componentes/boton_con_relieve.dart,
//   comun/componentes/calendario.dart, comun/componentes/carrete_deslizable.dart,
//   comun/componentes/ruedas_de_hora.dart, comun/componentes/sesion_con_moody.dart,
//   comun/navegacion/flujos.dart, main.dart,
//   pantallas/agenda/componentes/controles_de_agenda.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/crear/componentes/opciones_y_circulos.dart,
//   pantallas/crear/componentes/selector_de_tipo.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/moody/componentes/avisos.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/aviso_de_logro.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart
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
