// Qué hace: 13 · Confirmar el correo al crear la cuenta: se toca el enlace y la app
//   sigue sola.
// Usado por: pantallas/entrada/pantallas/puerta_de_entrada.dart
// Depende de: comun/componentes/aviso_breve.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/esfera_moody.dart,
//   comun/diseno/escala.dart, comun/diseno/luz_de_fondo.dart,
//   comun/diseno/tema.dart, estado/controlador_de_sesion.dart,
//   sincronizacion/contrato_de_la_nube.dart, paquete provider
// Notas: Las cuentas de Google no pasan por aquí.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../comun/componentes/aviso_breve.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/tema.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../sincronizacion/contrato_de_la_nube.dart';

/// Al crear la cuenta: se toca el enlace del correo y la app sigue sola.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> with WidgetsBindingObserver {
  Timer? _poll;
  bool _busy = false;
  bool _checking = false;

  /// Segundos para poder reenviar.
  int _wait = 30;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _check());
    _countdown();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  // Al volver del correo se revisa enseguida.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  void _countdown() {
    _wait = 30;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  Future<void> _check({bool asked = false}) async {
    if (_checking) return;
    _checking = true;
    if (asked) setState(() => _busy = true);
    try {
      final done = await context.read<SessionController>().checkVerified();
      if (!done && asked && mounted) showBriefNotice(context, 'Todavía no está confirmado. Abre el correo y toca el enlace.', error: true);
    } on IdentityException catch (error) {
      if (asked && mounted) showBriefNotice(context, error.message, error: true);
    } catch (_) {
      if (asked && mounted) showBriefNotice(context, 'No pude revisarlo. Inténtalo otra vez.', error: true);
    } finally {
      _checking = false;
      if (asked && mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await context.read<SessionController>().resendVerification();
      if (!mounted) return;
      showBriefNotice(context, 'Te lo envié otra vez.');
      _countdown();
    } on IdentityException catch (error) {
      if (mounted) showBriefNotice(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final moody = context.moody;
    return Scaffold(
      key: const ValueKey('verify-email'),
      backgroundColor: moody.background,
      body: LightStage(
        tone: StageTone.blue,
        band: 1,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: context.pad(22, 10, 22, 10),
                        child: Column(
                          children: [
                            MoodyOrb(mood: OrbMood.ask, size: context.px(100), onBand: !moody.isDark),
                            SizedBox(height: context.px(14)),
                            Text('Confirma tu correo', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), fontWeight: FontWeight.w800)),
                            SizedBox(height: context.px(6)),
                            Text(
                              'Te envié un enlace a ${session.email ?? 'tu correo'}. Tócalo y vuelve aquí: sigo automáticamente. Si no lo ves, revisa el correo no deseado.',
                              textAlign: TextAlign.center,
                              style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .88), fontSize: context.px(11.5)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: context.pad(13, 0, 13, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MoodyButton(key: const ValueKey('verify-check'), label: 'Ya lo confirmé', loading: _busy, onPressed: () => _check(asked: true)),
                        SizedBox(height: context.px(7)),
                        MoodyButton.secondary(key: const ValueKey('verify-resend'), label: _wait > 0 ? 'Enviar otra vez ($_wait s)' : 'Enviar otra vez', onPressed: _wait > 0 ? null : _resend),
                        MoodyButton.link(key: const ValueKey('verify-cancel'), label: 'Usar otro correo', onPressed: _busy ? null : session.cancelVerification),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
