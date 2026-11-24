// Qué hace: 0 · El mensaje corto de lo que acaba de pasar: lo dice el menú por un
//   momento; los errores, una línea fina arriba.
// Usado por: comun/navegacion/flujos.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/confirmar_correo.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart,
//   servicios/sonidos.dart
import '../../servicios/sonidos.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../diseno/escala.dart';
import '../diseno/tema.dart';

/// Un mensaje corto de lo que acaba de pasar.
class BriefNotice {
  BriefNotice(this.text, {this.error = false});

  final String text;
  final bool error;

  Duration get duration => Duration(milliseconds: error ? 3600 : 2400);
}

OverlayEntry? _entry;

/// Dice en pocas palabras lo que pasó, arriba, donde se ve y sin tapar toques.
void showBriefNotice(BuildContext context, String text, {bool error = false}) {
  final notice = BriefNotice(text, error: error);
  final root = Navigator.maybeOf(context, rootNavigator: true);
  final overlay = root?.overlay;
  if (overlay == null) return;
  if (!error) unawaited(Sounds.playDone());
  if (_entry?.mounted ?? false) _entry!.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TopNotice(
      notice: notice,
      onDone: () {
        if (entry.mounted) entry.remove();
        if (_entry == entry) _entry = null;
      },
    ),
  );
  _entry = entry;
  overlay.insert(entry);
}

class _TopNotice extends StatefulWidget {
  const _TopNotice({required this.notice, required this.onDone});

  final BriefNotice notice;
  final VoidCallback onDone;

  @override
  State<_TopNotice> createState() => _TopNoticeState();
}

class _TopNoticeState extends State<_TopNotice> {
  bool _shown = false;
  Timer? _hide;
  Timer? _remove;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shown = true);
    });
    _hide = Timer(widget.notice.duration, () {
      if (mounted) setState(() => _shown = false);
    });
    _remove = Timer(widget.notice.duration + const Duration(milliseconds: 320), widget.onDone);
  }

  @override
  void dispose() {
    _hide?.cancel();
    _remove?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.notice.error ? const Color(0xFFFF7F1F) : const Color(0xFF0F9D68);
    final duration = AppMotion.duration(context, const Duration(milliseconds: 280));
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: Material(
        type: MaterialType.transparency,
        child: IgnorePointer(
        child: SafeArea(
          child: AnimatedSlide(
            duration: duration,
            curve: Curves.easeOutCubic,
            offset: Offset(0, _shown ? 0 : -1.2),
            child: AnimatedOpacity(
              duration: duration,
              opacity: _shown ? 1 : 0,
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  key: const ValueKey('brief-notice'),
                  margin: context.pad(20, 6, 20, 0),
                  padding: context.pad(13, 9, 15, 9),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(context.px(16)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: context.px(16), offset: Offset(0, context.px(4)))],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.notice.error ? Icons.error_rounded : Icons.check_circle_rounded, color: Colors.white, size: context.px(15)),
                      SizedBox(width: context.px(7)),
                      Flexible(
                        child: Text(
                          widget.notice.text,
                          style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(11), decoration: TextDecoration.none),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}
