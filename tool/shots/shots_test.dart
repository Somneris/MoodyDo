// Capturas de las pantallas para revisar el diseño (no es parte de la suite).
// Uso: flutter test tool/shots/shots_test.dart --update-goldens
// Las imágenes quedan en tool/shots/out/.
import 'package:moodydo/pantallas/completar/pantallas/hoja_como_te_fue.dart';
import 'package:moodydo/comun/componentes/encabezado.dart';
import 'package:moodydo/comun/componentes/sin_conexion.dart';
import 'package:moodydo/sincronizacion/sincronizar.dart';
import 'package:moodydo/pantallas/entrada/pantallas/confirmar_correo.dart';
import 'package:moodydo/comun/navegacion/abrir_sesion_con_moody.dart';
import 'package:moodydo/pantallas/progreso/pantallas/pantalla_progreso.dart';
import 'package:moodydo/algoritmo/reglas_por_pilares.dart';
import 'package:moodydo/pantallas/energia/pantallas/poca_energia.dart';
import 'package:moodydo/pantallas/planificar/pantallas/espacio_libre.dart';
import 'package:moodydo/comun/navegacion/flujo_de_rutinas.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/rutina.dart';
import 'package:moodydo/pantallas/agenda/pantallas/detalle_de_actividad.dart';
import 'package:moodydo/pantallas/cuenta/componentes/editor_de_categorias.dart';
import 'package:moodydo/comun/componentes/aviso_breve.dart';
import 'package:moodydo/pantallas/crear/componentes/campos_y_selectores.dart';
import 'package:moodydo/pantallas/progreso/componentes/ventana_racha_del_dia.dart';
import 'package:moodydo/pantallas/como_funciona/pantallas/como_funciona_moody.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/servicios/notificaciones_del_sistema.dart';
import 'package:moodydo/comun/navegacion/flujos.dart';
import 'package:moodydo/pantallas/progreso/componentes/lo_que_encontre.dart';
import 'package:moodydo/pantallas/entrada/pantallas/configuracion_inicial.dart';
import 'package:moodydo/pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart';
import 'package:moodydo/pantallas/entrada/pantallas/tutorial.dart';
import 'package:moodydo/comun/diseno/movimiento.dart';
import 'package:moodydo/comun/diseno/tema.dart';
import 'package:moodydo/estado/controlador_de_sesion.dart';
import 'package:provider/provider.dart';

import 'package:moodydo/demostracion/escenario_de_una_semana.dart';
import 'package:moodydo/main.dart';
import 'package:moodydo/modelos/registro_diario.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/almacenamiento_en_memoria.dart';
import 'package:moodydo/servicios/sonidos.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';
import 'package:moodydo/estado/preferencias_del_dispositivo.dart';

Future<void> _fonts() async {
  final nunito = FontLoader('Nunito');
  for (final w in [500, 600, 700, 800, 900]) {
    nunito.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
  }
  await nunito.load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final file = File('$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  if (file.existsSync()) {
    final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await icons.load();
  }
}

Future<AppController> _controller(DateTime Function() clock, {bool checkedIn = true}) async {
  final storage = MemoryKeyValueStorage();
  final tasks = TaskRepository(storage: storage, clock: clock);
  final logs = DailyLogRepository(storage: storage, clock: clock);
  await UserProfileRepository(storage: storage).saveProfile(WeekScenario.profile());
  await tasks.saveTasks(WeekScenario.all());
  if (checkedIn) await logs.save(DailyLog(dateKey: DailyLog.keyFor(clock()), energy: 85, updatedAt: clock()));
  final controller = AppController(
    taskRepository: tasks,
    profileRepository: UserProfileRepository(storage: storage),
    settingsRepository: AppSettingsRepository(storage: storage),
    dailyLogRepository: logs,
    clock: clock,
    notifications: NotificationService(scheduler: _ShotScheduler(), storage: storage, clock: clock),
  );
  await controller.load();
  return controller;
}

/// Programa en memoria: las capturas no tocan el sistema.
class _ShotScheduler implements NotificationScheduler {
  @override
  bool get supportsScheduling => true;
  @override
  Future<void> schedule({required int id, required String title, required String body, required DateTime at, String? payload}) async {}
  @override
  Future<void> showNow({required int id, required String title, required String body, String? payload}) async {}
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
}

