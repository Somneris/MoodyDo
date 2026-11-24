import 'package:moodydo/sincronizacion/iniciar_firebase.dart';
import 'package:moodydo/sincronizacion/contrato_de_la_nube.dart';

/// Firestore simulado: documentos por uid, sello de servidor creciente,
/// fallos de red a voluntad y registro de escrituras por uid.
class FakeRemote implements RemoteStore {
  final Map<String, Map<String, Map<String, Object?>>> tasks = {};
  final Map<String, Map<String, Map<String, Object?>>> logs = {};
  final Map<String, Map<String, Object?>> users = {};
  final Map<String, int> writesByUid = {};
  bool offline = false;
  int _server = 1000;

  int get totalWrites => writesByUid.values.fold(0, (a, b) => a + b);

  void _check() {
    if (offline) throw StateError('unavailable: sin red simulada');
  }

  void _count(String uid) => writesByUid[uid] = (writesByUid[uid] ?? 0) + 1;

  Map<String, Map<String, Object?>> _bucket(String uid) => tasks.putIfAbsent(uid, () => {});
  Map<String, Map<String, Object?>> _logs(String uid) => logs.putIfAbsent(uid, () => {});

  @override
  Future<bool> upsertTaskIfNewer(String uid, Map<String, Object?> task, int updatedAtMs) async {
    _check();
    final id = task['id'] as String;
    final current = _bucket(uid)[id];
    if (current != null && (current['updatedAtMs'] as int) > updatedAtMs) return false;
    _count(uid);
    _bucket(uid)[id] = {...task, 'updatedAtMs': updatedAtMs, 'deletedAtMs': null, 'syncedAt': ++_server};
    return true;
  }

  @override
  Future<bool> deleteTaskIfNewer(String uid, String taskId, int deletedAtMs) async {
    _check();
    final current = _bucket(uid)[taskId];
    if (current != null && (current['updatedAtMs'] as int) > deletedAtMs) return false;
    _count(uid);
    _bucket(uid)[taskId] = {'id': taskId, 'updatedAtMs': deletedAtMs, 'deletedAtMs': deletedAtMs, 'syncedAt': ++_server};
    return true;
  }

  @override
  Future<List<RemoteTaskChange>> fetchTaskChanges(String uid, int sinceMs) async {
    _check();
    return [
      for (final doc in _bucket(uid).values)
        if ((doc['syncedAt'] as int) > sinceMs)
          RemoteTaskChange(
            id: doc['id'] as String,
            updatedAtMs: doc['updatedAtMs'] as int,
            cursorMs: doc['syncedAt'] as int,
            deletedAtMs: doc['deletedAtMs'] as int?,
            data: Map<String, dynamic>.of(doc)
              ..remove('syncedAt')
              ..remove('updatedAtMs')
              ..remove('deletedAtMs'),
          ),
    ];
  }

  @override
  Future<bool> upsertProfileIfNewer(String uid, Map<String, Object?> profile, int updatedAtMs) async {
    _check();
    final current = users[uid];
    if (current != null && (current['at'] as int) > updatedAtMs) return false;
    _count(uid);
    users[uid] = {'profile': profile, 'at': updatedAtMs};
    return true;
  }

  @override
  Future<RemoteProfile?> fetchProfile(String uid) async {
    _check();
    final doc = users[uid];
    if (doc == null) return null;
    return RemoteProfile(data: (doc['profile'] as Map).cast<String, dynamic>(), updatedAtMs: doc['at'] as int);
  }

  @override
  Future<bool> upsertDailyLogIfNewer(String uid, Map<String, Object?> log, int updatedAtMs) async {
    _check();
    final key = log['dateKey'] as String;
    final current = _logs(uid)[key];
    if (current != null && (current['updatedAtMs'] as int) > updatedAtMs) return false;
    _count(uid);
    _logs(uid)[key] = {...log, 'updatedAtMs': updatedAtMs, 'syncedAt': ++_server};
    return true;
  }

  @override
  Future<List<RemoteDailyLog>> fetchDailyLogs(String uid, int sinceMs) async {
    _check();
    return [
      for (final doc in _logs(uid).values)
        if ((doc['syncedAt'] as int) > sinceMs)
          RemoteDailyLog(
            data: Map<String, dynamic>.of(doc)
              ..remove('syncedAt')
              ..remove('updatedAtMs'),
            cursorMs: doc['syncedAt'] as int,
          ),
    ];
  }

  @override
  Future<Set<String>> existingTaskIds(String uid) async => _bucket(uid).keys.toSet();

  @override
  Future<void> deleteAllUserData(String uid) async {
    _check();
    tasks.remove(uid);
    logs.remove(uid);
    users.remove(uid);
  }
}

/// Firebase Authentication simulado (correo y contraseña).
class FakeIdentity implements IdentityService {
  final Map<String, (String uid, String password)> accounts = {};
  AuthUser? _current;
  int _next = 1;

  @override
  AuthUser? get currentUser => _current;

  @override
  Future<AuthUser> register(String email, String password, {String? name}) async {
    if (accounts.containsKey(email)) {
      throw const IdentityException('Ese correo ya tiene una cuenta.', code: 'email-already-in-use');
    }
    if (password.length < 6) {
      throw const IdentityException('Contraseña débil.', code: 'weak-password');
    }
    final uid = 'uid-${_next++}';
    accounts[email] = (uid, password);
    return _current = AuthUser(uid: uid, email: email, name: name, needsVerification: verifies);
  }

  @override
  Future<AuthUser> signIn(String email, String password) async {
    final account = accounts[email];
    if (account == null || account.$2 != password) {
      throw const IdentityException('Correo o contraseña incorrectos.', code: 'invalid-credential');
    }
    return _current = AuthUser(uid: account.$1, email: email, needsVerification: verifies && !verified);
  }

  /// Las cuentas nuevas tienen que confirmar el correo.
  bool verifies = false;
  bool verified = false;
  int verificationsSent = 0;

  @override
  Future<void> sendVerification() async => verificationsSent++;

  @override
  Future<AuthUser?> reload() async {
    final current = _current;
    if (current != null && verified) _current = AuthUser(uid: current.uid, email: current.email, name: current.name);
    return _current;
  }

  /// La cuenta que se elige en la ventana de Google (`null`: se cierra).
  AuthUser? googleAccount;

  @override
  Future<AuthUser?> signInWithGoogle() async => googleAccount == null ? null : _current = googleAccount;

  @override
  Future<bool> linkGoogle() async {
    final current = _current!;
    _current = AuthUser(uid: current.uid, email: current.email, name: current.name, googleLinked: true);
    return true;
  }

  final List<String> resetRequests = [];

  @override
  Future<void> sendPasswordReset(String email) async => resetRequests.add(email);

  @override
  Future<void> signOut() async => _current = null;

  @override
  Future<void> confirmPassword(String password) async {
    final current = _current;
    if (current?.google ?? false) return;
    final account = current == null ? null : accounts[current.email];
    if (account == null || account.$2 != password) {
      throw const IdentityException('Correo o contraseña incorrectos.', code: 'invalid-credential');
    }
  }

  @override
  Future<void> deleteUser() async {
    accounts.remove(_current?.email);
    _current = null;
  }
}

FirebaseBackend fakeBackend(FakeRemote remote, FakeIdentity identity) =>
    FirebaseBackend(remote: remote, identity: identity);
