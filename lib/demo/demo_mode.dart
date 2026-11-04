// Qué hace: Modos de demostración y reloj de pruebas: cargan escenarios en memoria,
//   sin tocar Firebase ni los datos reales.
// Usado por: main.dart
// Depende de: demo/month_scenario.dart, demo/week_scenario.dart,
//   models/daily_log.dart, services/app_settings_repository.dart,
//   services/daily_log_repository.dart, services/memory_storage.dart,
//   services/task_repository.dart, services/user_profile_repository.dart,
//   state/app_controller.dart
// Notas: Se activan con --dart-define.
import 'package:flutter/foundation.dart';

import '../models/daily_log.dart';
import '../services/app_settings_repository.dart';
import '../services/daily_log_repository.dart';
import '../services/memory_storage.dart';
import '../services/task_repository.dart';
import '../services/user_profile_repository.dart';
import '../state/app_controller.dart';
import 'month_scenario.dart';
import 'week_scenario.dart';

/// Modo demostración: `flutter run --dart-define=MOODYDO_DEMO=true`.
///
/// Carga el escenario sintético de un mes en almacenamiento EN MEMORIA. Nunca
/// escribe en el almacenamiento local real ni en Firebase, de modo que los
/// datos ficticios no se mezclan con los de una persona real. Al cerrar la
/// app los datos desaparecen.
const bool kDemoMode = bool.fromEnvironment('MOODYDO_DEMO');

/// Con `--dart-define=MOODYDO_DEMO_WEEK=true`, muestra la semana del 9 al 15 de
/// noviembre de 2026 (ver [WeekScenario]), con el reloj en su lunes por la mañana.
const bool kWeekDemo = bool.fromEnvironment('MOODYDO_DEMO_WEEK');

/// Reloj de pruebas: `--dart-define=MOODYDO_CLOCK=2026-11-11T07:00`. Solo actúa
/// fuera de una versión publicada o en demostración; avanza desde ese instante.
DateTime Function()? testClock() {
  const value = String.fromEnvironment('MOODYDO_CLOCK');
  if (kReleaseMode && !kDemoMode && !kWeekDemo) return null;
  final start = DateTime.tryParse(value) ?? (kWeekDemo ? WeekScenario.start : null);
  if (start == null) return null;
  final elapsed = Stopwatch()..start();
  return () => start.add(elapsed.elapsed);
}

/// Controlador con la semana del escenario, en memoria.
AppController createWeekDemoController(DateTime Function() clock) {
  final storage = MemoryKeyValueStorage();
  final controller = AppController(
    taskRepository: TaskRepository(storage: storage, clock: clock),
    profileRepository: UserProfileRepository(storage: storage),
    settingsRepository: AppSettingsRepository(storage: storage),
    dailyLogRepository: DailyLogRepository(storage: storage, clock: clock),
    clock: clock,
  );
  () async {
    await TaskRepository(storage: storage, clock: clock).saveTasks(WeekScenario.all());
    await UserProfileRepository(storage: storage).saveProfile(WeekScenario.profile());
    final logs = DailyLogRepository(storage: storage, clock: clock);
    for (final log in WeekScenario.dailyLogs()) {
      await logs.save(log);
    }
    await logs.save(DailyLog(dateKey: DailyLog.keyFor(clock()), energy: 72, updatedAt: clock()));
    await controller.load();
    await controller.reportEnergy(72);
  }();
  return controller;
}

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
