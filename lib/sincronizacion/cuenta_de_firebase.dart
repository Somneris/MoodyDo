// Qué hace: Identidad con Firebase Authentication: registro, inicio y cierre de
//   sesión y recuperación de contraseña.
// Usado por: sincronizacion/iniciar_firebase.dart
// Depende de: sincronizacion/contrato_de_la_nube.dart, paquete firebase_auth
// Notas: Las contraseñas nunca se guardan fuera de Firebase Authentication.
import 'package:firebase_auth/firebase_auth.dart';

import 'contrato_de_la_nube.dart';

/// Identidad con Firebase Authentication (correo y contraseña).
class FirebaseIdentityService implements IdentityService {
  FirebaseIdentityService(this._auth);

  final FirebaseAuth _auth;

  static AuthUser? _map(User? user) =>
      user == null ? null : AuthUser(uid: user.uid, email: user.email);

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
  Future<AuthUser> register(String email, String password) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _map(credential.user)!;
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw _error(error);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> confirmPassword(String password) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const IdentityException('No hay una sesión abierta. Vuelve a iniciar sesión.', code: 'no-current-user');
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
    try {
      await user.delete();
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
        'El acceso por correo no está habilitado en el proyecto de Firebase.',
      'too-many-requests' => 'Demasiados intentos. Espera unos minutos o restablece tu contraseña.',
      _ => 'No se pudo completar el acceso (${error.code}).',
    };
    return IdentityException(message, code: error.code);
  }
}
