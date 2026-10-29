import 'package:flutter/foundation.dart';

import '../services/app_settings_repository.dart';
import '../services/daily_log_repository.dart';
import '../services/memory_storage.dart';
import '../services/task_repository.dart';
import '../services/user_profile_repository.dart';
import '../state/app_controller.dart';
import 'month_scenario.dart';

/// Modo demostración: `flutter run --dart-define=MOODYDO_DEMO=true`.
///
/// Carga el escenario sintético de un mes en almacenamiento EN MEMORIA. Nunca
/// escribe en el almacenamiento local real ni en Firebase, de modo que los
/// datos ficticios no se mezclan con los de una persona real. Al cerrar la
/// app los datos desaparecen.
const bool kDemoMode = bool.fromEnvironment('MOODYDO_DEMO');

AppController createDemoController() {
  DateTime? simulated;
  DateTime clock() => simulated ?? DateTime.now();
  final storage = MemoryKeyValueStorage();
  final controller = AppController(
    taskRepository: TaskRepository(storage: storage, clock: clock),
    profileRepository: UserProfileRepository(storage: storage),
    settingsRepository: AppSettingsRepository(storage: storage),
    dailyLogRepository: DailyLogRepository(storage: storage, clock: clock),
    clock: clock,
  );
  () async {
    await controller.load();
    try {
      await MonthScenario().run(
        controller,
        today: DateTime.now(),
        setClock: (value) => simulated = value,
      );
    } catch (error, stack) {
      debugPrint('No se pudo generar el escenario demo: $error\n$stack');
    }
    simulated = null;
    await controller.setDisplayName('Santiago');
    await controller.reportEnergy(72);
  }();
  return controller;
}
