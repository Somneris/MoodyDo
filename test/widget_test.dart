import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodydo/main.dart';
import 'package:moodydo/models/daily_log.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/app_settings_repository.dart';
import 'package:moodydo/services/daily_log_repository.dart';
import 'package:moodydo/services/scoped_storage.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/state/device_preferences.dart';
import 'package:moodydo/state/session_controller.dart';
import 'package:moodydo/widgets/app_header.dart';
import 'package:moodydo/widgets/bottom_nav.dart';
import 'package:moodydo/widgets/greeting_header.dart';
import 'package:moodydo/widgets/moody_orb.dart';
import 'package:moodydo/widgets/task_sheets.dart';

import 'support/memory_storage.dart';

final _now = DateTime(2026, 10, 19, 8); // lunes 8:00

/// App con una sesión de invitado ya elegida, un perfil completo y el
/// registro de hoy hecho (salvo que la prueba indique lo contrario).
class _Harness {
  _Harness({bool guest = true}) : storage = MemoryStorage() {
    if (guest) {
      storage.values[SessionController.sessionKey] = jsonEncode({'mode': 'guest'});
    }
  }

  final MemoryStorage storage;
  DateTime now = _now;
  late final scoped = ScopedStorage(storage, const DataScope.guest());

  // Repositorios nuevos en cada acceso: leen lo que la app escribió sin
  // cachés desactualizadas.
  TaskRepository get tasks => TaskRepository(storage: scoped, clock: () => now);
  UserProfileRepository get profiles => UserProfileRepository(storage: scoped, clock: () => now);
  AppSettingsRepository get settings => AppSettingsRepository(storage: scoped);
  DailyLogRepository get logs => DailyLogRepository(storage: scoped, clock: () => now);

  Widget app() => MoodyDo(
    deviceStorage: storage,
    clock: () => now,
    ambientMotion: false,
  );

  Future<void> ready({bool availability = false, bool checkedIn = true}) async {
    await profiles.saveProfile(
      UserProfile(
        onboardingCompletedAt: DateTime(2026, 10, 1),
        usualAvailability: availability
            ? [
                WeeklyTimeRange(
                  weekdays: Weekday.values.toSet(),
                  startMinuteOfDay: 9 * 60,
                  endMinuteOfDay: 18 * 60,
                ),
              ]
            : const [],
      ),
    );
    if (checkedIn) {
      await logs.save(DailyLog(dateKey: DailyLog.keyFor(now), skipped: true, updatedAt: now));
    }
  }

  Future<void> withAvailability() => ready(availability: true);

  Future<Task> addScheduled({
    String title = 'Escribir informe',
    int hour = 10,
    TaskSchedulingFlexibility flexibility = TaskSchedulingFlexibility.fixed,
  }) => tasks.addTask(
    Task(
      id: null,
      title: title,
      durationMinutes: 60,
      importance: 3,
      category: 'Trabajo',
      mood: Mood.happy,
      scheduledDate: DateTime(2026, 10, 19),
      scheduledHour: hour,
      scheduledMinute: 0,
      schedulingFlexibility: flexibility,
    ),
  );
}

Future<void> _pumpApp(WidgetTester tester, _Harness harness, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(harness.app());
  await tester.pumpAndSettle();
}

/// Deja pasar la pausa mínima de "planificando" del panel de alternativas.
Future<void> _settlePlanning(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1000));
  await tester.pumpAndSettle();
}

Finder _homeScrollable() => find.descendant(
  of: find.byKey(const ValueKey('home-scroll-view')),
  matching: find.byType(Scrollable),
).first;

