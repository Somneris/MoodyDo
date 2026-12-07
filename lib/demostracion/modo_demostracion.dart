// Qué hace: Modos de demostración y reloj de pruebas: cargan escenarios en memoria,
//   sin tocar Firebase ni los datos reales.
// Usado por: main.dart
// Depende de: demostracion/escenario_de_una_semana.dart,
//   estado/controlador_de_la_app.dart, modelos/registro_diario.dart,
//   servicios/almacenamiento_en_memoria.dart, servicios/guardar_actividades.dart,
//   servicios/guardar_ajustes.dart, servicios/guardar_perfil.dart,
//   servicios/guardar_registros_diarios.dart
// Notas: Se activan con --dart-define.
import 'package:flutter/foundation.dart';

import '../modelos/registro_diario.dart';
import '../servicios/guardar_ajustes.dart';
import '../servicios/guardar_registros_diarios.dart';
import '../servicios/almacenamiento_en_memoria.dart';
import '../servicios/guardar_actividades.dart';
import '../servicios/guardar_perfil.dart';
import '../estado/controlador_de_la_app.dart';
import 'escenario_de_una_semana.dart';

/// Con `--dart-define=MOODYDO_DEMO_WEEK=true`, muestra la semana del 9 al 15 de
/// noviembre de 2026 (ver [WeekScenario]), con el reloj en su lunes por la mañana.
const bool kWeekDemo = bool.fromEnvironment('MOODYDO_DEMO_WEEK');

/// Reloj de pruebas: `--dart-define=MOODYDO_CLOCK=2026-11-11T07:00`. Solo actúa
/// fuera de una versión publicada o en demostración; avanza desde ese instante.
DateTime Function()? testClock() {
  const value = String.fromEnvironment('MOODYDO_CLOCK');
  if (kReleaseMode && !kWeekDemo) return null;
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
    await logs.save(DailyLog(dateKey: DailyLog.keyFor(clock()), energy: 85, updatedAt: clock()));
    await controller.load();
  }();
  return controller;
}
