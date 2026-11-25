// Qué hace: El icono de sin conexión junto a las notificaciones: cuánto falta por
//   subir y cuándo ya se sincronizó.
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, sincronizacion/sincronizar.dart
// Notas: Desaparece al sincronizar.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../sincronizacion/sincronizar.dart';
import '../diseno/escala.dart';
import '../diseno/superficies.dart';
import '../diseno/tema.dart';

/// Un icono pequeño cuando no hay conexión. Al tocarlo dice cuánto falta por
/// subir. Al sincronizar lo muestra un momento y desaparece.
class OfflineBadge extends StatefulWidget {
  const OfflineBadge({super.key, required this.state});

  final SyncState state;

  @override
  State<OfflineBadge> createState() => _OfflineBadgeState();
}

class _OfflineBadgeState extends State<OfflineBadge> {
  /// Lo que se ve: nada, sin conexión, subiendo o listo.
  _Cloud _shown = _Cloud.none;
  Timer? _wait;
  Timer? _hide;

  _Cloud get _now => switch (widget.state.phase) {
    SyncPhase.offline => _Cloud.offline,
    SyncPhase.error when widget.state.pending > 0 => _Cloud.offline,
    SyncPhase.idle || SyncPhase.syncing => _Cloud.syncing,
    SyncPhase.synced when widget.state.pending > 0 => _Cloud.syncing,
    _ => _Cloud.none,
  };

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(OfflineBadge old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    final now = _now;
    if (now == _Cloud.offline) {
      _wait?.cancel();
      _hide?.cancel();
      _shown = _Cloud.offline;
    } else if (now == _Cloud.syncing) {
      _hide?.cancel();
      // Lo que sube enseguida no se anuncia.
      if (_shown == _Cloud.none || _shown == _Cloud.done) {
        _wait ??= Timer(const Duration(milliseconds: 900), () {
          _wait = null;
          if (mounted && _now == _Cloud.syncing) setState(() => _shown = _Cloud.syncing);
        });
      } else {
        _shown = _Cloud.syncing;
      }
    } else {
      _wait?.cancel();
      _wait = null;
      if (_shown == _Cloud.offline || _shown == _Cloud.syncing) {
        _shown = _Cloud.done;
        _hide?.cancel();
        _hide = Timer(const Duration(milliseconds: 2600), () {
          if (mounted) setState(() => _shown = _Cloud.none);
        });
      }
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  bool get _back => _shown == _Cloud.done;

  String get _text {
    if (_back) return 'Todo está sincronizado.';
    final pending = widget.state.pending;
    final left = pending == 0 ? 'No hay cambios por subir.' : pending == 1 ? 'Hay 1 cambio por subir.' : 'Hay $pending cambios por subir.';
    if (widget.state.phase == SyncPhase.error) return '$left No pude sincronizar; lo intento otra vez solo.';
    if (_shown == _Cloud.syncing) return pending == 0 ? 'Sincronizando…' : 'Subiendo tus cambios: $left';
    return 'Sin conexión. $left Todo está guardado en el teléfono; conéctate para ${pending == 0 ? 'sincronizar' : 'subirlos'}.';
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final shown = _shown != _Cloud.none;
    return AnimatedSize(
      duration: AppMotion.duration(context, const Duration(milliseconds: 280)),
      curve: Curves.easeOutCubic,
      child: !shown
          ? const SizedBox.shrink()
          : MenuAnchor(
              alignmentOffset: Offset(-context.px(90), context.px(4)),
              style: MenuStyle(
                backgroundColor: WidgetStatePropertyAll(MoodySurface.raised(context)),
                surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
                shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.px(14)))),
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
              ),
              menuChildren: [
                Container(
                  key: const ValueKey('offline-info'),
                  width: context.px(170),
                  padding: context.pad(12, 10, 12, 10),
                  child: Text(_text, style: AppText.body.copyWith(color: moody.textPrimary, fontSize: context.px(10.5), height: 1.35)),
                ),
              ],
              builder: (context, menu, _) => Semantics(
                button: true,
                label: switch (_shown) { _Cloud.done => 'Sincronizado', _Cloud.syncing => 'Sincronizando', _ => 'Sin conexión' },
                child: InkResponse(
                  key: const ValueKey('offline-badge'),
                  radius: 20,
                  onTap: () => menu.isOpen ? menu.close() : menu.open(),
                  child: SizedBox.square(
                    dimension: context.px(21),
                    child: AnimatedSwitcher(
                      duration: AppMotion.duration(context, const Duration(milliseconds: 300)),
                      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                      child: Icon(switch (_shown) { _Cloud.done => Icons.cloud_done_rounded, _Cloud.syncing => Icons.cloud_upload_rounded, _ => Icons.cloud_off_rounded }, key: ValueKey(_shown), size: context.px(13), color: Colors.white.withValues(alpha: _back ? 1 : .8)),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

enum _Cloud { none, offline, syncing, done }
