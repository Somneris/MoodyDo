// Qué hace: Respuesta táctil escasa e intencional, que se puede desactivar.
// Usado por: main.dart, screens/calendar_screen.dart, screens/flows.dart,
//   screens/home_screen.dart, screens/lists_screen.dart,
//   screens/onboarding_screen.dart, screens/shell_screen.dart,
//   screens/tutorial_screen.dart, screens/welcome_screen.dart,
//   widgets/achievement_celebration.dart, widgets/completion_dialog.dart,
//   widgets/daily_check_in.dart, widgets/day_timeline.dart, widgets/input_bar.dart,
//   widgets/plan_conversation.dart, widgets/progress_parts.dart,
//   widgets/session_scaffold.dart, widgets/why_sheet.dart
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
