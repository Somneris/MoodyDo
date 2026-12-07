// Qué hace: Carga el escenario de un mes en la cuenta designada, de forma repetible
//   y con la sesión del propio usuario.
// Usado por: pantallas/cuenta/componentes/cargar_demostracion.dart
// Depende de: demostracion/escenario_de_una_semana.dart,
//   estado/controlador_de_la_app.dart, modelos/perfil.dart,
//   servicios/almacenamiento_en_memoria.dart, servicios/guardar_actividades.dart,
//   servicios/guardar_ajustes.dart, servicios/guardar_perfil.dart,
//   servicios/guardar_registros_diarios.dart,
//   sincronizacion/contrato_de_la_nube.dart
import '../modelos/perfil.dart';
import '../servicios/guardar_ajustes.dart';
import '../servicios/guardar_registros_diarios.dart';
import '../servicios/almacenamiento_en_memoria.dart';
import '../servicios/guardar_actividades.dart';
import '../servicios/guardar_perfil.dart';
import '../estado/controlador_de_la_app.dart';
import '../sincronizacion/contrato_de_la_nube.dart';
import 'escenario_de_una_semana.dart';

/// Cuenta autorizada para recibir la demo. Se fija al compilar:
/// `--dart-define=MOODYDO_DEMO_ACCOUNT=correo@ejemplo.com`. Sin este valor la
/// opción no aparece. No contiene credenciales: la carga usa la sesión del
/// propio usuario y las reglas normales de Firestore.
const String kDemoAccount = String.fromEnvironment('MOODYDO_DEMO_ACCOUNT');

class DemoSeedReport {
  int tasksWritten = 0;
  int tasksSkippedNewer = 0;
  int logsWritten = 0;
  int logsSkippedExisting = 0;
  bool profileWritten = false;
  String profileNote = '';

  String get summary =>
      'Tareas cargadas: $tasksWritten (omitidas por existir una versión más nueva: $tasksSkippedNewer). '
      'Registros diarios cargados: $logsWritten (omitidos porque ese día ya tenía registro: $logsSkippedExisting). '
      'Perfil: $profileNote.';
}

/// Carga repetible de los datos de demostración en UNA cuenta designada.
///
/// - Genera el escenario sintético de un mes en memoria (mismo generador que
///   las pruebas y el modo demo) y asigna ids estables `demo-<n>`: repetir la
///   carga reemplaza los mismos documentos y nunca los duplica.
/// - No toca documentos con otros ids (datos reales del usuario).
/// - El perfil solo se escribe si la cuenta todavía no tiene uno.
/// - Un registro diario solo se escribe si ese día no tenía registro.
class DemoSeeder {
  DemoSeeder({required this.remote, DateTime Function()? clock, this.allowedAccount = kDemoAccount})
    : _clock = clock ?? DateTime.now;

  final RemoteStore remote;
  final DateTime Function() _clock;

  /// Cuenta autorizada (por defecto la fijada al compilar).
  final String allowedAccount;

  static bool isAllowed(String? email, {String allowed = kDemoAccount}) =>
      allowed.isNotEmpty &&
      email != null &&
      email.trim().toLowerCase() == allowed.trim().toLowerCase();

  Future<DemoSeedReport> seed({required String uid, required String? email}) async {
    if (!isAllowed(email, allowed: allowedAccount)) {
      throw StateError('Esta cuenta no está designada para la demo.');
    }
    final report = DemoSeedReport();
    // La semana de prueba: la misma con la que se probó la app a mano.
    final storage = MemoryKeyValueStorage();
    await TaskRepository(storage: storage).saveTasks(WeekScenario.all());
    await UserProfileRepository(storage: storage).saveProfile(WeekScenario.profile());
    final logs = DailyLogRepository(storage: storage);
    for (final log in WeekScenario.dailyLogs()) {
      await logs.save(log);
    }
    final controller = AppController(
      taskRepository: TaskRepository(storage: storage),
      profileRepository: UserProfileRepository(storage: storage),
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: logs,
    );
    await controller.load();

    final stamp = _clock().millisecondsSinceEpoch;
    final tasks = controller.tasks.toList()
      ..sort((a, b) => (a.updatedAt ?? DateTime(0)).compareTo(b.updatedAt ?? DateTime(0)));
    for (var i = 0; i < tasks.length; i++) {
      final json = Map<String, Object?>.of(tasks[i].toJson())..['id'] = 'demo-$i';
      final written = await remote.upsertTaskIfNewer(uid, json, stamp);
      written ? report.tasksWritten++ : report.tasksSkippedNewer++;
    }

    final existingLogs = {
      for (final log in await remote.fetchDailyLogs(uid, 0)) '${log.data['dateKey']}',
    };
    for (final log in controller.dailyLogs) {
      if (existingLogs.contains(log.dateKey)) {
        report.logsSkippedExisting++;
        continue;
      }
      await remote.upsertDailyLogIfNewer(uid, log.toJson(), stamp);
      report.logsWritten++;
    }

    final remoteProfile = await remote.fetchProfile(uid);
    final profileComplete = remoteProfile != null &&
        UserProfile.fromJson(remoteProfile.data).hasCompletedOnboarding;
    if (profileComplete) {
      report.profileNote = 'se conservó el perfil existente de la cuenta';
    } else {
      await remote.upsertProfileIfNewer(uid, controller.profile.toJson(), stamp);
      report
        ..profileWritten = true
        ..profileNote = 'se cargó el perfil de demostración';
    }
    controller.dispose();
    return report;
  }
}
