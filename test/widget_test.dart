import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodydo/main.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/app_settings_repository.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/widgets/app_header.dart';
import 'package:moodydo/widgets/bottom_nav.dart';
import 'package:moodydo/widgets/greeting_header.dart';
import 'package:moodydo/widgets/moody_orb.dart';

import 'support/memory_storage.dart';

final _now = DateTime(2026, 10, 19, 8); // lunes 8:00

class _Harness {
  _Harness() : storage = MemoryStorage();

  final MemoryStorage storage;
  late final tasks = TaskRepository(storage: storage, clock: () => _now);
  late final profiles = UserProfileRepository(storage: storage);
  late final settings = AppSettingsRepository(storage: storage);

  Widget app() => MoodyDo(
    taskRepository: tasks,
    userProfileRepository: profiles,
    settingsRepository: settings,
    clock: () => _now,
    ambientMotion: false,
  );

  Future<void> withAvailability() => profiles.saveProfile(
    UserProfile(
      usualAvailability: [
        WeeklyTimeRange(
          weekdays: Weekday.values.toSet(),
          startMinuteOfDay: 9 * 60,
          endMinuteOfDay: 18 * 60,
        ),
      ],
    ),
  );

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

Finder _homeScrollable() => find.descendant(
  of: find.byKey(const ValueKey('home-scroll-view')),
  matching: find.byType(Scrollable),
).first;

void main() {
  testWidgets('home renders the daily summary without layout errors', (tester) async {
    await _pumpApp(tester, _Harness());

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
    await _pumpApp(tester, _Harness());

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
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('energy-input')));
    await tester.pumpAndSettle();
    expect(find.text('¿Cómo está tu energía ahora?'), findsOneWidget);
    await tester.tap(find.text('Guardar nivel'));
    await tester.pumpAndSettle();

    expect(find.text('50'), findsOneWidget);
    expect((await harness.settings.load()).energyState!.currentEnergy, 50);
  });

  testWidgets('a quick task without date is saved and listed', (tester) async {
    final harness = _Harness();
    await _pumpApp(tester, harness);

    await tester.enterText(find.byType(TextField), 'Comprar pan');
    await tester.pump();
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();

    expect((await harness.tasks.loadTasks()).single.title, 'Comprar pan');
    await tester.scrollUntilVisible(find.text('Sin fecha'), 200, scrollable: _homeScrollable());
    expect(find.text('Comprar pan'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('recommendation flow asks for availability first and saves the choice', (tester) async {
    final harness = _Harness();
    await _pumpApp(tester, harness);

    await tester.enterText(find.byType(TextField), 'Preparar exposición');
    await tester.pump();
    await tester.tap(find.byTooltip('Buscar horarios recomendados'));
    await tester.pumpAndSettle();

    expect(find.text('Disponibilidad habitual'), findsOneWidget);
    expect(find.text('Lun'), findsOneWidget);
    await tester.tap(find.text('Guardar disponibilidad'));
    await tester.pumpAndSettle();

    expect(find.text('Horarios recomendados'), findsOneWidget);
    expect(find.text('Recomendada'), findsOneWidget);
    expect(find.text('Elegir este horario'), findsWidgets);
    await tester.tap(find.text('Elegir este horario').first);
    await tester.pumpAndSettle();

    final saved = (await harness.tasks.loadTasks()).single;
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
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();

    expect(await harness.tasks.loadTasks(), isEmpty);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Leer capítulo');
  });

  testWidgets('completing asks for brief feedback and can be undone', (tester) async {
    final harness = _Harness();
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

  testWidgets('theme toggle switches to light and is remembered', (tester) async {
    final harness = _Harness();
    await _pumpApp(tester, harness);
    BuildContext context() => tester.element(find.byType(AppHeader));

    expect(Theme.of(context()).brightness, Brightness.dark);
    await tester.tap(find.byType(ThemeToggle));
    await tester.pumpAndSettle();
    expect(Theme.of(context()).brightness, Brightness.light);
    expect((await harness.settings.load()).themeMode, ThemeMode.light);
  });

  testWidgets('profile screen edits availability ranges', (tester) async {
    final harness = _Harness();
    await _pumpApp(tester, harness);

    await tester.tap(find.byTooltip('Perfil'));
    await tester.pumpAndSettle();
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
    await harness.addScheduled();
    await _pumpApp(tester, harness, size: const Size(1280, 820));

    expect(find.byType(MoodySideNav), findsOneWidget);
    expect(find.byType(MoodyBottomNav), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small phones with large text do not overflow', (tester) async {
    final harness = _Harness();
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
}
