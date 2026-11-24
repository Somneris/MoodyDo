// Qué hace: Identidad con Firebase Authentication: registro, inicio y cierre de
//   sesión y recuperación de contraseña.
// Usado por: sincronizacion/iniciar_firebase.dart
// Depende de: sincronizacion/contrato_de_la_nube.dart, paquete firebase_auth,
//   paquete google_sign_in
// Notas: Las contraseñas nunca se guardan fuera de Firebase Authentication.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'contrato_de_la_nube.dart';

/// Identidad con Firebase Authentication (correo y contraseña).
class FirebaseIdentityService implements IdentityService {
  FirebaseIdentityService(this._auth);

  final FirebaseAuth _auth;

  /// El identificador público del proyecto para Google (no es un secreto).
  static const _googleServer = '233201844474-4ch95uca8clmqphkhrmfbc2j4r36m287.apps.googleusercontent.com';

  /// Desde cuándo se pide confirmar el correo: las cuentas de antes siguen
  /// entrando igual.
  static final _verifySince = DateTime.utc(2026, 11, 24);

  static bool _has(User user, String provider) => user.providerData.any((info) => info.providerId == provider);

  static AuthUser? _map(User? user, {bool isNew = false}) {
    if (user == null) return null;
    final created = user.metadata.creationTime;
    return AuthUser(
      uid: user.uid,
      email: user.email,
      name: user.displayName,
      google: _has(user, 'google.com') && !_has(user, 'password'),
      googleLinked: _has(user, 'google.com'),
      isNew: isNew,
      needsVerification: !user.emailVerified && !_has(user, 'google.com') && created != null && !created.isBefore(_verifySince),
    );
  }

  Future<void>? _googleReady;

