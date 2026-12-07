// Cubre: invitado y cuenta, aislamiento de datos, migración y registro diario.
import 'package:moodydo/demostracion/escenario_de_una_semana.dart';
import 'package:moodydo/sincronizacion/sincronizar.dart';
import 'dart:async';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/demostracion/cargar_datos_de_prueba.dart';
import 'package:moodydo/modelos/registro_diario.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/interprete_de_texto.dart';
import 'package:moodydo/servicios/almacenamiento_por_cuenta.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';
import 'package:moodydo/estado/controlador_de_sesion.dart';
import 'package:moodydo/sincronizacion/traer_datos_de_invitado.dart';
import 'package:moodydo/sincronizacion/contrato_de_la_nube.dart';

import 'support/fakes.dart';
import 'support/memory_storage.dart';

UserProfile _onboarded() => UserProfile(
  categories: CategoryRules.defaults(),
  usualAvailability: [
    WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: 9 * 60, endMinuteOfDay: 18 * 60),
  ],
  onboardingCompletedAt: DateTime(2026, 10, 1),
);

void main() {
  var clock = DateTime(2026, 10, 19, 8);
  setUp(() => clock = DateTime(2026, 10, 19, 8));

  Future<(SessionController, AppController)> start(
    MemoryStorage device, {
    FakeRemote? remote,
    FakeIdentity? identity,
  }) async {
    final session = SessionController(
      device: device,
      backend: remote == null ? null : fakeBackend(remote, identity ?? FakeIdentity()),
      clock: () => clock,
    );
    await session.init();
    if (session.phase == SessionPhase.welcome) await session.continueAsGuest();
    final controller = session.buildController();
    await controller.load();
    return (session, controller);
  }

  group('modo invitado', () {
    test('persists locally across restarts and never writes to Firestore', () async {
      final device = MemoryStorage();
      final remote = FakeRemote();
      final (session, controller) = await start(device, remote: remote);
      expect(session.isGuest, isTrue);
      expect(controller.sync, isNull);

      await controller.completeOnboarding(_onboarded());
      await controller.addTask(Task(id: null, title: 'Invitado'));
      await controller.saveDailyCheckIn(energy: 70);

      final (restarted, again) = await start(device, remote: remote);
      expect(restarted.isGuest, isTrue, reason: 'recuerda el modo invitado');
      expect(again.tasks.single.title, 'Invitado');
      expect(again.profile.hasCompletedOnboarding, isTrue);
      expect(again.todayLog!.energy, 70);
      expect(remote.totalWrites, 0);
      controller.dispose();
      again.dispose();
    });

    test('first launch shows welcome until a mode is chosen', () async {
      final session = SessionController(device: MemoryStorage(), clock: () => clock);
      await session.init();
      expect(session.phase, SessionPhase.welcome);
      await session.continueAsGuest();
      expect(session.phase, SessionPhase.active);
    });

    test('data saved before scopes existed is kept as guest data', () async {
      final device = MemoryStorage();
      final legacy = TaskRepository(storage: device);
      await legacy.addTask(Task(id: null, title: 'Antigua'));
      final (_, controller) = await start(device);
      expect(controller.tasks.single.title, 'Antigua');
      expect(device.values[TaskRepository.storageKey], isNotNull, reason: 'no se borran los datos previos');
      controller.dispose();
    });
  });

  group('correo y Google', () {
    Future<SessionController> open(FakeIdentity identity, {MemoryStorage? device, FakeRemote? remote}) async {
      final session = SessionController(device: device ?? MemoryStorage(), backend: fakeBackend(remote ?? FakeRemote(), identity), clock: () => clock);
      await session.init();
      return session;
    }

    test('a new account waits for its email to be confirmed', () async {
      final identity = FakeIdentity()..verifies = true;
      final device = MemoryStorage();
      final session = await open(identity, device: device);
      await session.register('n@prueba.co', 'secreto1', name: 'Nueva');
      expect(session.phase, SessionPhase.verify);
      expect(await session.checkVerified(), isFalse);
      await session.resendVerification();
      expect(identity.verificationsSent, 1);
      expect((await open(identity, device: device)).phase, SessionPhase.verify, reason: 'cerrar la app no la salta');
      identity.verified = true;
      expect(await session.checkVerified(), isTrue);
      expect(session.phase, SessionPhase.active);
      final controller = session.buildController();
      await controller.load();
      expect(controller.needsOnboarding, isTrue);
      expect(controller.displayName, 'Nueva');
      controller.dispose();
    });

    test('an account with data that confirms its email downloads it instead of starting over', () async {
      final remote = FakeRemote();
      final identity = FakeIdentity();
      final first = await open(identity, remote: remote);
      await first.register('v@prueba.co', 'secreto1');
      final a = first.buildController();
      await a.load();
      await a.completeOnboarding(_onboarded());
      await a.sync!.flush();
      a.dispose();

      final other = FakeIdentity()
        ..accounts.addAll(identity.accounts)
        ..verifies = true;
      final second = await open(other, remote: remote);
      await second.signIn('v@prueba.co', 'secreto1');
      expect(second.phase, SessionPhase.verify);
      other.verified = true;
      expect(await second.checkVerified(), isTrue);
      final b = second.buildController();
      final asked = <bool>[];
      b.addListener(() => asked.add(b.needsOnboarding));
      await b.load();
      expect(b.needsOnboarding, isFalse);
      expect(b.awaitingAccountData, isTrue, reason: 'espera sus datos');
      for (var i = 0; i < 50 && b.awaitingAccountData; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(b.profile.hasCompletedOnboarding, isTrue);
      expect(asked, isNot(contains(true)), reason: 'nunca pasa por la configuración');
      b.dispose();
    });

    test('using another email removes the unconfirmed account', () async {
      final identity = FakeIdentity()..verifies = true;
      final session = await open(identity);
      await session.register('mal@prueba.co', 'secreto1');
      await session.cancelVerification();
      expect(session.phase, SessionPhase.welcome);
      expect(identity.accounts, isEmpty);
    });

    test('Google creates the account without confirming and remembers its email', () async {
      final identity = FakeIdentity();
      final session = await open(identity);
      expect(await session.signInWithGoogle(), isNull, reason: 'se cerró la ventana');
      expect(session.phase, SessionPhase.welcome);
      identity.googleAccount = const AuthUser(uid: 'g1', email: 'G@prueba.co', name: 'Gina', google: true, isNew: true);
      expect(await session.signInWithGoogle(confirmNew: (_) async => false), isNull, reason: 'no quiso crearla');
      expect(session.phase, SessionPhase.welcome);
      expect(identity.currentUser, isNull);
      expect(await session.signInWithGoogle(confirmNew: (_) async => true), isTrue);
      expect(session.phase, SessionPhase.active);
      expect(session.usesGoogle, isTrue);
      expect(await session.isGoogleEmail('g@prueba.co'), isTrue);
      expect(await session.isGoogleEmail('otra@prueba.co'), isFalse);

      // Al eliminarla no queda nada; con la misma cuenta se empieza de cero.
      final controller = session.buildController();
      await controller.load();
      await controller.completeOnboarding(_onboarded());
      await controller.addTask(Task(id: null, title: 'Vieja'));
      await session.deleteAccount(sync: controller.sync);
      controller.dispose();
      expect(await session.isGoogleEmail('g@prueba.co'), isFalse);
      identity.googleAccount = const AuthUser(uid: 'g2', email: 'G@prueba.co', google: true, isNew: true);
      expect(await session.signInWithGoogle(), isTrue, reason: 'la crea otra vez');
      final again = session.buildController();
      await again.load();
      expect(again.tasks, isEmpty);
      expect(again.needsOnboarding, isTrue);
      again.dispose();
    });

    test('an email account links Google and keeps its password and data', () async {
      final session = await open(FakeIdentity());
      await session.register('l@prueba.co', 'secreto1');
      final uid = session.uid;
      expect(session.googleLinked, isFalse);
      expect(await session.linkGoogle(), isTrue);
      expect(session.googleLinked, isTrue);
      expect(session.usesGoogle, isFalse, reason: 'sigue teniendo contraseña');
      expect(session.uid, uid);
    });

    test('after signing in on a new phone the information is announced', () async {
      final remote = FakeRemote();
      final identity = FakeIdentity();
      final first = await open(identity, remote: remote);
      await first.register('d@prueba.co', 'secreto1');
      final a = first.buildController();
      await a.load();
      await a.completeOnboarding(_onboarded());
      await a.sync!.flush();
      a.dispose();

      final second = await open(FakeIdentity()..accounts.addAll(identity.accounts), remote: remote);
      await second.signIn('d@prueba.co', 'secreto1');
      final b = second.buildController();
      final loading = <bool>[];
      b.addListener(() => loading.add(b.loadingAccountData));
      await b.load();
      for (var i = 0; i < 50 && !b.accountDataLoaded; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(loading, contains(true));
      expect(b.accountDataLoaded, isTrue);
      expect(b.loadingAccountData, isFalse);
      b.dismissAccountDataLoaded();
      expect(b.accountDataLoaded, isFalse);
      b.dispose();
    });

    test('without network nothing is attempted and it syncs when it comes back', () async {
      final network = StreamController<bool>.broadcast(sync: true);
      final remote = FakeRemote();
      final session = SessionController(device: MemoryStorage(), backend: fakeBackend(remote, FakeIdentity()), clock: () => clock, online: () => network.stream);
      await session.init();
      await session.register('r@prueba.co', 'secreto1');
      final controller = session.buildController();
      await controller.load();
      await controller.sync!.flush();
      network.add(false);
      expect(controller.syncState!.phase, SyncPhase.offline);
      await controller.addTask(Task(id: null, title: 'Sin red'));
      expect(controller.syncState!.pending, greaterThan(0));
      network.add(true);
      expect(await controller.sync!.flush(), isTrue);
      expect(controller.syncState!.phase, SyncPhase.synced);
      controller.dispose();
      await network.close();
    });
  });

  group('cuentas', () {
    test('register, sign out and sign in keep each account isolated', () async {
      final device = MemoryStorage();
      final remote = FakeRemote();
      final identity = FakeIdentity();
      final session = SessionController(device: device, backend: fakeBackend(remote, identity), clock: () => clock);
      await session.init();

      await session.register('a@prueba.co', 'secreto1');
      final a = session.buildController();
      await a.load();
      await a.addTask(Task(id: null, title: 'De A'));
      await a.sync!.flush();
      a.dispose();

      await session.signOut();
      expect(session.phase, SessionPhase.welcome);
      await session.register('b@prueba.co', 'secreto2');
      final b = session.buildController();
      await b.load();
      expect(b.tasks, isEmpty, reason: 'B no ve los datos de A');
      b.dispose();

      await session.signOut();
      await session.signIn('a@prueba.co', 'secreto1');
      final aAgain = session.buildController();
      await aAgain.load();
      expect(aAgain.tasks.single.title, 'De A');
      final uidA = session.uid!;
      expect(remote.tasks[uidA]!.values.single['title'], 'De A');
      expect(remote.tasks.keys.where((uid) => uid != uidA).every((uid) => remote.tasks[uid]!.isEmpty), isTrue);
      aAgain.dispose();
    });

    group('C&A10: eliminar la cuenta', () {
      test('with the right password it deletes the cloud, this device and the user', () async {
        final device = MemoryStorage();
        final remote = FakeRemote();
        final identity = FakeIdentity();
        final session = SessionController(device: device, backend: fakeBackend(remote, identity), clock: () => clock);
        await session.init();
        await session.register('borrar@prueba.co', 'secreto1');
        final uid = session.uid!;
        final controller = session.buildController();
        await controller.load();
        await controller.completeOnboarding(_onboarded());
        await controller.addTask(Task(id: null, title: 'Se va'));
        await controller.saveDailyCheckIn(energy: 70);
        await controller.sync!.flush();
        // Un invitado en el mismo teléfono no se toca.
        await device.write('guest/moodydo.tasks.v1', '[]');
        expect(remote.tasks[uid], isNotEmpty);
        expect(device.values.keys.any((k) => k.startsWith('user/$uid/')), isTrue);

        await session.deleteAccount(password: 'secreto1', sync: controller.sync);
        controller.dispose();

        expect(session.phase, SessionPhase.welcome);
        expect(remote.tasks[uid], isNull, reason: 'sin tareas en la nube');
        expect(remote.logs[uid], isNull);
        expect(remote.users[uid], isNull, reason: 'sin perfil en la nube');
        expect(identity.accounts.containsKey('borrar@prueba.co'), isFalse, reason: 'el usuario ya no existe');
        expect(device.values.keys.where((k) => k.startsWith('user/$uid/')), isEmpty, reason: 'nada en el dispositivo');
        expect(device.values['guest/moodydo.tasks.v1'], '[]');
        await expectLater(session.signIn('borrar@prueba.co', 'secreto1'), throwsA(isA<IdentityException>()));
      });

      test('a wrong password or no connection deletes nothing and the account stays', () async {
        final device = MemoryStorage();
        final remote = FakeRemote();
        final identity = FakeIdentity();
        final session = SessionController(device: device, backend: fakeBackend(remote, identity), clock: () => clock);
        await session.init();
        await session.register('queda@prueba.co', 'secreto1');
        final uid = session.uid!;
        final controller = session.buildController();
        await controller.load();
        await controller.addTask(Task(id: null, title: 'Se queda'));
        await controller.sync!.flush();

        await expectLater(session.deleteAccount(password: 'otra', sync: controller.sync), throwsA(isA<IdentityException>()));
        expect(remote.tasks[uid], isNotEmpty);
        expect(identity.accounts.containsKey('queda@prueba.co'), isTrue);

        remote.offline = true;
        await expectLater(
          session.deleteAccount(password: 'secreto1', sync: controller.sync),
          throwsA(isA<IdentityException>().having((e) => e.code, 'code', 'delete-failed')),
        );
        expect(identity.accounts.containsKey('queda@prueba.co'), isTrue, reason: 'la cuenta sigue activa');
        expect(session.phase, SessionPhase.active);
        expect(device.values.keys.any((k) => k.startsWith('user/$uid/')), isTrue, reason: 'los datos locales siguen');

        // La sincronización vuelve después del intento fallido.
        remote.offline = false;
        await controller.addTask(Task(id: null, title: 'Después'));
        expect(await controller.sync!.flush(), isTrue);
        controller.dispose();
      });

      test('a guest deletes only the data on this device', () async {
        final device = MemoryStorage();
        final (session, controller) = await start(device);
        await controller.addTask(Task(id: null, title: 'Invitado'));
        await device.write('user/otro/moodydo.tasks.v1', '[]');
        await session.deleteAccount();
        controller.dispose();
        expect(session.phase, SessionPhase.welcome);
        expect(device.values.keys.where((k) => k.startsWith('guest/')), isEmpty);
        expect(device.values['user/otro/moodydo.tasks.v1'], '[]', reason: 'otras cuentas no se tocan');
      });
    });

    test('the name asked at registration is stored in the synced profile and editable', () async {
      final remote = FakeRemote();
      final session = SessionController(device: MemoryStorage(), backend: fakeBackend(remote, FakeIdentity()), clock: () => clock);
      await session.init();
      await session.register('n@prueba.co', 'secreto1', name: 'Laura');
      final controller = session.buildController();
      await controller.load();
      expect(controller.displayName, 'Laura');
      await controller.setDisplayName('Laura M.');
      await controller.sync!.flush();
      final uid = session.uid!;
      expect((remote.users[uid]!['profile'] as Map)['displayName'], 'Laura M.');
      controller.dispose();
    });

    group('cuándo aparece el cuestionario', () {
      Future<void> settle(AppController controller) async {
        for (var i = 0; i < 100 && controller.awaitingAccountData; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      }

      /// Cuenta ya configurada en otro dispositivo, con la sesión cerrada.
      Future<(FakeRemote, FakeIdentity)> configuredAccount() async {
        final remote = FakeRemote();
        final identity = FakeIdentity();
        final first = SessionController(device: MemoryStorage(), backend: fakeBackend(remote, identity), clock: () => clock);
        await first.init();
        await first.register('c@prueba.co', 'secreto1');
        final controller = first.buildController();
        await controller.load();
        await controller.completeOnboarding(_onboarded());
        await controller.sync!.flush();
        controller.dispose();
        await first.signOut();
        return (remote, identity);
      }

      test('a new account goes straight to it, without waiting for a download', () async {
        final session = SessionController(device: MemoryStorage(), backend: fakeBackend(FakeRemote(), FakeIdentity()), clock: () => clock);
        await session.init();
        await session.register('nueva@prueba.co', 'secreto1');
        final controller = session.buildController();
        await controller.load();
        expect(controller.awaitingAccountData, isFalse);
        expect(controller.needsOnboarding, isTrue);
        controller.dispose();
      });

      test('signing in on a new device waits for the data and goes Home', () async {
        final (remote, identity) = await configuredAccount();
        final session = SessionController(device: MemoryStorage(), backend: fakeBackend(remote, identity), clock: () => clock);
        await session.init();
        await session.signIn('c@prueba.co', 'secreto1');
        final controller = session.buildController();
        await controller.load();
        expect(controller.needsOnboarding, isFalse, reason: 'nunca se pregunta mientras se descarga');
        await settle(controller);
        expect(controller.awaitingAccountData, isFalse);
        expect(controller.profile.hasCompletedOnboarding, isTrue);
        expect(controller.needsOnboarding, isFalse);
        controller.dispose();
      });

      test('signing in without connection does not ask for what may already exist', () async {
        final (remote, identity) = await configuredAccount();
        final session = SessionController(device: MemoryStorage(), backend: fakeBackend(remote, identity), clock: () => clock);
        await session.init();
        await session.signIn('c@prueba.co', 'secreto1');
        remote.offline = true;
        final controller = session.buildController();
        await controller.load();
        await settle(controller);
        expect(controller.awaitingAccountData, isFalse);
        expect(controller.needsOnboarding, isFalse);
        controller.dispose();
      });

      test('an old profile without the new answers is not forced through it', () async {
        final (_, controller) = await start(MemoryStorage());
        await controller.completeOnboarding(UserProfile(onboardingCompletedAt: DateTime(2026, 1, 1)));
        expect(controller.needsOnboarding, isFalse);
        expect(controller.canCompletePreferences, isTrue, reason: 'Perfil lo ofrece sin obligar');
        controller.dispose();
      });
    });

    test('wrong password and password reset report clear results', () async {
      final identity = FakeIdentity();
      final session = SessionController(
        device: MemoryStorage(),
        backend: fakeBackend(FakeRemote(), identity),
        clock: () => clock,
      );
      await session.init();
      await session.register('c@prueba.co', 'secreto1');
      await session.signOut();
      await expectLater(session.signIn('c@prueba.co', 'otra-clave'), throwsA(isA<Object>()));
      expect(session.phase, SessionPhase.welcome);
      await session.sendPasswordReset('c@prueba.co');
      expect(identity.resetRequests, ['c@prueba.co']);
    });
  });

  group('migración del invitado', () {
    test('merges guest data into the account once, without duplicates, and keeps the guest copy', () async {
      final device = MemoryStorage();
      final remote = FakeRemote();
      final identity = FakeIdentity();
      final (session, guest) = await start(device, remote: remote, identity: identity);
      await guest.completeOnboarding(_onboarded());
      await guest.addTask(Task(id: null, title: 'Tarea de invitado'));
      await guest.saveDailyCheckIn(energy: 65);
      guest.dispose();

      await session.register('d@prueba.co', 'secreto1');
      expect(session.pendingMigration, isTrue);
      final account = session.buildController();
      await account.load();
      final report = await session.migrateGuest(account);
      expect(report.tasksAdded, 1);
      expect(report.verifiedRemote, isTrue);
      expect(account.tasks.single.title, 'Tarea de invitado');
      expect(account.profile.hasCompletedOnboarding, isTrue);
      expect(account.todayLog!.energy, 65);
      final uid = session.uid!;
      expect(remote.tasks[uid]!.length, 1);
      expect(remote.logs[uid]!.length, 1);

      // Repetir no duplica.
      final again = await GuestMigration(
        device: device,
        targetTasks: account.taskRepository,
        targetProfiles: account.profileRepository,
        targetLogs: account.dailyLogRepository,
        sync: account.sync,
      ).run(uid: uid);
      expect(again.tasksAdded, 0);
      expect(account.taskRepository.loadTasks(), completion(hasLength(1)));
      expect(remote.tasks[uid]!.length, 1);

      // La copia de invitado sigue intacta hasta confirmar el borrado.
      final guestTasks = await TaskRepository(storage: ScopedStorage(device, const DataScope.guest())).loadTasks();
      expect(guestTasks.single.title, 'Tarea de invitado');
      expect(await GuestMigration.hasPendingGuestData(device, uid), isFalse);
      account.dispose();
    });

    test('an existing account profile is kept unless the user chooses the guest one', () async {
      final device = MemoryStorage();
      final remote = FakeRemote();
      final identity = FakeIdentity();
      final (session, guest) = await start(device, remote: remote, identity: identity);
      await guest.completeOnboarding(_onboarded().copyWith(preferredFocusMinutes: 25));
      guest.dispose();

      await session.register('e@prueba.co', 'secreto1');
      final account = session.buildController();
      await account.load();
      await account.completeOnboarding(_onboarded().copyWith(preferredFocusMinutes: 90));
      await session.migrateGuest(account);
      expect(account.profile.preferredFocusMinutes, 90);
      account.dispose();
    });
  });

  group('registro diario', () {
    test('asks once per local day and never duplicates the day', () async {
      final device = MemoryStorage();
      final (_, controller) = await start(device);
      await controller.completeOnboarding(_onboarded());
      expect(controller.needsDailyCheckIn, isTrue);
      await controller.saveDailyCheckIn(energy: 50, mood: DailyMood.neutral);
      await controller.saveDailyCheckIn(energy: 80);
      expect(controller.needsDailyCheckIn, isFalse);
      expect(controller.dailyLogs, hasLength(1));
      expect(controller.todayLog!.energy, 80);
      expect(controller.todayLog!.mood, isNull);
      expect(controller.morningEnergy, 80, reason: 'la energía de la mañana es el punto de partida');

      clock = DateTime(2026, 10, 20, 7);
      expect(controller.needsDailyCheckIn, isTrue, reason: 'nuevo día local');
      await controller.skipDailyCheckIn();
      expect(controller.needsDailyCheckIn, isFalse);
      expect(controller.dailyLogs, hasLength(2));
      controller.dispose();
    });
  });

  group('tareas y eventos', () {
    test('tasks can exist without date, time or duration; events need date and time', () async {
      final (_, controller) = await start(MemoryStorage());
      expect((await controller.addTask(Task(id: null, title: 'Libre'))).ok, isTrue);
      final event = await controller.addTask(Task(id: null, title: 'Reunión', type: TaskType.event));
      expect(event.ok, isFalse);
      expect(event.message, contains('fecha y hora'));
      final dated = await controller.addTask(
        Task(id: null, title: 'Reunión', type: TaskType.event, scheduledDate: DateTime(2026, 10, 20), scheduledHour: 9),
      );
      expect(dated.ok, isTrue);
      expect(controller.tasks.map((t) => t.title), ['Libre', 'Reunión']);
      expect(controller.tasks.first.durationMinutes, isNull, reason: 'sin duración no se inventa una');
      controller.dispose();
    });

    test('the interpreter keeps the deadline apart from the scheduled date', () {
      final interpreter = InputInterpreterService(clock: () => DateTime(2026, 10, 19, 8));
      final task = interpreter.interpret('Entregar informe antes del viernes');
      expect(task.type, TaskType.task);
      expect(task.deadline, isNotNull);
      expect(task.deadline!.weekday, DateTime.friday);
      expect(task.scheduledDate, isNull, reason: 'la fecha límite no es el horario programado');
    });

    test('pending tasks: unscheduled ones and the overdue ones from a past day', () async {
      final (_, controller) = await start(MemoryStorage());
      await controller.addTask(Task(id: null, title: 'Sin fecha'));
      await controller.addTask(Task(id: null, title: 'Mañana', scheduledDate: DateTime(2026, 10, 20)));
      await controller.addTask(Task(id: null, title: 'Vencida', deadline: DateTime(2026, 10, 18)));
      expect(controller.unscheduledTasks.map((t) => t.title), contains('Sin fecha'));
      expect(controller.tasks.where(controller.isPastDue).map((t) => t.title), ['Vencida']);
      controller.dispose();
    });
  });

  group('demo', () {
    test('only the designated account is allowed', () {
      // Sin --dart-define=MOODYDO_DEMO_ACCOUNT ninguna cuenta está habilitada.
      expect(DemoSeeder.isAllowed('cualquiera@prueba.co'), kDemoAccount.isNotEmpty && kDemoAccount == 'cualquiera@prueba.co');
      expect(DemoSeeder.isAllowed(null), isFalse);
    });

    test('seeding is repeatable, limited to the account and preserves real data', () async {
      final remote = FakeRemote();
      await remote.upsertTaskIfNewer('demo-uid', {'id': 'real-1', 'title': 'Dato real'}, 1);
      final seeder = DemoSeeder(
        remote: remote,
        clock: () => DateTime(2026, 10, 22, 9),
        allowedAccount: 'demo@prueba.co',
      );
      await expectLater(seeder.seed(uid: 'otra', email: 'otra@prueba.co'), throwsStateError);
      expect(remote.tasks['otra'], isNull);

      final first = await seeder.seed(uid: 'demo-uid', email: 'demo@prueba.co');
      final countAfterFirst = remote.tasks['demo-uid']!.length;
      // La cuenta de demostración recibe la semana de prueba completa.
      expect(first.tasksWritten, greaterThanOrEqualTo(WeekScenario.all().length), reason: 'las rutinas se vuelven actividades al cargar');
      expect(first.profileWritten, isTrue);
      expect(first.logsWritten, greaterThanOrEqualTo(WeekScenario.dailyLogs().length));

      final second = await seeder.seed(uid: 'demo-uid', email: 'demo@prueba.co');
      expect(remote.tasks['demo-uid']!.length, countAfterFirst, reason: 'sin duplicados');
      expect(second.logsWritten, 0);
      expect(second.logsSkippedExisting, first.logsWritten);
      expect(second.profileWritten, isFalse, reason: 'no sobrescribe el perfil existente');
      expect(remote.tasks['demo-uid']!['real-1']!['title'], 'Dato real');
      expect(
        remote.tasks['demo-uid']!.keys.where((id) => id != 'real-1').every((id) => id.startsWith('demo-')),
        isTrue,
      );
    });
  });
}
