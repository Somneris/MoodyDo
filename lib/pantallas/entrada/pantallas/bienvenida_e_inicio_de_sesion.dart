// Qué hace: 13 · Entrada: bienvenida (E0); crear cuenta, iniciar sesión y
//   restablecer la contraseña a pantalla completa (E1–E3b), con cada error junto a
//   su campo.
// Usado por: pantallas/cuenta/componentes/estado_de_sincronizacion.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart
// Depende de: comun/componentes/boton_con_relieve.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/hojas_y_ventanas.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, estado/controlador_de_sesion.dart,
//   servicios/vibracion.dart, sincronizacion/contrato_de_la_nube.dart, paquete
//   provider
// Notas: La contraseña nunca se guarda: va directo a Firebase.
import '../../../comun/componentes/hojas_y_ventanas.dart';
import 'dart:math' as math;
import '../../../comun/componentes/boton_con_relieve.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../servicios/vibracion.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../sincronizacion/contrato_de_la_nube.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// E0 · Bienvenida: qué hace Moody en una frase, la esfera grande y tres
/// salidas, de la más común a la menos.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final moody = context.moody;
    return Scaffold(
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
                    child: SingleChildScrollView(
                      padding: context.pad(22, 40, 22, 10),
                      child: Column(
                        children: [
                          MoodyOrb(mood: OrbMood.rest, size: context.px(110), onBand: !moody.isDark),
                          SizedBox(height: context.px(16)),
                          Text('Hola, soy Moody', textAlign: TextAlign.center, style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), fontWeight: FontWeight.w800)),
                          SizedBox(height: context.px(6)),
                          Text(
                            'Te digo dónde poner cada cosa de tu día. Tú decides la hora.',
                            textAlign: TextAlign.center,
                            style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .88), fontSize: context.px(12)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: context.pad(13, 0, 13, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MoodyButton(key: const ValueKey('welcome-register'), label: 'Crear cuenta', onPressed: () => openAuth(context, AuthMode.register)),
                        SizedBox(height: context.px(7)),
                        MoodyButton.secondary(key: const ValueKey('welcome-sign-in'), label: 'Ya tengo cuenta', onPressed: () => openAuth(context, AuthMode.signIn)),
                        MoodyButton.link(
                          key: const ValueKey('welcome-guest'),
                          label: 'Probar sin cuenta',
                          onPressed: () {
                            Haptics.selection();
                            session.continueAsGuest();
                          },
                        ),
                        Text(
                          session.firebaseConfigured
                              ? 'Sin cuenta, tus datos quedan solo en este teléfono. Si creas una después, pasan a ella.'
                              : 'Esta versión no tiene la nube configurada: tus datos quedan en este teléfono.',
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5)),
                        ),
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

enum AuthMode { register, signIn, reset }

/// Abre crear cuenta, iniciar sesión u «olvidé mi contraseña» a pantalla
/// completa (E1–E3).
Future<void> openAuth(BuildContext context, AuthMode mode) {
  Haptics.selection();
  return Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => AuthPanel(register: mode == AuthMode.register, mode: mode)));
}

/// E1–E3b · Crear cuenta, iniciar sesión y restablecer la contraseña, a
/// pantalla completa. Cada error se dice junto al campo que falla, en
/// palabras y con su salida; los que no son de un campo van en un aviso arriba
/// del botón. La contraseña nunca se guarda: va directo a Firebase.
class AuthPanel extends StatefulWidget {
  const AuthPanel({super.key, required this.register, this.mode});

  final bool register;
  final AuthMode? mode;

  @override
  State<AuthPanel> createState() => _AuthPanelState();
}