void main() {
  Sounds.player = (_) async {};
  final dark = Platform.environment['SHOTS_DARK'] == '1';
  final small = Platform.environment['SHOTS_SMALL'] == '1';
  final suffix = '${dark ? 'dark' : 'light'}${small ? '-small' : ''}${Platform.environment['SHOTS_WIDE'] == '1' ? '-wide' : ''}';
  final wide = Platform.environment['SHOTS_WIDE'] == '1';
  final phone = wide ? const Size(1440, 900) : small ? const Size(360, 640) : const Size(390, 844);

  Future<void> pump(WidgetTester tester, AppController controller) async {
    tester.view.physicalSize = phone * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final device = MemoryKeyValueStorage();
    await device.write(DevicePreferences.storageKey, jsonEncode({'themeMode': dark ? 'dark' : 'light'}));
    await device.write('moodydo.session.v1', jsonEncode({'mode': 'guest'}));
    await tester.pumpWidget(MoodyDo(deviceStorage: device, controller: controller, ambientMotion: false));
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name-$suffix.png'));
  }

  testWidgets('pantallas', (tester) async {
    // Sombras reales: sin esto salen como aros sólidos.
    debugDisableShadows = false;
    await tester.runAsync(_fonts);
    var now = DateTime(2026, 11, 11, 10, 20);
    late AppController controller;
    await tester.runAsync(() async => controller = await _controller(() => now));
    await pump(tester, controller);
    await shot(tester, '01-reposo');
    await tester.tap(find.byTooltip('Notificaciones'));
    await shot(tester, '01b-notificaciones');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notice-overdue')));
    await shot(tester, '01c-atrasadas');
    await tester.tap(find.byTooltip('Cerrar').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('energy-input')));
    await shot(tester, '01d-energia');
    await tester.drag(find.byKey(const ValueKey('energy-panel')), const Offset(0, -500));
    await shot(tester, '01e-energia-abajo');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('header-streak')));
    await shot(tester, '01f-racha');
    await tester.drag(find.byKey(const ValueKey('page-title-Racha')), const Offset(0, -500));
    await shot(tester, '01g-racha-abajo');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
    await shot(tester, '02-agenda-mes');
    await tester.tap(find.byKey(const ValueKey('agenda-week')));
    await shot(tester, '03-agenda-semana');
    await tester.tap(find.byKey(const ValueKey('agenda-today')));
    await shot(tester, '04-agenda-hoy');
    await tester.tap(find.byKey(const ValueKey('calendar-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('agenda-lists')));
    await shot(tester, '05-listas');
    await tester.tap(find.byKey(const ValueKey('lists-all')));
    await shot(tester, '05d-todas');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-rescheduled')));
    await shot(tester, '05e-reprogramadas');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-notes')));
    await shot(tester, '05b-notas');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('lists-category-Estudio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lists-category-Estudio')));
    await shot(tester, '05c-categoria');
    await tester.drag(find.byKey(const ValueKey('category-list')), const Offset(0, -420));
    await shot(tester, '05f-categoria-abajo');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lists-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
    await shot(tester, '06-progreso');
    await tester.tap(find.byKey(const ValueKey('indicator-quality')));
    await shot(tester, '06e-calidad');
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const ValueKey('profile-scroll')), const Offset(0, -500));
    await shot(tester, '06b-progreso-abajo');
    await tester.tap(find.byKey(const ValueKey('header-account')));
    await shot(tester, '06c-cuenta');
    await tester.tap(find.byKey(const ValueKey('settings-appearance')));
    await shot(tester, '06d-apariencia');
    await tester.tap(find.byKey(const ValueKey('appearance-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pref-routines')));
    await shot(tester, '06f-rutinas');
    await tester.tap(find.byKey(const ValueKey('pref-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pref-sleep')));
    await shot(tester, '06g-sueno');
    await tester.tap(find.byKey(const ValueKey('pref-back')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('settings-delete')), 200, scrollable: find.descendant(of: find.byKey(const ValueKey('settings-list')), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-delete')));
    await shot(tester, '06h-eliminar');
    await tester.tap(find.byKey(const ValueKey('delete-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('list-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('navigation-Moody')));
    await tester.pumpAndSettle();
    final field = find.descendant(of: find.byKey(const ValueKey('task-input-bar')), matching: find.byType(TextField));
    await tester.tap(field);
    await shot(tester, '07-escribir');
    await tester.tap(find.byKey(const ValueKey('pick-task')));
    await tester.enterText(field, 'Estudiar cálculo mañana a las 9');
    await tester.enterText(field, 'Gimnasio cada martes y jueves a las 18');
    await tester.pumpAndSettle();
    await shot(tester, '07r-rutina');
    await tester.tap(find.byKey(const ValueKey('field-when')));
    await tester.pumpAndSettle();
    await shot(tester, '07r-rutina-dias');
    await tester.tap(find.byKey(const ValueKey('routine-month-days')));
    await tester.pumpAndSettle();
    await shot(tester, '07r-rutina-mes');
    await tester.tap(find.byKey(const ValueKey('options-done')));
    await tester.enterText(field, 'Correr cada martes mañana');
    await tester.pumpAndSettle();
    await shot(tester, '07r-rutina-duda');
    await tester.enterText(field, 'Estudiar cálculo mañana a las 9');
    await tester.pumpAndSettle();
    await shot(tester, '07b-tarea');
    for (final (key, name, pick) in const [('field-category', 'categoria', 'category-Estudio'), ('field-when', 'dia', 'when-tomorrow'), ('field-priority', 'importancia', 'priority-2'), ('field-satisfaction', 'satisfaccion', 'satisfaction-hard')]) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await shot(tester, '07d-$name');
      await tester.tap(find.byKey(ValueKey(pick)));
      await tester.pumpAndSettle();
    }
    await shot(tester, '07e-lista');
    await tester.tap(find.byKey(const ValueKey('type-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('type-event')));
    await tester.enterText(field, 'Reunión de grupo el viernes de 3 a 4');
    await shot(tester, '07c-evento');
    debugDisableShadows = true;
  });

  testWidgets('sesión', (tester) async {
    await tester.runAsync(_fonts);
    final now = DateTime(2026, 11, 11, 10, 20);
    late AppController controller;
    await tester.runAsync(() async => controller = await _controller(() => now));
    await pump(tester, controller);
    final field = find.descendant(of: find.byKey(const ValueKey('task-input-bar')), matching: find.byType(TextField));
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-task')));
    await tester.enterText(field, 'Estudiar cálculo');
    await tester.pumpAndSettle();
    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
    await tap('field-category');
    await tap('category-Estudio');
    await tap('field-priority');
    await tap('priority-3');
    await tap('field-satisfaction');
    await tap('satisfaction-neutral');
    await tap('plan-send');
    await tester.pump(const Duration(milliseconds: 700));
    await shot(tester, '09-sesion-dia');
    await tap('day-tomorrow');
    await shot(tester, '11-sesion-lugares');
    await tap('placement-why-link');
    await shot(tester, '12-ver-por-que');
    await tester.tap(find.byTooltip('Cerrar').last);
    await tester.pumpAndSettle();
    await tap('placement-card-0');
    await tap('placement-choose');
    await shot(tester, '12b-hora');
  });

  for (final (name, text, at, steps) in [
    ('15-revisar-libre', 'Estudiar cálculo mañana a las 22', 10, <String>[]),
    ('15b-revisar-buena', 'Estudiar cálculo mañana a las 10:30', 10, <String>[]),
    ('16-revisar-cruce', 'Estudiar cálculo mañana a las 3 pm', 10, <String>[]),
    ('17-revisar-rutina', 'Estudiar cálculo el viernes a las 12:30', 10, <String>[]),
    ('18-revisar-sueno', 'Estudiar cálculo mañana a las 5 am', 10, <String>[]),
    ('19-dia-termina', 'Estudiar cálculo hoy', 23, <String>[]),
    ('19b-no-recomiendo', 'Estudiar cálculo hoy', 23, ['day-today-anyway']),
    ('21-evento-libre', 'E:Reunión de grupo el sábado de 3 a 4', 10, <String>[]),
    ('22-mover-cual', 'Estudiar cálculo el viernes a las 18', 10, ['conflict-move']),
    ('23-mover-donde', 'Estudiar cálculo el viernes a las 18', 10, ['conflict-move', 'move-week2026-gimnasio-4']),
    ('24-mover-confirmar', 'Estudiar cálculo el viernes a las 18', 10, ['conflict-move', 'move-week2026-gimnasio-4', 'move-best', 'time-apply']),
  ]) {
    testWidgets('revisar $name', (tester) async {
      await tester.runAsync(_fonts);
      final now = DateTime(2026, 11, 11, at, at == 23 ? 45 : 20);
      late AppController controller;
      await tester.runAsync(() async => controller = await _controller(() => now));
      await pump(tester, controller);
      final field = find.descendant(of: find.byKey(const ValueKey('task-input-bar')), matching: find.byType(TextField));
      await tester.tap(field);
      await tester.pumpAndSettle();
      final event = text.startsWith('E:');
      await tester.tap(find.byKey(ValueKey(event ? 'pick-event' : 'pick-task')));
      await tester.enterText(field, event ? text.substring(2) : text);
      await tester.pumpAndSettle();
      Future<void> tap(String key) async {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      await tap('field-category');
      await tap('category-Estudio');
      await tap('field-priority');
      await tap('priority-3');
      await tap('field-satisfaction');
      await tap('satisfaction-neutral');
      await tap('plan-send');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      for (final step in steps) {
        await tap(step);
      }
      await shot(tester, name);
    });
  }

  testWidgets('entrada', (tester) async {
    await tester.runAsync(_fonts);
    final session = SessionController(device: MemoryKeyValueStorage(), clock: () => DateTime(2026, 11, 11, 9));
    await tester.runAsync(session.init);
    tester.view.physicalSize = phone * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Future<void> show(Widget page, String name) async {
      await tester.pumpWidget(ChangeNotifierProvider<SessionController>.value(
        value: session,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: dark ? AppTheme.dark() : AppTheme.light(), home: MotionScope(ambient: false, child: KeyedSubtree(key: ValueKey(name), child: page))),
      ));
      await tester.pumpAndSettle();
      await shot(tester, name);
    }
    await show(const WelcomeScreen(), '30-bienvenida');
    await show(const AuthPanel(register: true), '31-crear-cuenta');
    await show(const AuthPanel(register: false), '32-iniciar-sesion');
    await show(TutorialScreen(onDone: () {}), '33-tutorial');
  });

  testWidgets('completar', (tester) async {
    await tester.runAsync(_fonts);
    final now = DateTime(2026, 11, 11, 10, 20);
    late AppController controller;
    await tester.runAsync(() async => controller = await _controller(() => now));
    await pump(tester, controller);
    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('agenda-today')));
    await tester.pumpAndSettle();
    final block = find.descendant(of: find.byKey(const ValueKey('day-grid')), matching: find.textContaining('Clase de Cálculo', findRichText: true)).first;
    await tester.ensureVisible(block);
    await tester.pumpAndSettle();
    await tester.tap(block);
    await tester.pumpAndSettle();
    await shot(tester, '13-detalle');
    await tester.tap(find.byKey(const ValueKey('detail-not-attended')));
    await shot(tester, '13b-no-asisti');
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    await tester.tap(block);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('detail-complete')));
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, '14-completar');
  });

  testWidgets('repaso reprogramar', (tester) async {
    await tester.runAsync(_fonts);
    final now = DateTime(2026, 11, 11, 10, 20);
    late AppController controller;
    await tester.runAsync(() async => controller = await _controller(() => now));
    await pump(tester, controller);
    final context = tester.element(find.byKey(const ValueKey('home-scroll-view')));
    final gym = controller.tasks.firstWhere((t) => t.title == 'Gimnasio' && t.scheduledStart!.isAfter(now) && t.scheduledStart!.day == 11);
    AppFlows.reschedule(context, gym);
    await tester.pump(const Duration(milliseconds: 900));
    await shot(tester, '40-reprogramar-evento');
    Navigator.of(context).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    final task = controller.tasks.firstWhere((t) => !t.isEvent && !t.isFixed && t.isActive && !t.isNote && t.scheduledDate != null);
    AppFlows.reschedule(context, task);
    await tester.pump(const Duration(milliseconds: 900));
    await shot(tester, '41-reprogramar-tarea');
    Navigator.of(context).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    AppFlows.reschedule(context, controller.tasks.firstWhere((t) => t.isFixed && t.isActive));
    await shot(tester, '42-fija');
    Navigator.of(context).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    var n = 0;
    for (final module in controller.ideas) {
      if (module.advice == null) continue;
      showModuleAdvice(context, module.advice!);
      await shot(tester, '43-consejo-${n++}');
      Navigator.of(context).popUntil((r) => r.isFirst);
      await tester.pumpAndSettle();
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OnboardingScreen(editing: true)));
    for (var i = 0; i < 5; i++) {
      await shot(tester, '44-inicial-$i');
      final next = find.byKey(const ValueKey('onboarding-primary'));
      if (next.evaluate().isEmpty) break;
      await tester.tap(next);
      if (i == 4) {
        // La preparación, a mitad de camino.
        for (var k = 0; k < 16; k++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/44-preparando-$suffix.png'));
        for (var k = 0; k < 120; k++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      await tester.pumpAndSettle();
    }
  });

  testWidgets('tutorial y cómo funciona', (tester) async {
    await tester.runAsync(_fonts);
    late AppController controller;
    await tester.runAsync(() async => controller = await _controller(() => DateTime(2026, 11, 11, 10, 20)));
    await pump(tester, controller);
    final context = tester.element(find.byKey(const ValueKey('home-scroll-view')));
    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    showTutorial(context);
    await tester.pumpAndSettle();
    await shot(tester, '50a-tutorial-inicio');
    await tap('tutorial-next');
    await tap('tutorial-write');
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '50-tutorial-escribir');
    await tap('tutorial-next');
    for (final key in ['tutorial-bar', 'tutorial-kind-task', 'tutorial-kind-event']) {
      await tap(key);
    }
    await shot(tester, '50b-tutorial-tipos');
    await tap('tutorial-kind-note');
    await tap('tutorial-next');
    await tap('tutorial-example-day-1');
    await tap('tutorial-way-next');
    await tap('tutorial-example-time-2');
    await tap('tutorial-way-next');
    await tap('tutorial-example-range-1');
    await shot(tester, '50c-tutorial-formas');
    await tap('tutorial-way-next');
    for (final way in ['duration', 'deadline', 'routine']) {
      await tap('tutorial-example-$way-0');
      if (way != 'routine') await tap('tutorial-way-next');
    }
    await tap('tutorial-next');
    await tap('tutorial-category-Estudio');
    await shot(tester, '51-tutorial-variables');
    await tap('tutorial-importance-3');
    await tap('tutorial-feeling-enjoy');
    await tap('tutorial-next');
    await tap('tutorial-score');
    await shot(tester, '52-tutorial-nota');
    await tap('tutorial-next');
    await tap('tutorial-recommended');
    await shot(tester, '53-tutorial-hora');
    await tap('tutorial-save');
    await tap('tutorial-next');
    await tap('tutorial-check');
    await tap('tutorial-feeling-tired');
    await tap('tutorial-moment-now');
    await tap('tutorial-spent-unknown');
    await shot(tester, '54-tutorial-completar');
    await tap('tutorial-next');
    await tap('tutorial-streak');
    await tap('tutorial-quality');
    await shot(tester, '55-tutorial-progreso');
    await tap('tutorial-next');
    await shot(tester, '56-tutorial-fin');
    await tap('tutorial-done');
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HowMoodyWorksScreen()));
    await shot(tester, '57-como-funciona');
    openHowSection(context, 'pilares');
    await shot(tester, '58-pilares');
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    openHowSection(context, 'planificar');
    await shot(tester, '59-planificas');
    Navigator.of(context).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    showStreakOfTheDay(context, controller.streak);
    await shot(tester, '60-racha-ventana');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    showDateDialog(context, initial: DateTime(2026, 11, 12), first: DateTime(2026, 11, 11));
    await shot(tester, '62-calendario');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    showCategorySheet(context, category: controller.profile.categories.first);
    await shot(tester, '63-categoria');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    AppFlows.askExhausted(context);
    await shot(tester, '65-agotada');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    final routine = controller.routines.single;
    showTaskDetail(context, controller.tasks.firstWhere((t) => t.routineId == routine.id), categories: controller.activeCategories, routine: routine, now: controller.now);
    await shot(tester, '66-rutina-detalle');
    await tester.tap(find.byKey(const ValueKey('field-when')));
    await shot(tester, '66-rutina-detalle-dias');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    RoutineFlows.save(context, Task(id: null, title: 'Siesta', category: 'Estudio', importance: 1, satisfaction: 3, scheduledDate: controller.now, scheduledHour: 12, scheduledMinute: 30, durationMinutes: 60), RoutineRule(weekdays: const [2, 4, 6]));
    await tester.pumpAndSettle();
    await shot(tester, '67-choque-rutinas');
    await tester.tap(find.byKey(const ValueKey('session-close')));
    await tester.pumpAndSettle();
    final advisor = controller.placementAdvisor;
    final day = DateTime(2026, 11, 12);
    final some = [Task(id: "a", title: "Repasar cálculo", category: "Estudio", importance: 2, satisfaction: 3, durationMinutes: 30), Task(id: "b", title: "Pagar la matrícula", category: "Estudio", importance: 3, satisfaction: 2, durationMinutes: 30, scheduledDate: DateTime(2026, 11, 11), scheduledHour: 20)];
    final places = [for (final t in some) advisor.placementsFor(task: t, days: [day, DateTime(2026, 11, 13)], agenda: controller.tasks, profile: controller.profile, now: controller.now, limit: 1).first];
    final offer = FreedSlotOffer(
      slot: places.first.gap,
      options: [for (final (i, t) in some.indexed) FreedOption(task: t, score: places[i].pillars, minutes: 30, current: places[0].pillars)],
      anyOf: true,
    );
    openMoodySession<List<FreedOption>>(context, (_) => FreedSlotSession(freed: offer, eyebrow: 'Terminar el informe de la universidad: hoy 12:30 p. m. → mañana 9:00 a. m.', detail: 'Quedó libre hoy de **12:30 p. m.** a **1:30 p. m.** Estas son mis recomendaciones:', notes: const ['Media, sin límite', 'Alta, vence mañana']));
    await shot(tester, '70-espacio');
    await tester.tap(find.byKey(const ValueKey('freed-1')));
    await shot(tester, '71-espacio-elegida');
    await tester.tap(find.byKey(const ValueKey('freed-why')));
    await shot(tester, '72-espacio-por-que');
    await tester.tap(find.byKey(const ValueKey('session-close')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('freed-confirm')));
    await tester.pumpAndSettle();
    showLowEnergyPlan(
      context,
      decisions: [for (final (i, t) in some.indexed) EnergyDecision(task: t, reason: 'Es baja y el jueves tiene mejor nota.', moveTo: places[i])],
      energy: 12,
      minutesToBed: 120,
      onAccept: (_, _) async => true,
      onChoose: (_, _) async => true,
    );
    await shot(tester, '73-energia');
    await tester.tap(find.byKey(const ValueKey('energy-move')));
    await shot(tester, '74-energia-confirmar');
    await tester.tap(find.byKey(const ValueKey('energy-confirm-0')));
    await shot(tester, '75-energia-decidir');
    await tester.tap(find.byKey(const ValueKey('energy-accept')));
    await shot(tester, '76-energia-vuelve');
    await tester.tap(find.byKey(const ValueKey('energy-confirm-ok')));
    await tester.pumpAndSettle();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => QualityPage(month: false, onMonth: (_) {})));
    await shot(tester, '77-calidad');
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await shot(tester, '78-calidad-abajo');
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AuthPanel(register: true)));
    await shot(tester, '80-crear-cuenta');
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const VerifyEmailScreen()));
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '81-confirmar-correo');
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    final sync = ValueNotifier(const SyncState(phase: SyncPhase.offline, pending: 3));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: const Color(0xFF2D6BFF),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ValueListenableBuilder(
                valueListenable: sync,
                builder: (_, state, _) => AppHeader(sectionTitle: 'Moody', isHome: true, streakDays: 3, onStreak: () {}, onNotifications: () {}, notificationBadge: 2, onAccount: () {}, initial: 'U', energy: 70, onEnergy: () {}, offline: OfflineBadge(state: state)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('offline-badge')));
    await shot(tester, '82-sin-conexion');
    await tester.tapAt(const Offset(40, 400));
    await tester.pumpAndSettle();
    sync.value = const SyncState(phase: SyncPhase.synced);
    await shot(tester, '83-sincronizado');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('offline-badge')), findsNothing);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    showFeelingDialog(context, Task(id: 'z', title: 'Bañarme', category: 'Estudio'), now: controller.now);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('feeling-tired')));
    await shot(tester, '90-completar');
    await tester.tap(find.byKey(const ValueKey('done-now')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('actual-unknown')));
    await shot(tester, '91-completar-listo');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    showTaskDetail(context, Task(id: 'z', title: 'Entregar el ensayo', category: 'Estudio', importance: 2, satisfaction: 3, scheduledDate: controller.now, scheduledHour: 15, description: 'Revisar la introducción y las citas.\nImprimir dos copias.\nPedirle a Ana que lo lea.\nLlevarlo antes de las cinco a la oficina de la facultad, segundo piso.'), categories: controller.activeCategories, now: controller.now);
    await shot(tester, '92-detalle');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    showBriefNotice(context, 'Categoría guardada.');
    await shot(tester, '64-aviso');
  });

  testWidgets('primera apertura', (tester) async {
    await tester.runAsync(_fonts);
    final now = DateTime(2026, 11, 11, 7, 10);
    late AppController controller;
    await tester.runAsync(() async => controller = await _controller(() => now, checkedIn: false));
    await pump(tester, controller);
    await shot(tester, '08-dormiste');
  });
}
