import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/sync/remote_store.dart';
import 'package:moodydo/sync/sync_service.dart';

import 'support/memory_storage.dart';

/// Firestore simulado: documentos por uid, sello de servidor creciente y
/// fallos de red a voluntad.
class FakeRemote implements RemoteStore {
  final Map<String, Map<String, Map<String, Object?>>> tasks = {};
  final Map<String, Map<String, Object?>> users = {};
  bool offline = false;
  int _server = 1000;
  int writes = 0;

  void _check() {
    if (offline) throw StateError('unavailable: sin red simulada');
  }

  Map<String, Map<String, Object?>> _bucket(String uid) => tasks.putIfAbsent(uid, () => {});

  @override
  Future<bool> upsertTaskIfNewer(String uid, Map<String, Object?> task, int updatedAtMs) async {
    _check();
    final id = task['id'] as String;
    final current = _bucket(uid)[id];
    if (current != null && (current['updatedAtMs'] as int) > updatedAtMs) return false;
    writes++;
    _bucket(uid)[id] = {...task, 'updatedAtMs': updatedAtMs, 'deletedAtMs': null, 'syncedAt': ++_server};
    return true;
  }

  @override
  Future<bool> deleteTaskIfNewer(String uid, String taskId, int deletedAtMs) async {
    _check();
    final current = _bucket(uid)[taskId];
    if (current != null && (current['updatedAtMs'] as int) > deletedAtMs) return false;
    writes++;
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
    users[uid] = {'profile': profile, 'at': updatedAtMs};
    return true;
  }

  @override
  Future<RemoteProfile?> fetchProfile(String uid) async {
    _check();
    final doc = users[uid];
    if (doc == null) return null;
    return RemoteProfile(
      data: (doc['profile'] as Map).cast<String, dynamic>(),
      updatedAtMs: doc['at'] as int,
    );
  }
}

class FakeIdentity implements IdentityService {
  FakeIdentity(this.anonymousUid);

  final String anonymousUid;
  String? _uid;
  bool _anonymous = true;
  String? _email;
  final Map<String, String> accounts = {}; // email -> uid

  @override
  String? get uid => _uid;
  @override
  bool get isAnonymous => _anonymous;
  @override
  String? get email => _email;

  @override
  Future<String> ensureSignedIn() async => _uid ??= anonymousUid;

  @override
  Future<void> linkEmail(String email, String password) async {
    if (accounts.containsKey(email)) {
      throw const IdentityException('ya existe', code: 'credential-already-in-use');
    }
    accounts[email] = _uid!;
    _anonymous = false;
    _email = email;
  }

  @override
  Future<String> signInWithEmail(String email, String password) async {
    _uid = accounts[email]!;
    _anonymous = false;
    _email = email;
    return _uid!;
  }

  @override
  Future<void> signOut() async {
    _uid = null;
    _anonymous = true;
    _email = null;
  }
}

class Device {
  Device(this.remote, this.identity, {MemoryStorage? storage}) : storage = storage ?? MemoryStorage();

  final FakeRemote? remote;
  final IdentityService? identity;
  final MemoryStorage storage;
  DateTime now = DateTime(2026, 10, 19, 8);
  late final tasks = TaskRepository(storage: storage, clock: () => now);
  late final profiles = UserProfileRepository(storage: storage, clock: () => now);
  late final sync = SyncService(
    tasks: tasks,
    profiles: profiles,
    storage: storage,
    remote: remote,
    identity: identity,
    clock: () => now,
  );

  /// Recrea repositorios y servicio sobre el mismo almacenamiento (reinicio).
  Device restart() => Device(remote, identity, storage: storage)..now = now;

  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    await sync.syncNow();
  }
}

Task _draft(String title) => Task(id: null, title: title, durationMinutes: 30);