void main() {
  testWidgets('home renders the daily summary without layout errors', (tester) async {
    final ready = _Harness();
    await ready.ready();
    await _pumpApp(tester, ready);

    expect(find.byType(MoodyOrb), findsOneWidget);
    expect(find.byType(GreetingHeader), findsOneWidget);
    expect(find.text('MoodyDo'), findsWidgets);
    expect(find.text('En este momento'), findsOneWidget);
    expect(find.text('Tu progreso de hoy'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Indicar'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Tareas de hoy'), 200, scrollable: _homeScrollable());
    expect(find.text('Tareas de hoy'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('header and navigation stay in sync while jumping across pages', (tester) async {
    final ready = _Harness();
    await ready.ready();
    await _pumpApp(tester, ready);

    await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-section-Calendario')), findsOneWidget);

    // Salto Calendario -> Racha: el PageView pasa por Inicio. En ningún
    // fotograma el header ni la barra deben mostrar Inicio.
    await tester.tap(find.byKey(const ValueKey('navigation-Racha')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final header = tester.widget<AppHeader>(find.byType(AppHeader));
      expect(header.isHome, isFalse, reason: 'fotograma $i');
      expect(header.sectionTitle, 'Racha');
      expect(tester.widget<MoodyBottomNav>(find.byType(MoodyBottomNav)).selectedIndex, 2);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-section-Racha')), findsOneWidget);
    expect(find.text('Logros'), findsWidgets);

    // Deslizar manualmente sí actualiza la sección.
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<AppHeader>(find.byType(AppHeader)).sectionTitle, 'Inicio');
    expect(tester.takeException(), isNull);
  });

  testWidgets('energy level can be reported and persists', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('energy-input')));
    await tester.pumpAndSettle();
    expect(find.text('Tu energía de hoy'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('check-in-save')));
    await tester.pumpAndSettle();

    expect(find.text('60'), findsOneWidget);
    expect((await harness.settings.load()).energyState!.currentEnergy, 60);
    expect((await harness.logs.loadAll()).single.energy, 60, reason: 'reemplaza el registro de hoy');
  });

  testWidgets('a quick task without date is saved and listed', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.enterText(find.byType(TextField), 'Comprar pan');
    await tester.pump();
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();

    expect((await harness.tasks.loadTasks()).single.title, 'Comprar pan');
    await tester.scrollUntilVisible(find.text('Comprar pan'), 200, scrollable: _homeScrollable());
    expect(find.text('Sin fecha'), findsOneWidget);
    expect(find.text('Comprar pan'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('recommendation flow asks for availability first and saves the choice', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.enterText(find.byType(TextField), 'Preparar exposición');
    await tester.pump();
    await tester.tap(find.byTooltip('Buscar horarios recomendados'));
    await tester.pumpAndSettle();

    expect(find.text('Disponibilidad habitual'), findsOneWidget);
    expect(find.text('Lun'), findsOneWidget);
    await tester.tap(find.text('Guardar disponibilidad'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cuánto durará?'), findsOneWidget, reason: 'sin duración se pide una estimación');
    await tester.tap(find.byKey(const ValueKey('duration-60')));
    await _settlePlanning(tester);
    expect(find.text('Elige un horario'), findsOneWidget);
    expect(find.text('Recomendada'), findsOneWidget);
    expect(find.text('Elegir este horario'), findsWidgets);
    await tester.tap(find.text('Elegir este horario').first);
    await tester.pumpAndSettle();

    final saved = (await harness.tasks.loadTasks()).single;
    expect(saved.durationMinutes, 60);
    expect(saved.generatedByAlgorithm, isTrue);
    expect(saved.aiReason, isNotEmpty);
    expect(saved.scheduledStart, isNotNull);
    expect((await harness.profiles.loadProfile())!.usualAvailability, isNotEmpty);
  });

  testWidgets('cancelling recommendations keeps the draft for manual saving', (tester) async {
    final harness = _Harness();
    await harness.withAvailability();
    await _pumpApp(tester, harness);

    await tester.enterText(find.byType(TextField), 'Leer capítulo');
    await tester.pump();
    await tester.tap(find.byTooltip('Buscar horarios recomendados'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('duration-30')));
    await _settlePlanning(tester);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();

    expect(await harness.tasks.loadTasks(), isEmpty);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Leer capítulo');
  });

  testWidgets('completing asks for brief feedback and can be undone', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled();
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('now-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completar'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cómo te sentiste haciendo esta tarea?'), findsOneWidget);
    await tester.tap(find.text('Bien'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('feedback-save')));
    await tester.pumpAndSettle();

    var task = (await harness.tasks.loadTasks()).single;
    expect(task.isCompleted, isTrue);
    expect(task.energyFeedback, TaskEnergyFeedback.good);
    expect(find.text('100%'), findsOneWidget);

    await tester.scrollUntilVisible(find.byTooltip('Marcar como pendiente'), 200, scrollable: _homeScrollable());
    await tester.drag(_homeScrollable(), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Marcar como pendiente'));
    await tester.pumpAndSettle();
    task = (await harness.tasks.loadTasks()).single;
    expect(task.isCompleted, isFalse);
    expect(task.energyFeedback, isNull);
  });

  testWidgets('postponing proposes a replanning applied only after confirmation', (tester) async {
    final harness = _Harness();
    await harness.withAvailability();
    await harness.addScheduled(flexibility: TaskSchedulingFlexibility.reprogrammable);
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('now-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Posponer'));
    await tester.tap(find.text('Normal'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('feedback-save')));
    await tester.pumpAndSettle();

    expect(find.text('Replanificación propuesta'), findsOneWidget);
    expect((await harness.tasks.loadTasks()).single.scheduledHour, 10);
    await tester.tap(find.text('Aplicar cambios'));
    await tester.pumpAndSettle();

    final moved = (await harness.tasks.loadTasks()).single;
    expect(moved.scheduledStart!.isBefore(DateTime(2026, 10, 19, 11)), isFalse);
    expect(moved.generatedByAlgorithm, isTrue);
  });

  testWidgets('a task can be deleted from its detail after confirmation', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled();
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('now-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    expect(await harness.tasks.loadTasks(), hasLength(1));
    await tester.tap(find.text('Eliminar definitivamente'));
    await tester.pumpAndSettle();
    expect(await harness.tasks.loadTasks(), isEmpty);
  });

  testWidgets('light theme is the default; dark is chosen in Profile and remembered', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    BuildContext context() => tester.element(find.byType(AppHeader));

    expect(Theme.of(context()).brightness, Brightness.light);
    await tester.tap(find.byTooltip('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oscuro'));
    await tester.pumpAndSettle();
    final prefs = DevicePreferences(harness.storage);
    await prefs.load();
    expect(prefs.themeMode, ThemeMode.dark);
  });

  testWidgets('the header bell opens the notifications history', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    await tester.tap(find.byTooltip('Notificaciones'));
    await tester.pumpAndSettle();
    expect(find.text('Notificaciones'), findsWidgets);
  });

  testWidgets('profile screen edits availability ranges', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.tap(find.byTooltip('Perfil'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Disponibilidad habitual'), 300, scrollable: find.descendant(of: find.byKey(const ValueKey('profile-scroll')), matching: find.byType(Scrollable)).first);
    expect(find.text('Disponibilidad habitual'), findsOneWidget);
    await tester.ensureVisible(find.text('Añadir horario').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir horario').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    expect((await harness.profiles.loadProfile())!.usualAvailability, hasLength(1));
  });

  testWidgets('wide screens use the side navigation without overflow', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled();
    await _pumpApp(tester, harness, size: const Size(1280, 820));

    expect(find.byType(MoodySideNav), findsOneWidget);
    expect(find.byType(MoodyBottomNav), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small phones with large text do not overflow', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled();
    tester.view.physicalSize = const Size(320, 640) * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();

    expect(find.text('Escribir informe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first launch: welcome, guest, questionnaire and daily check-in', (tester) async {
    final harness = _Harness(guest: false);
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('welcome-sign-in')), findsOneWidget);
    expect(find.byKey(const ValueKey('welcome-register')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome-guest')));
    await tester.pumpAndSettle();

    expect(find.text('Preparemos tu perfil'), findsOneWidget);
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar')); // días (L-V por defecto)
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar')); // horario 08-20
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mañana · 6:00–12:00'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('45 minutos'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repartir las tareas a lo largo del día'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Almuerzo de 12:00 a 13:00'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Así quedó tu perfil'), findsOneWidget);
    await tester.tap(find.text('Preparar mi perfil'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    final profile = (await harness.profiles.loadProfile())!;
    expect(profile.hasCompletedOnboarding, isTrue);
    expect(profile.preferredFocusMinutes, 45);
    expect(profile.usualAvailability.single.startMinuteOfDay, 8 * 60);
    expect(profile.perceivedHighEnergyPeriods.single.startMinuteOfDay, 6 * 60);
    expect(profile.fixedRoutines.single.name, 'Almuerzo');
    expect(profile.taskDistributionPreferences.spreadTasksAcrossDay, isTrue);
    expect(profile.questionnaire['concentracion'], '45 min');

    // Primera apertura del día: registro de energía, que se puede omitir.
    expect(find.text('¡Buen día! ¿Cómo empiezas?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('check-in-skip')));
    await tester.pumpAndSettle();
    expect(find.byType(GreetingHeader), findsOneWidget);
    expect(find.text('Local'), findsOneWidget, reason: 'indicador de datos locales');

    // Reabrir el mismo día no vuelve a preguntar.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    expect(find.text('¡Buen día! ¿Cómo empiezas?'), findsNothing);

    // Al día siguiente sí.
    harness.now = _now.add(const Duration(days: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    expect(find.text('¡Buen día! ¿Cómo empiezas?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('check-in-save')));
    await tester.pumpAndSettle();
    expect((await harness.logs.loadAll()).length, 2);
  });

  testWidgets('an event without date or time is not saved and opens details', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.tap(find.byTooltip('Cambiar a evento'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Sesión de tutoría');
    await tester.pump();
    expect(find.byTooltip('Buscar horarios recomendados'), findsNothing, reason: 'un evento tiene hora fija');
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Un evento necesita fecha y hora'), findsOneWidget);
    expect(find.byKey(const ValueKey('field-date')), findsOneWidget, reason: 'los campos siguen visibles');
    expect(await harness.tasks.loadTasks(), isEmpty);
  });

  testWidgets('new tasks are reprogrammable and new events fixed by default', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.enterText(find.byType(TextField), 'Lavar ropa');
    await tester.pump();
    expect(find.text('Reprogramable'), findsOneWidget);
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Cambiar a evento'));
    await tester.enterText(find.byType(TextField), 'Clase hoy a las 15:00');
    await tester.pump();
    expect(find.text('Fija'), findsOneWidget);
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();

    final saved = await harness.tasks.loadTasks();
    expect(saved.firstWhere((t) => t.title == 'Lavar ropa').isFixed, isFalse);
    final event = saved.firstWhere((t) => t.isEvent);
    expect(event.isFixed, isTrue);
    expect(event.scheduledHour, 15);
  });

  testWidgets('details stay editable without losing the text: manual duration and satisfaction', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.enterText(find.byType(TextField), 'Repasar apuntes');
    await tester.pumpAndSettle();
    expect(find.text('Sin duración'), findsOneWidget, reason: 'sin duración no se inventa');
    await tester.ensureVisible(find.byKey(const ValueKey('field-duration')));
    await tester.tap(find.byKey(const ValueKey('field-duration')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('duration-manual')), '50');
    await tester.tap(find.byKey(const ValueKey('duration-apply')));
    await tester.pumpAndSettle();
    expect(find.text('50 min'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('field-satisfaction')));
    await tester.tap(find.byKey(const ValueKey('field-satisfaction')));
    await tester.pumpAndSettle();
    expect(find.text('Alegre'), findsOneWidget);
    expect(find.text('Molesto'), findsOneWidget);
    await tester.tap(find.text('Cansado'));
    await tester.pumpAndSettle();

    final input = tester.widget<TextField>(find.byType(TextField).first);
    expect(input.controller!.text, 'Repasar apuntes', reason: 'el texto se conserva');
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();
    final task = (await harness.tasks.loadTasks()).single;
    expect(task.durationMinutes, 50);
    expect(task.satisfaction, 2);
    expect(task.mood, Mood.tired);
  });

  testWidgets('the detail panel edits in place and shows empty optional fields in gray', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.tasks.addTask(Task(id: null, title: 'Sin nada'));
    await _pumpApp(tester, harness);

    await tester.scrollUntilVisible(find.text('Sin nada'), 200, scrollable: _homeScrollable());
    await tester.drag(_homeScrollable(), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sin nada'));
    await tester.pumpAndSettle();
    final panel = find.byType(TaskDetailPanel);
    expect(find.descendant(of: panel, matching: find.text('Sin hora')), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.text('Sin duración')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('detail-title')), 'Con título nuevo');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('detail-save')));
    await tester.pumpAndSettle();
    expect((await harness.tasks.loadTasks()).single.title, 'Con título nuevo');
  });

  testWidgets('the calendar expands from week to month and selects any date', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.tasks.addTask(Task(
      id: null,
      title: 'Entrega de fin de mes',
      type: TaskType.event,
      scheduledDate: DateTime(2026, 10, 30),
      scheduledHour: 9,
      durationMinutes: 60,
    ));
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-week-strip')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('calendar-month-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-month-grid')), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('calendar-month-grid')), matching: find.text('30')).last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-week-strip')), findsOneWidget, reason: 'vuelve a la semana');
    expect(find.text('Entrega de fin de mes'), findsOneWidget);

    await tester.tap(find.byTooltip('Semana siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Noviembre 2026'), findsOneWidget);
  });

  testWidgets('pending view separates unscheduled, scheduled and overdue tasks', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.tasks.addTask(Task(id: null, title: 'Leer sin fecha'));
    await harness.tasks.addTask(Task(id: null, title: 'Informe vencido', deadline: DateTime(2026, 10, 18)));
    await harness.addScheduled(title: 'Clase programada');
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pendientes'));
    await tester.pumpAndSettle();
    expect(find.text('Vencidas'), findsOneWidget);
    expect(find.text('Sin programar'), findsOneWidget);
    expect(find.text('Programadas'), findsOneWidget);
    expect(find.text('Informe vencido'), findsOneWidget);
    expect(find.text('Leer sin fecha'), findsOneWidget);
    expect(find.text('Clase programada'), findsOneWidget);
  });
}
