// Cubre: la sincronización: sin conexión, cola tras reiniciar, sin duplicados, dos
// dispositivos y borrados.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/modelos/registro_diario.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/almacenamiento_por_cuenta.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/sincronizacion/sincronizar.dart';

import 'support/fakes.dart';
import 'support/memory_storage.dart';

/// Un dispositivo con la sesión de [uid] (almacenamiento con ámbito).
class Device {
  Device(this.remote, {this.uid = 'u1', MemoryStorage? storage})
    : device = storage ?? MemoryStorage();

  final FakeRemote remote;
  final String uid;
  final MemoryStorage device;
  DateTime now = DateTime(2026, 10, 19, 8);
  late final scoped = ScopedStorage(device, DataScope.user(uid));
  late final tasks = TaskRepository(storage: scoped, clock: () => now);
  late final profiles = UserProfileRepository(storage: scoped, clock: () => now);
  late final logs = DailyLogRepository(storage: scoped, clock: () => now);
  late final sync = SyncService(
    uid: uid,
    tasks: tasks,
    profiles: profiles,
    dailyLogs: logs,
    storage: scoped,
    remote: remote,
    clock: () => now,
  );

  /// Recrea repositorios y servicio sobre el mismo almacenamiento (reinicio).
  Device restart() => Device(remote, uid: uid, storage: device)..now = now;

  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    await sync.syncNow();
  }
}

/// Como las reglas de Firestore: rechaza un documento.
class _RejectingRemote extends FakeRemote {
  bool accept = false;

  @override
  Future<bool> upsertTaskIfNewer(String uid, Map<String, Object?> task, int updatedAtMs) {
    if (!accept && task['title'] == 'Rechazada') throw StateError('permission-denied');
    return super.upsertTaskIfNewer(uid, task, updatedAtMs);
  }
}

Task _draft(String title) => Task(id: null, title: title, durationMinutes: 30);

void main() {
  test('remembers the last successful sync after a restart, even offline', () async {
    final remote = FakeRemote();
    final device = Device(remote);
    await device.sync.start();
    expect(device.sync.state.lastSyncedAt, DateTime(2026, 10, 19, 8));
    device.sync.dispose();

    remote.offline = true;
    final restarted = device.restart()..now = DateTime(2026, 10, 19, 12);
    await restarted.sync.start();
    expect(restarted.sync.state.phase, SyncPhase.offline);
    expect(restarted.sync.state.lastSyncedAt, DateTime(2026, 10, 19, 8), reason: 'se conserva la última conocida');
    restarted.sync.dispose();
  });

  test('works offline, keeps the queue across restarts and uploads later', () async {
    final remote = FakeRemote()..offline = true;
    final device = Device(remote);
    await device.sync.start();
    expect(device.sync.state.phase, SyncPhase.offline);

    await device.tasks.addTask(_draft('Sin red 1'));
    await device.tasks.addTask(_draft('Sin red 2'));
    await device.settle();
    expect(device.sync.state.pending, 2);
    expect(remote.tasks['u1'] ?? {}, isEmpty);
    device.sync.dispose();

    final restarted = device.restart();
    expect((await restarted.tasks.loadTasks()).map((t) => t.title), ['Sin red 1', 'Sin red 2']);
    remote.offline = false;
    await restarted.sync.start();
    expect(restarted.sync.state.phase, SyncPhase.synced);
    expect(restarted.sync.state.pending, 0);
    expect(remote.tasks['u1']!.length, 2);
    restarted.sync.dispose();
  });

  test('a rejected document does not stop the rest and is retried', () async {
    final remote = _RejectingRemote();
    final device = Device(remote);
    await device.sync.start();
    await device.tasks.addTask(_draft('Rechazada'));
    await device.tasks.addTask(_draft('Buena'));
    await device.settle();
    expect(remote.tasks['u1']!.values.map((t) => t['title']), ['Buena'], reason: 'lo demás sí sube');
    expect(device.sync.state.phase, SyncPhase.error);
    expect(device.sync.state.pending, 1, reason: 'la rechazada sigue en la cola');
    remote.accept = true;
    await device.settle();
    expect(device.sync.state.phase, SyncPhase.synced);
    expect(remote.tasks['u1']!.length, 2);
    device.sync.dispose();
  });

  test('repeated edits of the same task produce a single remote document', () async {
    final remote = FakeRemote()..offline = true;
    final device = Device(remote);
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

  test('two devices of the same account converge and the newest edit wins', () async {
    final remote = FakeRemote();
    final a = Device(remote);
    final b = Device(remote);
    await a.sync.start();
    final task = await a.tasks.addTask(_draft('Compartida'));
    await a.settle();

    await b.sync.start();
    expect((await b.tasks.loadTasks()).single.title, 'Compartida');

    remote.offline = true;
    a.now = DateTime(2026, 10, 19, 9);
    b.now = DateTime(2026, 10, 19, 10);
    await a.tasks.updateTask(task.copyWith(title: 'Versión A'));
    await b.tasks.updateTask(task.copyWith(title: 'Versión B'));
    remote.offline = false;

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
    final a = Device(remote);
    final b = Device(remote);
    await a.sync.start();
    final task = await a.tasks.addTask(_draft('Borrar'));
    await a.settle();
    await b.sync.start();

    a.now = DateTime(2026, 10, 19, 11);
    await a.tasks.deleteTask(task.id!);
    await a.settle();
    await b.sync.syncNow();
    expect(await b.tasks.loadTasks(), isEmpty);

    await a.tasks.mergeRemote(upserts: [task], deletions: const {});
    expect(await a.tasks.loadTasks(), isEmpty);
    a.sync.dispose();
    b.sync.dispose();
  });

  test('daily logs sync once per day without duplicates', () async {
    final remote = FakeRemote();
    final a = Device(remote);
    final b = Device(remote);
    await a.sync.start();
    final key = DailyLog.keyFor(a.now);
    await a.logs.save(DailyLog(dateKey: key, energy: 60, updatedAt: a.now));
    a.now = a.now.add(const Duration(minutes: 5));
    await a.logs.save(DailyLog(dateKey: key, energy: 75, mood: DailyMood.good, updatedAt: a.now));
    await a.settle();

    expect(remote.logs['u1']!.length, 1);
    expect(remote.logs['u1']![key]!['energy'], 75);
    await b.sync.start();
    final synced = await b.logs.loadAll();
    expect(synced.single.energy, 75);
    expect(synced.single.mood, DailyMood.good);
    a.sync.dispose();
    b.sync.dispose();
  });

  test('profile changes sync with last-writer-wins', () async {
    final remote = FakeRemote();
    final a = Device(remote);
    final b = Device(remote);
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

  test('different accounts on the same device keep separate local data', () async {
    final remote = FakeRemote();
    final storage = MemoryStorage();
    final first = Device(remote, uid: 'cuenta-a', storage: storage);
    final second = Device(remote, uid: 'cuenta-b', storage: storage);
    await first.sync.start();
    await second.sync.start();
    await first.tasks.addTask(_draft('Solo de A'));
    await second.tasks.addTask(_draft('Solo de B'));
    await first.settle();
    await second.settle();

    expect((await first.tasks.loadTasks()).map((t) => t.title), ['Solo de A']);
    expect((await second.tasks.loadTasks()).map((t) => t.title), ['Solo de B']);
    expect(remote.tasks['cuenta-a']!.values.map((t) => t['title']), ['Solo de A']);
    expect(remote.tasks['cuenta-b']!.values.map((t) => t['title']), ['Solo de B']);
    first.sync.dispose();
    second.sync.dispose();
  });
}
