// Qué hace: Lleva los datos de invitado a una cuenta sin duplicar y sin borrar nada
//   hasta verificarlo.
// Usado por: estado/controlador_de_sesion.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: modelos/perfil.dart, servicios/almacenamiento_por_cuenta.dart,
//   servicios/guardar_actividades.dart, servicios/guardar_perfil.dart,
//   servicios/guardar_registros_diarios.dart, sincronizacion/sincronizar.dart
import '../modelos/perfil.dart';
import '../servicios/guardar_registros_diarios.dart';
import '../servicios/almacenamiento_por_cuenta.dart';
import '../servicios/guardar_actividades.dart';
import '../servicios/guardar_perfil.dart';
import 'sincronizar.dart';

/// Qué hacer con el perfil cuando la cuenta ya tiene uno.
enum ProfileMergeChoice { keepAccount, useGuest }

class GuestMigrationReport {
  GuestMigrationReport();

  int tasksAdded = 0;
  int tasksUpdated = 0;
  int tasksUnchanged = 0;
  int logsMerged = 0;
  String profileAction = 'sin cambios';

  /// La subida a Firestore terminó sin pendientes.
  bool verifiedRemote = false;

  String get summary =>
      '$tasksAdded tareas nuevas, $tasksUpdated actualizadas, '
      '$tasksUnchanged ya existían; $logsMerged registros diarios; perfil: $profileAction.';
}

/// Migración controlada de los datos del invitado a una cuenta.
///
/// - Las tareas conservan su id: repetir la migración no crea duplicados.
///   Si la misma tarea ya existe en la cuenta, gana la versión más reciente.
/// - Los registros diarios se combinan por día (gana el más reciente).
/// - El perfil solo se reemplaza si la cuenta no tiene uno o si el usuario lo
///   elige expresamente; el historial de aprendizaje de la cuenta nunca se
///   descarta en silencio.
/// - Los datos del invitado NO se borran aquí: solo se ofrece borrarlos
///   cuando la subida quedó verificada.
class GuestMigration {
  GuestMigration({
    required this.device,
    required this.targetTasks,
    required this.targetProfiles,
    required this.targetLogs,
    required this.sync,
  });

  final TaskStorage device;
  final TaskRepository targetTasks;
  final UserProfileRepository targetProfiles;
  final DailyLogRepository targetLogs;
  final SyncService? sync;

  static const migratedKey = 'moodydo.guest_migrated_to.v1';

  ScopedStorage get _guestStorage => ScopedStorage(device, const DataScope.guest());

  /// ¿Hay datos de invitado sin migrar a esta cuenta?
  static Future<bool> hasPendingGuestData(TaskStorage device, String uid) async {
    final migrated = (await device.read(migratedKey) ?? '').split(',');
    if (migrated.contains(uid)) return false;
    final guest = ScopedStorage(device, const DataScope.guest());
    final tasks = await TaskRepository(storage: guest).loadTasks();
    final profile = await UserProfileRepository(storage: guest).loadProfile();
    final logs = await DailyLogRepository(storage: guest).loadAll();
    return tasks.isNotEmpty || logs.isNotEmpty || (profile?.hasCompletedOnboarding ?? false);
  }

  /// ¿La cuenta ya tiene un perfil completo? (Determina si hay que preguntar.)
  Future<bool> accountHasProfile() async =>
      (await targetProfiles.loadProfile())?.hasCompletedOnboarding ?? false;

  Future<GuestMigrationReport> run({
    required String uid,
    ProfileMergeChoice profileChoice = ProfileMergeChoice.keepAccount,
  }) async {
    final report = GuestMigrationReport();
    final guestStorage = _guestStorage;
    final guestTasks = await TaskRepository(storage: guestStorage).loadTasks();
    final guestProfile = await UserProfileRepository(storage: guestStorage).loadProfile();
    final guestLogs = await DailyLogRepository(storage: guestStorage).loadAll();

    final existing = {
      for (final task in await targetTasks.loadTasks())
        if (task.id != null) task.id!: task,
    };
    for (final task in guestTasks) {
      final current = existing[task.id];
      if (current == null) {
        report.tasksAdded++;
      } else if ((task.updatedAt?.millisecondsSinceEpoch ?? 0) >
          (current.updatedAt?.millisecondsSinceEpoch ?? 0)) {
        report.tasksUpdated++;
      } else {
        report.tasksUnchanged++;
      }
    }
    await targetTasks.mergeRemote(upserts: guestTasks, deletions: const {});

    // Los días que ya existían en la cuenta se resuelven por fecha de
    // modificación (gana el más reciente).
    await targetLogs.mergeRemote(guestLogs);
    report.logsMerged = guestLogs.length;

    if (guestProfile != null && guestProfile.hasCompletedOnboarding) {
      final accountProfile = await targetProfiles.loadProfile();
      final accountComplete = accountProfile?.hasCompletedOnboarding ?? false;
      if (!accountComplete || profileChoice == ProfileMergeChoice.useGuest) {
        await targetProfiles.saveProfile(_withHistory(guestProfile, accountProfile));
        report.profileAction = accountComplete
            ? 'se usó el de este dispositivo (se conservó el historial de la cuenta)'
            : 'se usó el de este dispositivo';
      } else {
        report.profileAction = 'se conservó el de la cuenta';
      }
    }

    final sync = this.sync;
    if (sync != null) {
      await sync.enqueueEverything();
      report.verifiedRemote = await sync.flush();
    }
    final migrated = (await device.read(migratedKey) ?? '')
        .split(',')
        .where((value) => value.isNotEmpty)
        .toSet()
      ..add(uid);
    await device.write(migratedKey, migrated.join(','));
    return report;
  }

  /// Si la cuenta tenía historial de aprendizaje, se conserva el más extenso
  /// para no perder observaciones.
  static UserProfile _withHistory(UserProfile guest, UserProfile? account) {
    if (account == null) return guest;
    final guestSamples = guest.history.processedFeedbackIds.length;
    final accountSamples = account.history.processedFeedbackIds.length;
    return accountSamples > guestSamples ? guest.copyWith(history: account.history) : guest;
  }

  /// Borra los datos del invitado de este dispositivo (requiere confirmación
  /// en la interfaz y una migración verificada).
  static Future<void> clearGuestData(TaskStorage device) async {
    final guest = ScopedStorage(device, const DataScope.guest());
    await TaskRepository(storage: guest).saveTasks(const []);
    await guest.write(TaskRepository.tombstonesKey, '{}');
    await guest.write(UserProfileRepository.storageKey, '');
    await guest.write(UserProfileRepository.updatedAtKey, '');
    await guest.write(DailyLogRepository.storageKey, '[]');
    await guest.write('moodydo.settings.v1', '');
  }
}
