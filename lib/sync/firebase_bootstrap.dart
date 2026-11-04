// Qué hace: Inicia Firebase. Si falla, la app sigue en modo invitado.
// Usado por: main.dart, state/session_controller.dart
// Depende de: firebase_options.dart, sync/firebase_identity_service.dart,
//   sync/firestore_remote_store.dart, sync/remote_store.dart, paquete
//   cloud_firestore, paquete firebase_auth, paquete firebase_core
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import 'firebase_identity_service.dart';
import 'firestore_remote_store.dart';
import 'remote_store.dart';

class FirebaseBackend {
  const FirebaseBackend({required this.remote, required this.identity});

  final RemoteStore remote;
  final IdentityService identity;
}

/// Inicializa Firebase si hay configuración. Si falta o falla, devuelve
/// `null` y la app sigue en modo local sin perder funcionalidad.
Future<FirebaseBackend?> initFirebase() async {
  try {
    final options = DefaultFirebaseOptions.currentPlatform;
    await Firebase.initializeApp(options: options).timeout(const Duration(seconds: 10));
    final firestore = FirebaseFirestore.instance;
    // La cola local ya garantiza el trabajo sin conexión; la caché de
    // Firestore acelera lecturas cuando no hay red.
    firestore.settings = const Settings(persistenceEnabled: true);
    return FirebaseBackend(
      remote: FirestoreRemoteStore(firestore),
      identity: FirebaseIdentityService(FirebaseAuth.instance),
    );
  } on UnsupportedError catch (error) {
    debugPrint('MoodyDo en modo local: ${error.message}');
    return null;
  } catch (error) {
    debugPrint('No se pudo iniciar Firebase, se continúa en modo local: $error');
    return null;
  }
}
