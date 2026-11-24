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
  bool _offline = false;

  /// Acaba de sincronizar.
  bool _back = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _offline = _failed;
  }

  bool get _failed => widget.state.phase == SyncPhase.offline || (widget.state.phase == SyncPhase.error && widget.state.pending > 0);

  @override
  void didUpdateWidget(OfflineBadge old) {
    super.didUpdateWidget(old);
    if (_failed) {
      _hide?.cancel();
      _offline = true;
      _back = false;
    } else if (_offline && widget.state.phase == SyncPhase.synced) {
      _offline = false;
      _back = true;
      _hide?.cancel();
      _hide = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _back = false);
      });
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  String get _text {
    if (_back) return 'Todo está sincronizado.';
    final pending = widget.state.pending;
    final left = pending == 0 ? 'No hay cambios por subir.' : pending == 1 ? 'Hay 1 cambio por subir.' : 'Hay $pending cambios por subir.';
    if (widget.state.phase == SyncPhase.error) return '$left No pude sincronizar; lo intento otra vez solo.';
    if (widget.state.phase == SyncPhase.syncing) return '$left Sincronizando…';
    return 'Sin conexión. $left Todo está guardado en el teléfono; conéctate para ${pending == 0 ? 'sincronizar' : 'subirlos'}.';
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final shown = _offline || _back;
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
                label: _back ? 'Sincronizado' : 'Sin conexión',
                child: InkResponse(
                  key: const ValueKey('offline-badge'),
                  radius: 20,
                  onTap: () => menu.isOpen ? menu.close() : menu.open(),
                  child: SizedBox.square(
                    dimension: context.px(21),
                    child: AnimatedSwitcher(
                      duration: AppMotion.duration(context, const Duration(milliseconds: 300)),
                      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                      child: Icon(_back ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, key: ValueKey(_back), size: context.px(13), color: Colors.white.withValues(alpha: _back ? 1 : .8)),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
