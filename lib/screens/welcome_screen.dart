// Qué hace: Bienvenida: iniciar sesión, crear cuenta o continuar como invitado.
// Usado por: screens/session_gate.dart, widgets/sync_section.dart
// Depende de: services/haptics.dart, state/session_controller.dart,
//   sync/remote_store.dart, theme/app_theme.dart, widgets/ambient_background.dart,
//   widgets/leaf_logo.dart, widgets/moody_leaf.dart, widgets/sheets.dart, paquete
//   provider
// Notas: Las contraseñas solo pasan por Firebase Authentication.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/haptics.dart';
import '../state/session_controller.dart';
import '../sync/remote_store.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_background.dart';
import '../widgets/leaf_logo.dart';
import '../widgets/moody_leaf.dart';
import '../widgets/sheets.dart';

/// Primera pantalla: iniciar sesión, registrarse o continuar como invitado.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _entrance.value = 1;
      } else {
        _entrance.forward();
      }
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Widget _staggered(double start, Widget child) {
    final animation = CurvedAnimation(
      parent: _entrance,
      curve: Interval(start, (start + 0.5).clamp(0, 1), curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.15), end: Offset.zero).animate(animation),
        child: child,
      ),
    );
  }

  Future<void> _auth(bool register) async {
    Haptics.selection();
    await showMoodyDialog<void>(context, builder: (_) => AuthPanel(register: register));
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final moody = context.moody;
    return Scaffold(
      backgroundColor: moody.background,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: Tween(begin: 0.6, end: 1.0).animate(
                        CurvedAnimation(parent: _entrance, curve: const Interval(0, 0.6, curve: Curves.easeOutBack)),
                      ),
                      child: const MoodyLeaf(size: 190),
                    ),
                    const SizedBox(height: 8),
                    _staggered(
                      0.2,
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('MoodyDo', style: AppText.brand.copyWith(fontSize: 34, color: moody.textPrimary)),
                          const SizedBox(width: 6),
                          const LeafLogo(size: 34),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _staggered(
                      0.3,
                      Text(
                        'Planifica tu día según tus prioridades, tu energía y tu tiempo.',
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(color: moody.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 32),
                    _staggered(
                      0.45,
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const ValueKey('welcome-sign-in'),
                          onPressed: () => _auth(false),
                          child: const Text('Iniciar sesión'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _staggered(
                      0.55,
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          key: const ValueKey('welcome-register'),
                          onPressed: () => _auth(true),
                          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                          child: const Text('Crear cuenta'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _staggered(
                      0.65,
                      TextButton(
                        key: const ValueKey('welcome-guest'),
                        onPressed: () {
                          Haptics.selection();
                          session.continueAsGuest();
                        },
                        child: const Text('Continuar como invitado'),
                      ),
                    ),
                    _staggered(
                      0.7,
                      Text(
                        session.firebaseConfigured
                            ? 'Como invitado tus datos se guardan solo en este dispositivo. Puedes crear una cuenta después sin perderlos.'
                            : 'Esta compilación no tiene Firebase configurado: usa el modo invitado (datos solo en este dispositivo).',
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: moody.textMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Inicio de sesión o registro con correo y contraseña.
class AuthPanel extends StatefulWidget {
  const AuthPanel({super.key, required this.register});

  final bool register;

  @override
  State<AuthPanel> createState() => _AuthPanelState();
}

class _AuthPanelState extends State<AuthPanel> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late bool _register = widget.register;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _valid =>
      (!_register || _name.text.trim().isNotEmpty) &&
      _email.text.contains('@') &&
      _password.text.length >= 6 &&
      (!_register || _password.text == _confirm.text);

  Future<void> _submit() async {
    if (!_valid || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final session = context.read<SessionController>();
    final navigator = Navigator.of(context);
    try {
      if (_register) {
        await session.register(_email.text, _password.text, name: _name.text);
      } else {
        await session.signIn(_email.text, _password.text);
      }
      Haptics.success();
      if (navigator.canPop()) navigator.pop();
    } on IdentityException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'No se pudo completar el acceso. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (!_email.text.contains('@')) {
      setState(() => _error = 'Escribe tu correo para enviarte el enlace.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<SessionController>().sendPasswordReset(_email.text);
      setState(() => _info = 'Si el correo tiene una cuenta, recibirás un enlace para restablecer la contraseña.');
    } on IdentityException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'No se pudo enviar el correo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SheetScaffold(
      title: _register ? 'Crear cuenta' : 'Iniciar sesión',
      subtitle: 'Tus datos se sincronizan con tu cuenta.',
      icon: Icons.person_rounded,
      actions: [
        TextButton(
          onPressed: _busy ? null : () => setState(() => _register = !_register),
          child: Text(_register ? 'Ya tengo cuenta' : 'Crear una cuenta'),
        ),
        FilledButton(
          key: const ValueKey('auth-submit'),
          onPressed: _valid && !_busy ? _submit : null,
          child: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(_register ? 'Registrarme' : 'Entrar'),
        ),
      ],
      children: [
        if (_register) ...[
          TextField(
            key: const ValueKey('auth-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(labelText: '¿Cómo quieres que te llame?'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          key: const ValueKey('auth-email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(labelText: 'Correo'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('auth-password'),
          controller: _password,
          obscureText: true,
          autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
          decoration: const InputDecoration(labelText: 'Contraseña (mínimo 6 caracteres)'),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        if (_register) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _confirm,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'Repite la contraseña',
              errorText: _confirm.text.isNotEmpty && _confirm.text != _password.text
                  ? 'No coincide'
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
        if (!_register)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _busy ? null : _reset,
              child: const Text('¿Olvidaste tu contraseña?'),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_error!, style: AppText.caption.copyWith(color: AppColors.red)),
          ),
        if (_info != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_info!, style: AppText.caption.copyWith(color: moody.textSecondary)),
          ),
      ],
    );
  }
}
