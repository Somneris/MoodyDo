// Cubre: que la interfaz funcione con un mes de datos, sin errores.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/demostracion/escenario_de_un_mes.dart';
import 'package:moodydo/main.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/almacenamiento_en_memoria.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

void main() {
  testWidgets('a month of data renders, navigates and scrolls without errors', (tester) async {
    var clock = DateTime(2026, 10, 22, 7, 30);
    final storage = MemoryKeyValueStorage();
    final controller = AppController(
      taskRepository: TaskRepository(storage: storage, clock: () => clock),
      profileRepository: UserProfileRepository(storage: storage),
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
      clock: () => clock,
    );
    await tester.runAsync(() async {
      await controller.load();
      await MonthScenario().run(controller, today: clock, setClock: (v) => clock = v);
    });
    expect(controller.tasks.length, greaterThan(70));

    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MoodyDo(deviceStorage: MemoryKeyValueStorage(), controller: controller, ambientMotion: false));
    await tester.pumpAndSettle();

    final stopwatch = Stopwatch()..start();
    for (final section in ['Agenda', 'Progreso', 'Moody']) {
      await tester.tap(find.byKey(ValueKey('navigation-$section')));
      await tester.pumpAndSettle();
      await tester.fling(find.byType(Scrollable).last, const Offset(0, -600), 1500);
      await tester.pumpAndSettle();
    }
    stopwatch.stop();
    expect(tester.takeException(), isNull);
    // ignore: avoid_print
    print('Navegación y desplazamiento con ${controller.tasks.length} tareas: ${stopwatch.elapsedMilliseconds} ms (entorno de pruebas, no es un dispositivo).');
  });
}
