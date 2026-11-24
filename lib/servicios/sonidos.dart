// Qué hace: 12 · Sonidos: complete al tocar Completar o «Sí, la hice»; confirm al
//   guardar con tu hora; accept al guardar la recomendación de Moody; notice cuando
//   Moody pregunta por poca energía; streak con un logro o la racha.
// Usado por: comun/componentes/aviso_breve.dart,
//   comun/componentes/sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   main.dart, pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/progreso/componentes/aviso_de_logro.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart
// Depende de: paquete audioplayers
// Notas: Se apagan en Cuenta y ajustes › Sonidos.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum AppSound {
  complete('sounds/complete.wav'),
  confirm('sounds/confirm.wav'),
  accept('sounds/accept.wav'),
  notice('sounds/notice.wav'),
  streak('sounds/streak.wav'),

  /// Una burbuja: tocar «Completar».
  pop('sounds/pop.wav'),

  /// Reabrir algo cerrado.
  reopen('sounds/reopen.wav'),

  /// La energía sube (al descansar), con el número.
  energyUp('sounds/energy_up.wav');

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

  /// Los de la energía van aparte: no cortan al de completar.
  static AudioPlayer? _energy;

  static Future<void> _playAsset(AppSound sound) async {
    final energy = sound == AppSound.energyUp;
    final audio = energy ? (_energy ??= AudioPlayer()..setPlayerMode(PlayerMode.lowLatency)) : (_audio ??= AudioPlayer()..setPlayerMode(PlayerMode.lowLatency));
    await audio.stop();
    await audio.play(AssetSource(sound.asset), volume: 0.7);
  }

  static DateTime? _last;

  /// El de «listo» de un aviso, si no acaba de sonar otro por lo mismo.
  static Future<void> playDone() async {
    final last = _last;
    if (last != null && DateTime.now().difference(last).inMilliseconds.abs() < 900) return;
    await play(AppSound.confirm);
  }

  static Future<void> play(AppSound sound) async {
    if (!enabled) return;
    _last = DateTime.now();
    try {
      await player(sound);
    } catch (error) {
      debugPrint('No se pudo reproducir el sonido: $error');
    }
  }
}