  Future<AuthCredential?> _googleCredential({String? onlyEmail}) async {
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(serverClientId: _googleServer));
      final account = await GoogleSignIn.instance.authenticate();
      if (onlyEmail != null && account.email.toLowerCase() != onlyEmail.toLowerCase()) {
        await GoogleSignIn.instance.signOut();
        throw _otherEmail;
      }
      final token = account.authentication.idToken;
      if (token == null) throw const IdentityException('Google no respondió. Inténtalo otra vez.', code: 'google-failed');
      return GoogleAuthProvider.credential(idToken: token);
    } on GoogleSignInException catch (error) {
      // Android responde «cancelado» también si la app no está registrada; ese
      // caso trae su número.
      if (error.code == GoogleSignInExceptionCode.canceled && !(error.description ?? '').contains('[16]')) return null;
      throw IdentityException(
        error.code == GoogleSignInExceptionCode.clientConfigurationError || error.code == GoogleSignInExceptionCode.providerConfigurationError || (error.description ?? '').contains('[16]')
            ? 'Esta versión de la app no está registrada en Google.'
            : 'No se pudo abrir Google. Revisa que el teléfono tenga una cuenta de Google y conexión.',
        code: 'google-failed',
      );
    }
  }

  static GoogleAuthProvider get _webGoogle => GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});

  /// En el navegador (la versión para PC), la ventana de Google es de Firebase.
  Future<AuthUser?> _googlePopup() async {
    try {
      final result = await _auth.signInWithPopup(_webGoogle);
      return _map(result.user, isNew: result.additionalUserInfo?.isNewUser ?? false);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'popup-closed-by-user' || error.code == 'cancelled-popup-request') return null;
      throw error.code == 'popup-blocked' ? const IdentityException('El navegador bloqueó la ventana de Google. Permite las ventanas emergentes e inténtalo otra vez.', code: 'google-failed') : _error(error);
    }
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    if (kIsWeb) return _googlePopup();
    final credential = await _googleCredential();
    if (credential == null) return null;
    try {
      final result = await _auth.signInWithCredential(credential);
      return _map(result.user, isNew: result.additionalUserInfo?.isNewUser ?? false);
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  static const _otherEmail = IdentityException('Elige la cuenta de Google que tiene el mismo correo.', code: 'google-mismatch');

  @override
  Future<bool> linkGoogle() async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) throw const IdentityException('No hay una sesión abierta. Vuelve a iniciar sesión.', code: 'no-current-user');
    if (_has(user, 'google.com')) return true;
    try {
      if (kIsWeb) {
        final result = await user.linkWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account', 'login_hint': email}));
        final linked = result.user?.providerData.where((info) => info.providerId == 'google.com').firstOrNull?.email;
        if (linked?.toLowerCase() != email.toLowerCase()) {
          await result.user?.unlink('google.com');
          throw _otherEmail;
        }
      } else {
        final credential = await _googleCredential(onlyEmail: email);
        if (credential == null) return false;
        await user.linkWithCredential(credential);
      }
      await user.reload();
      return true;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'popup-closed-by-user' || error.code == 'cancelled-popup-request') return false;
      throw switch (error.code) {
        'credential-already-in-use' || 'email-already-in-use' => const IdentityException('Esa cuenta de Google ya se usa en otra cuenta de MoodyDo.', code: 'google-in-use'),
        'popup-blocked' => const IdentityException('El navegador bloqueó la ventana de Google. Permite las ventanas emergentes e inténtalo otra vez.', code: 'google-failed'),
        _ => _error(error),
      };
    }
  }

  @override
  Future<void> sendVerification() async {
    try {
      await _auth.setLanguageCode('es');
      await _auth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<AuthUser?> reload() async {
    try {
      await _auth.currentUser?.reload();
      return _map(_auth.currentUser);
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Future<AuthUser> signIn(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _map(credential.user)!;
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<AuthUser> register(String email, String password, {String? name}) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      // Si algo de esto falla, se puede reenviar desde la página que sigue.
      try {
        if (name != null && name.trim().isNotEmpty) await credential.user?.updateDisplayName(name.trim());
        await sendVerification();
      } catch (_) {}
      return _map(_auth.currentUser ?? credential.user)!;
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.setLanguageCode('es');
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<void> signOut() async {
    if (_auth.currentUser case final user? when _has(user, 'google.com')) await _leaveGoogle();
    await _auth.signOut();
  }

  /// También de Google, para que la próxima vez deje elegir la cuenta.
  Future<void> _leaveGoogle() async {
    if (kIsWeb) return;
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(serverClientId: _googleServer));
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  @override
  Future<void> confirmPassword(String password) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const IdentityException('No hay una sesión abierta. Vuelve a iniciar sesión.', code: 'no-current-user');
    }
    if (kIsWeb && _map(user)!.google) {
      try {
        await user.reauthenticateWithPopup(_webGoogle);
      } on FirebaseAuthException catch (error) {
        throw switch (error.code) {
          'popup-closed-by-user' || 'cancelled-popup-request' => const IdentityException('No elegiste la cuenta. No se borró nada.', code: 'google-cancelled'),
          'user-mismatch' => const IdentityException('Elige la misma cuenta de Google con la que entraste.', code: 'google-mismatch'),
          _ => _error(error),
        };
      }
      return;
    }
    if (_map(user)!.google) {
      final credential = await _googleCredential();
      if (credential == null) throw const IdentityException('No elegiste la cuenta. No se borró nada.', code: 'google-cancelled');
      try {
        await user.reauthenticateWithCredential(credential);
      } on FirebaseAuthException catch (error) {
        throw error.code == 'user-mismatch' ? const IdentityException('Elige la misma cuenta de Google con la que entraste.', code: 'google-mismatch') : _error(error);
      }
      return;
    }
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: password));
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<void> deleteUser() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final google = _has(user, 'google.com');
    try {
      await user.delete();
      if (google) await _leaveGoogle();
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  static IdentityException _error(FirebaseAuthException error) {
    final message = switch (error.code) {
      'email-already-in-use' => 'Ese correo ya tiene una cuenta. Inicia sesión.',
      'weak-password' => 'Esa contraseña es muy fácil de adivinar. Usa 8 caracteres o más, con letras y números.',
      'invalid-email' => 'Revisa el correo: falta la @ o el dominio.',
      'wrong-password' || 'invalid-credential' || 'user-not-found' || 'user-mismatch' =>
        'Correo o contraseña incorrectos.',
      'requires-recent-login' => 'Por seguridad, escribe tu contraseña otra vez.',
      'user-disabled' => 'Esta cuenta está deshabilitada.',
      'network-request-failed' => 'Sin conexión. Revisa tu internet e inténtalo otra vez.',
      'operation-not-allowed' =>
        'Esta forma de entrar no está habilitada en el proyecto de Firebase.',
      'account-exists-with-different-credential' => 'Ese correo ya tiene una cuenta con contraseña. Entra con ella.',
      'too-many-requests' => 'Demasiados intentos. Espera unos minutos o restablece tu contraseña.',
      _ => 'No se pudo completar el acceso (${error.code}).',
    };
    return IdentityException(message, code: error.code);
  }
}
