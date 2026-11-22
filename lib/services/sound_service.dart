// Qué hace: Reproduce los sonidos breves de las acciones importantes y permite
//   silenciarlos.
// Usado por: main.dart, screens/flows.dart, widgets/achievement_celebration.dart
// Depende de: paquete audioplayers
// Notas: Si el audio falla la app sigue funcionando. Las pruebas sustituyen el
//   reproductor.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum AppSound {
  complete('sounds/complete.wav'),
  confirm('sounds/confirm.wav'),
  accept('sounds/accept.wav'),
  notice('sounds/notice.wav'),
  streak('sounds/streak.wav');

  const AppSound(this.asset);

  final String asset;
}

class Sounds {
  Sounds._();

  /// Lo controla la preferencia del usuario.
  static bool enabled = true;

  /// Reproductor actual; las pruebas lo reemplazan.
  static Future<void> Function(AppSound sound) player = _playAsset;

  static AudioPlayer? _audio;

  static Future<void> _playAsset(AppSound sound) async {
    final audio = _audio ??= AudioPlayer()..setPlayerMode(PlayerMode.lowLatency);
    await audio.stop();
    await audio.play(AssetSource(sound.asset), volume: 0.7);
  }

  static Future<void> play(AppSound sound) async {
    if (!enabled) return;
    try {
      await player(sound);
    } catch (error) {
      debugPrint('No se pudo reproducir el sonido: $error');
    }
  }
}