void main() {
  test('works offline, keeps the queue across restarts and uploads later', () async {
    final remote = FakeRemote()..offline = true;
    final identity = FakeIdentity('u1');
    final device = Device(remote, identity);
    await device.sync.start();
    expect(device.sync.state.phase, SyncPhase.offline);

    await device.tasks.addTask(_draft('Sin red 1'));
    await device.tasks.addTask(_draft('Sin red 2'));
    await device.settle();
    expect(device.sync.state.pending, 2);
    expect(remote.tasks['u1'] ?? {}, isEmpty);

    final restarted = device.restart();
    expect((await restarted.tasks.loadTasks()).map((t) => t.title), ['Sin red 1', 'Sin red 2']);
    await restarted.sync.start();
    expect(restarted.sync.state.pending, 2, reason: 'la cola sobrevive al reinicio');

    remote.offline = false;
    await restarted.sync.syncNow();
    expect(restarted.sync.state.phase, SyncPhase.synced);
    expect(restarted.sync.state.pending, 0);
    expect(remote.tasks['u1']!.length, 2);
    restarted.sync.dispose();
    device.sync.dispose();
  });

  test('repeated edits of the same task produce a single remote document', () async {
    final remote = FakeRemote()..offline = true;
    final device = Device(remote, FakeIdentity('u1'));
    await device.sync.start();
    final task = await device.tasks.addTask(_draft('Editar'));
    for (var i = 0; i < 5; i++) {
      device.now = device.now.add(const Duration(minutes: 1));
      await device.tasks.updateTask(task.copyWith(title: 'Editar v$i'));
    }
    expect(device.sync.state.pending, 1);
    remote.offline = false;
    await device.settle();
    expect(remote.tasks['u1']!.length, 1);
    expect(remote.tasks['u1']!.values.single['title'], 'Editar v4');
    device.sync.dispose();
  });

  test('two devices converge and the newest edit wins', () async {
    final remote = FakeRemote();
    final a = Device(remote, FakeIdentity('u1'));
    final b = Device(remote, FakeIdentity('u1'));
    await a.sync.start();
    final task = await a.tasks.addTask(_draft('Compartida'));
    await a.settle();

    await b.sync.start();
    expect((await b.tasks.loadTasks()).single.title, 'Compartida');

    // Ambos editan sin red; B lo hace después.
    remote.offline = true;
    a.now = DateTime(2026, 10, 19, 9);
    b.now = DateTime(2026, 10, 19, 10);
    await a.tasks.updateTask(task.copyWith(title: 'Versión A'));
    await b.tasks.updateTask(task.copyWith(title: 'Versión B'));
    remote.offline = false;

    // B sube primero; la subida de A (más antigua) se rechaza.
    await b.settle();
    await a.settle();
    expect(remote.tasks['u1']![task.id]!['title'], 'Versión B');
    expect((await a.tasks.loadTasks()).single.title, 'Versión B');
    expect((await b.tasks.loadTasks()).single.title, 'Versión B');
    a.sync.dispose();
    b.sync.dispose();
  });

  test('a newer deletion propagates and is not resurrected', () async {
    final remote = FakeRemote();
    final a = Device(remote, FakeIdentity('u1'));
    final b = Device(remote, FakeIdentity('u1'));
    await a.sync.start();
    final task = await a.tasks.addTask(_draft('Borrar'));
    await a.settle();
    await b.sync.start();

    a.now = DateTime(2026, 10, 19, 11);
    await a.tasks.deleteTask(task.id!);
    await a.settle();
    await b.sync.syncNow();
    expect(await b.tasks.loadTasks(), isEmpty);

    // Una copia antigua remota no vuelve a crear la tarea en A.
    await a.tasks.mergeRemote(upserts: [task], deletions: const {});
    expect(await a.tasks.loadTasks(), isEmpty);
    a.sync.dispose();
    b.sync.dispose();
  });

  test('signing in to an existing account merges local data without losing it', () async {
    final remote = FakeRemote();
    final identityA = FakeIdentity('anon-a');
    final a = Device(remote, identityA);
    await a.sync.start();
    await a.tasks.addTask(_draft('De la cuenta'));
    await a.settle();
    await a.sync.linkEmail('yo@example.com', 'secreto');

    final identityB = FakeIdentity('anon-b')..accounts['yo@example.com'] = 'anon-a';
    final b = Device(remote, identityB);
    await b.sync.start();
    await b.tasks.addTask(_draft('Del teléfono nuevo'));
    await b.settle();

    await b.sync.signInWithEmail('yo@example.com', 'secreto');
    final titles = (await b.tasks.loadTasks()).map((t) => t.title).toSet();
    expect(titles, {'De la cuenta', 'Del teléfono nuevo'});
    expect(remote.tasks['anon-a']!.length, 2);
    a.sync.dispose();
    b.sync.dispose();
  });

  test('profile changes sync with last-writer-wins', () async {
    final remote = FakeRemote();
    final a = Device(remote, FakeIdentity('u1'));
    final b = Device(remote, FakeIdentity('u1'));
    await a.sync.start();
    await b.sync.start();
    a.now = DateTime(2026, 10, 19, 12);
    await a.profiles.saveProfile(UserProfile(context: UserContext.student));
    await a.settle();
    await b.sync.syncNow();
    expect((await b.profiles.loadProfile())!.context, UserContext.student);
    a.sync.dispose();
    b.sync.dispose();
  });

  test('without Firebase nothing is queued and the app stays local', () async {
    final device = Device(null, null);
    await device.sync.start();
    await device.tasks.addTask(_draft('Local'));
    expect(device.sync.state.phase, SyncPhase.localOnly);
    expect(device.sync.state.pending, 0);
    expect(device.storage.values.containsKey(SyncService.queueKey), isFalse);
    device.sync.dispose();
  });
}