class _AuthPanelState extends State<AuthPanel> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late AuthMode _mode = widget.mode ?? (widget.register ? AuthMode.register : AuthMode.signIn);
  bool _busy = false;
  bool _show = false;
  bool _emailTouched = false;

  /// Errores por campo y el aviso general.
  String? _emailError;
  bool _emailHasAccount = false;
  String? _passwordError;
  (String, String)? _banner;

  /// Puede que la cuenta no exista: se ofrece crearla.
  bool _offerRegister = false;

  /// E3b: el enlace se envió.
  bool _sent = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _register => _mode == AuthMode.register;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _emailOk => _emailPattern.hasMatch(_email.text.trim());
  bool get _longEnough => _password.text.length >= 8;
  bool get _mixed => RegExp(r'[A-Za-zÁÉÍÓÚáéíóúñÑ]').hasMatch(_password.text) && RegExp(r'\d').hasMatch(_password.text);
  bool get _matches => _password.text == _confirm.text;

  bool get _valid => switch (_mode) {
    AuthMode.register => _emailOk && _longEnough && _mixed && _matches && _confirm.text.isNotEmpty,
    AuthMode.signIn => _emailOk && _password.text.isNotEmpty,
    AuthMode.reset => _emailOk,
  };

  void _switch(AuthMode mode) => setState(() {
    _mode = mode;
    _emailError = null;
    _emailHasAccount = false;
    _passwordError = null;
    _banner = null;
    _offerRegister = false;
    _sent = false;
  });

  /// Lleva cada error de Firebase a su campo o al aviso, en palabras.
  void _show_(IdentityException error) {
    switch (error.code) {
      case 'email-already-in-use':
        _emailError = 'Ese correo ya tiene una cuenta.';
        _emailHasAccount = true;
      case 'invalid-email':
        _emailError = 'Revisa el correo: falta la @ o el dominio.';
      case 'weak-password':
        _passwordError = 'Esa contraseña es muy fácil de adivinar. Usa 8 caracteres o más, con letras y números.';
      case 'user-not-found':
        _banner = ('No hay una cuenta con ese correo', '¿Quieres crear una?');
        _offerRegister = true;
      case 'wrong-password':
        _banner = ('Correo o contraseña incorrectos', 'Revisa las mayúsculas o restablece tu contraseña.');
      // Firebase no dice cuál de las dos: puede que la cuenta no exista.
      case 'invalid-credential':
        _banner = ('Correo o contraseña incorrectos', 'Si la creaste con Google, toca «Continuar con Google». Si todavía no tienes cuenta, ¿quieres crearla?');
        _offerRegister = true;
      case 'network-request-failed':
        _banner = ('Sin conexión', 'Revisa tu internet e inténtalo otra vez; tus datos siguen en el teléfono.');
      case 'too-many-requests':
        _banner = ('Demasiados intentos', 'Espera unos minutos o restablece tu contraseña.');
      case 'user-disabled':
        _banner = ('Esta cuenta está deshabilitada', 'Escríbenos si crees que es un error.');
      default:
        _banner = ('No se pudo completar', error.message);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_valid) {
      setState(() {
        _emailTouched = true;
        if (!_emailOk) _emailError = 'Revisa el correo: falta la @ o el dominio.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _emailError = null;
      _emailHasAccount = false;
      _passwordError = null;
      _banner = null;
      _offerRegister = false;
    });
    final session = context.read<SessionController>();
    final navigator = Navigator.of(context);
    try {
      switch (_mode) {
        case AuthMode.register:
          await session.register(_email.text.trim(), _password.text, name: _name.text);
        case AuthMode.signIn:
          await session.signIn(_email.text.trim(), _password.text);
        case AuthMode.reset:
          if (await session.isGoogleEmail(_email.text)) {
            if (mounted) setState(() => _banner = ('Esta cuenta entra con Google', 'Aquí no tiene contraseña. Vuelve y toca «Continuar con Google»; si la olvidaste, se cambia en tu cuenta de Google.'));
            return;
          }
          await session.sendPasswordReset(_email.text.trim());
          if (mounted) setState(() => _sent = true);
          return;
      }
      Haptics.success();
      if (navigator.canPop()) navigator.pop();
    } on IdentityException catch (error) {
      if (mounted) setState(() => _show_(error));
    } catch (_) {
      if (mounted) setState(() => _banner = ('No se pudo completar', 'Inténtalo de nuevo en un momento.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _banner = null;
      _offerRegister = false;
    });
    final session = context.read<SessionController>();
    final navigator = Navigator.of(context);
    try {
      // Al crear la cuenta ya se sabe; al iniciar sesión, primero se pregunta.
      final created = await session.signInWithGoogle(
        confirmNew: _mode == AuthMode.signIn
            ? (email) async => mounted && await showMoodyConfirm(
                context,
                key: const ValueKey('google-new'),
                confirmKey: const ValueKey('google-new-yes'),
                title: 'No tienes una cuenta en MoodyDo',
                text: '¿Quieres crearla con ${email ?? 'tu cuenta de Google'}?',
                confirm: 'Crear cuenta',
                cancel: 'No, volver',
              )
            : null,
      );
      if (created == null) return;
      Haptics.success();
      if (navigator.canPop()) navigator.pop();
    } on IdentityException catch (error) {
      if (mounted) setState(() => _show_(error));
    } catch (_) {
      if (mounted) setState(() => _banner = ('No se pudo completar', 'Inténtalo de nuevo en un momento.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final (title, subtitle) = switch (_mode) {
      AuthMode.register => ('Crea tu cuenta', 'Así tus datos se guardan y sincronizan.'),
      AuthMode.signIn => ('Hola de nuevo', 'Entra con tu cuenta.'),
      AuthMode.reset => ('¿Olvidaste tu contraseña?', 'Te envío un enlace para crear una nueva.'),
    };
    if (_sent) return _SentScreen(email: _email.text.trim(), onBack: () => _switch(AuthMode.signIn));
    final emailError = _emailError ?? (_emailTouched && _email.text.isNotEmpty && !_emailOk ? 'Revisa el correo: falta la @ o el dominio.' : null);
    return Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: _banner == null ? StageTone.blue : StageTone.orange,
        band: .30,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Padding(
                    padding: context.pad(8, 4, 8, 0),
                    child: Row(
                      children: [
                        IconButton(
                          key: const ValueKey('auth-back'),
                          tooltip: 'Volver',
                          onPressed: () => _mode == AuthMode.reset ? _switch(AuthMode.signIn) : Navigator.of(context).maybePop(),
                          icon: Icon(Icons.chevron_left_rounded, color: Colors.white, size: context.px(20)),
                        ),
                        Expanded(child: Center(child: MoodyOrb(mood: _banner == null ? OrbMood.ask : OrbMood.alert, size: context.px(44), onBand: !moody.isDark))),
                        SizedBox(width: context.px(32)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: AutofillGroup(
                      child: ListView(
                        padding: context.pad(13, 4, 13, 10),
                        children: [
                          Text(title, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(19), fontWeight: FontWeight.w800)),
                          SizedBox(height: context.px(4)),
                          Text(subtitle, textAlign: TextAlign.center, style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .88), fontSize: context.px(11))),
                          SizedBox(height: context.px(14)),
                          if (_register)
                            AuthField(
                              key: const ValueKey('auth-name'),
                              label: '¿Cómo quieres que te llame?',
                              controller: _name,
                              capitalization: TextCapitalization.words,
                              hints: const [AutofillHints.name],
                              onChanged: () => setState(() {}),
                            ),
                          AuthField(
                            key: const ValueKey('auth-email'),
                            label: 'Correo',
                            controller: _email,
                            keyboard: TextInputType.emailAddress,
                            hints: const [AutofillHints.email],
                            ok: _emailOk && _emailError == null,
                            error: emailError,
                            action: _emailHasAccount ? ('Iniciar sesión con él', () => _switch(AuthMode.signIn)) : null,
                            onChanged: () => setState(() {
                              _emailError = null;
                              _emailHasAccount = false;
                            }),
                            onBlur: () => setState(() => _emailTouched = true),
                          ),
                          if (_mode != AuthMode.reset)
                            AuthField(
                              key: const ValueKey('auth-password'),
                              label: 'Contraseña',
                              controller: _password,
                              obscure: !_show,
                              hints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                              error: _passwordError,
                              suffix: IconButton(
                                key: const ValueKey('auth-show'),
                                tooltip: _show ? 'Ocultar' : 'Ver',
                                onPressed: () => setState(() => _show = !_show),
                                icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: context.px(14), color: moody.textMuted),
                              ),
                              onChanged: () => setState(() => _passwordError = null),
                              onSubmit: _register ? null : _submit,
                            ),
                          if (_register) ...[
                            Padding(
                              padding: context.pad(4, 0, 4, 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _Check(ok: _longEnough, text: '8 caracteres o más', key: const ValueKey('auth-rule-length')),
                                  _Check(ok: _mixed, text: 'Una letra y un número', key: const ValueKey('auth-rule-mixed')),
                                ],
                              ),
                            ),
                            AuthField(
                              key: const ValueKey('auth-confirm'),
                              label: 'Repite la contraseña',
                              controller: _confirm,
                              obscure: !_show,
                              hints: const [AutofillHints.newPassword],
                              error: _confirm.text.isNotEmpty && !_matches ? 'Las contraseñas no coinciden.' : null,
                              onChanged: () => setState(() {}),
                              onSubmit: _submit,
                            ),
                          ],
                          if (_mode == AuthMode.signIn)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                key: const ValueKey('auth-forgot'),
                                onPressed: _busy ? null : () => _switch(AuthMode.reset),
                                child: Text('¿Olvidaste tu contraseña?', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10), decoration: TextDecoration.underline)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: context.pad(13, 4, 13, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_banner case (final head, final body))
                          Container(
                            key: const ValueKey('auth-banner'),
                            margin: EdgeInsets.only(bottom: context.px(8)),
                            padding: context.pad(11, 9, 11, 9),
                            decoration: BoxDecoration(
                              color: Color.alphaBlend(AppColors.amber.withValues(alpha: .12), MoodySurface.card(context)),
                              borderRadius: BorderRadius.circular(context.px(13)),
                              border: Border.all(color: AppColors.amber.withValues(alpha: .55)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(head, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(11))),
                                Text(body, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
                                if (_offerRegister) ...[
                                  SizedBox(height: context.px(8)),
                                  MoodyButton.secondary(key: const ValueKey('auth-offer-register'), label: 'Crear una cuenta con este correo', onPressed: () => _switch(AuthMode.register)),
                                ],
                              ],
                            ),
                          ),
                        MoodyButton(
                          key: const ValueKey('auth-submit'),
                          label: switch (_mode) {
                            AuthMode.register => 'Crear cuenta',
                            AuthMode.signIn => 'Entrar',
                            AuthMode.reset => 'Enviar enlace',
                          },
                          loading: _busy,
                          onPressed: _valid ? _submit : null,
                        ),
                        if (_mode != AuthMode.reset) ...[
                          SizedBox(height: context.px(7)),
                          GoogleButton(onPressed: _busy ? null : _google),
                        ],
                        if (_mode != AuthMode.reset)
                          MoodyButton.link(
                            key: const ValueKey('auth-switch'),
                            label: _register ? 'Ya tengo cuenta' : 'Crear una cuenta',
                            onPressed: _busy ? null : () => _switch(_register ? AuthMode.signIn : AuthMode.register),
                          ),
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

/// `.field` de la propuesta de diseño: el nombre arriba, el valor y su error o salida.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.keyboard,
    this.obscure = false,
    this.hints = const [],
    this.capitalization = TextCapitalization.none,
    this.error,
    this.ok = false,
    this.action,
    this.suffix,
    this.onSubmit,
    this.onBlur,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final TextInputType? keyboard;
  final bool obscure;
  final List<String> hints;
  final TextCapitalization capitalization;
  final String? error;
  final bool ok;
  final (String, VoidCallback)? action;
  final Widget? suffix;
  final VoidCallback? onSubmit;
  final VoidCallback? onBlur;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    return Padding(
      padding: EdgeInsets.only(bottom: context.px(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Focus(
            onFocusChange: (focused) {
              if (!focused) onBlur?.call();
            },
            child: Container(
              padding: context.pad(11, 7, 4, 4),
              decoration: BoxDecoration(
                color: MoodySurface.card(context),
                borderRadius: BorderRadius.circular(context.px(13)),
                border: error != null ? Border.all(color: AppColors.amber, width: 1.5) : (ok ? Border.all(color: green, width: 1.5) : null),
                boxShadow: MoodySurface.shadow(context),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9))),
                        TextField(
                          controller: controller,
                          obscureText: obscure,
                          keyboardType: keyboard,
                          autofillHints: hints,
                          textCapitalization: capitalization,
                          onChanged: (_) => onChanged(),
                          onSubmitted: (_) => onSubmit?.call(),
                          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(12)),
                          decoration: const InputDecoration(isDense: true, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.symmetric(vertical: 4)),
                        ),
                      ],
                    ),
                  ),
                  ?suffix,
                ],
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: context.pad(6, 3, 6, 0),
              child: Wrap(
                children: [
                  Text(error!, style: AppText.caption.copyWith(color: const Color(0xFFFF8A1F), fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
                  if (action case (final text, final onTap))
                    GestureDetector(
                      key: const ValueKey('auth-error-action'),
                      onTap: onTap,
                      child: Text(' · $text', style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(9.5), decoration: TextDecoration.underline)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({super.key, required this.ok, required this.text});

  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    return Row(
      children: [
        Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: context.px(10), color: ok ? green : moody.textMuted),
        SizedBox(width: context.px(4)),
        Text(text, style: AppText.caption.copyWith(color: ok ? green : moody.textMuted, fontWeight: ok ? FontWeight.w800 : FontWeight.w600, fontSize: context.px(9.5))),
      ],
    );
  }
}

/// E3b · Enlace enviado.
class _SentScreen extends StatelessWidget {
  const _SentScreen({required this.email, required this.onBack});

  final String email;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Scaffold(
      key: const ValueKey('auth-sent'),
      backgroundColor: moody.background,
      body: LightStage(
        tone: StageTone.green,
        band: 1,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Padding(
                    padding: context.pad(22, 0, 22, 0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MoodyOrb(mood: OrbMood.done, size: context.px(110), onBand: !moody.isDark),
                        SizedBox(height: context.px(14)),
                        Text('Revisa tu correo', style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), fontWeight: FontWeight.w800)),
                        SizedBox(height: context.px(6)),
                        Text(
                          'Si $email tiene cuenta, te llegó un enlace para crear una contraseña nueva. Revisa también el correo no deseado.\n\nSi la creaste con Google, no la necesitas: entra con «Continuar con Google».',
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
                child: MoodyButton(key: const ValueKey('auth-sent-back'), label: 'Volver a iniciar sesión', onPressed: onBack),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «Continuar con Google», con su logotipo.
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = reliefPlain(context);
    return ReliefButton(
      key: const ValueKey('auth-google'),
      label: 'Continuar con Google',
      onPressed: onPressed,
      face: colors.face,
      lip: colors.lip,
      border: colors.border,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CustomPaint(size: Size.square(context.px(14)), painter: const _GoogleMark()),
          SizedBox(width: context.px(8)),
          Flexible(child: Text('Continuar con Google', style: AppText.pill.copyWith(color: colors.ink, fontSize: context.px(11.5), fontWeight: FontWeight.w800))),
        ],
      ),
    );
  }
}

class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, stroke = w * .2;
    final box = Rect.fromLTWH(stroke / 2, stroke / 2, w - stroke, w - stroke);
    void arc(double from, double sweep, Color color) => canvas.drawArc(
      box,
      from * math.pi / 180,
      sweep * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color,
    );
    arc(-45, -105, const Color(0xFFEA4335));
    arc(-150, -60, const Color(0xFFFBBC05));
    arc(150, -105, const Color(0xFF34A853));
    arc(45, -45, const Color(0xFF4285F4));
    canvas.drawRect(Rect.fromLTWH(w * .5, w * .4, w * .5, stroke), Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(_GoogleMark oldDelegate) => false;
}
