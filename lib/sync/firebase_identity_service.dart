import 'package:firebase_auth/firebase_auth.dart';

import 'remote_store.dart';

/// Identidad con Firebase Authentication: anónima al empezar y vinculable a
/// correo y contraseña más adelante, conservando el mismo `uid`.
class FirebaseIdentityService implements IdentityService {
  FirebaseIdentityService(this._auth);

  final FirebaseAuth _auth;

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? true;

  @override
  String? get email => _auth.currentUser?.email;

  @override
  Future<String> ensureSignedIn() async {
    final current = _auth.currentUser;
    if (current != null) return current.uid;
    try {
      final credential = await _auth.signInAnonymously();
      return credential.user!.uid;
    } on FirebaseAuthException catch (error) {
      throw _map(error);
    }
  }

  @override
  Future<void> linkEmail(String email, String password) async {
    final user = _auth.currentUser;
    if (user == null) throw const IdentityException('No hay una sesión activa.');
    try {
      await user.linkWithCredential(
        EmailAuthProvider.credential(email: email.trim(), password: password),
      );
    } on FirebaseAuthException catch (error) {
      throw _map(error);
    }
  }

  @override
  Future<String> signInWithEmail(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user!.uid;
    } on FirebaseAuthException catch (error) {
      throw _map(error);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  static IdentityException _map(FirebaseAuthException error) {
    final message = switch (error.code) {
      'email-already-in-use' || 'credential-already-in-use' =>
        'Ese correo ya tiene una cuenta. Usa "Entrar a mi cuenta" para unir tus datos.',
      'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
      'invalid-email' => 'El correo no es válido.',
      'wrong-password' || 'invalid-credential' || 'user-not-found' =>
        'Correo o contraseña incorrectos.',
      'network-request-failed' => 'Sin conexión. Inténtalo de nuevo más tarde.',
      'operation-not-allowed' =>
        'Este método de acceso no está habilitado en el proyecto de Firebase.',
      'too-many-requests' => 'Demasiados intentos. Espera un momento.',
      _ => 'No se pudo completar el acceso (${error.code}).',
    };
    return IdentityException(message, code: error.code);
  }
}
