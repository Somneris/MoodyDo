// Qué hace: 0 · El mensaje corto de lo que acaba de pasar: lo dice el menú por un
//   momento; los errores, una línea fina arriba.
// Usado por: comun/componentes/menu_inferior.dart, comun/navegacion/flujos.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/tema.dart
import 'dart:async';

import 'package:flutter/material.dart';

import '../diseno/escala.dart';
import '../diseno/tema.dart';

/// Un mensaje corto de lo que acaba de pasar.
class BriefNotice {
  BriefNotice(this.text, {this.error = false});

  final String text;
  final bool error;

  Duration get duration => Duration(milliseconds: error ? 3600 : 1900);
}

/// Lo que muestra el menú de abajo por un momento, en el lugar de sus iconos.
final menuNotice = ValueNotifier<BriefNotice?>(null);

/// Cuántos menús pueden mostrarlo (0: la pantalla no tiene menú).
int menuNoticeHosts = 0;

OverlayEntry? _entry;

/// Dice en pocas palabras lo que pasó. Lo bueno lo dice el menú; los errores, o
/// si el menú no está a la vista, una línea fina arriba que no tapa los toques.
void showBriefNotice(BuildContext context, String text, {bool error = false}) {
  final notice = BriefNotice(text, error: error);
  final root = Navigator.maybeOf(context, rootNavigator: true);
  final covered = root?.canPop() ?? false;
  final keyboard = View.maybeOf(context)?.viewInsets.bottom ?? 0;
  if (!error && menuNoticeHosts > 0 && !covered && keyboard == 0) {
    menuNotice.value = notice;
    return;
  }
  final overlay = root?.overlay;
  if (overlay == null) return;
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
    final color = widget.notice.error ? const Color(0xFFB9590A) : const Color(0xFF12805A);
    final duration = AppMotion.duration(context, const Duration(milliseconds: 280));
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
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
                  margin: context.pad(24, 4, 24, 0),
                  padding: context.pad(12, 6, 12, 6),
                  decoration: BoxDecoration(color: color.withValues(alpha: .96), borderRadius: BorderRadius.circular(context.px(14))),
                  child: Text(
                    widget.notice.text,
                    textAlign: TextAlign.center,
                    style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(10), decoration: TextDecoration.none),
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
