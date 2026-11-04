// Qué hace: reproduce los sonidos breves de las acciones importantes (completar,
//   confirmar, aceptar, aviso) y permite silenciarlos.
// Usado por: screens/flows.dart, main.dart
// Depende de: paquete audioplayers (Flutter no reproduce audio propio por sí solo),
//   assets/sounds/*.wav
// Notas: si el audio falla la app sigue funcionando. Las pruebas sustituyen
//   [player] para comprobar qué sonaría, sin audio real.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum AppSound {
  complete('sounds/complete.wav'),
  confirm('sounds/confirm.wav'),
  accept('sounds/accept.wav'),
  notice('sounds/notice.wav');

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
