// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodydo/main.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/widgets/input_bar.dart';
import 'package:moodydo/widgets/greeting_header.dart';
import 'package:moodydo/widgets/moody_orb.dart';
import 'package:moodydo/widgets/top_nav_menu.dart';

void main() {
  testWidgets('home renders summary without layout errors', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MoodyDo(
        taskRepository: TaskRepository(storage: _MemoryTaskStorage()),
        userProfileRepository: UserProfileRepository(
          storage: _MemoryUserProfileStorage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(MoodyOrb), findsNWidgets(2));
    expect(find.byType(GreetingHeader), findsOneWidget);
    expect(find.text('MoodyDo'), findsOneWidget);
    expect(find.text('En este momento'), findsOneWidget);
    expect(find.text('Tu progreso de hoy'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Tareas de hoy'),
      250,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('home-scroll-view')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Tareas de hoy'), findsOneWidget);
    expect(find.text('Tareas de hoy'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final calendarButton = find.descendant(
      of: find.byType(TopNavMenu),
      matching: find.byIcon(Icons.calendar_month_rounded),
    );
    await tester.tap(calendarButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const ValueKey('page-title-Calendario')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'header navigation stays synchronized when sections change quickly',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MoodyDo(
          taskRepository: TaskRepository(storage: _MemoryTaskStorage()),
          userProfileRepository: UserProfileRepository(
            storage: _MemoryUserProfileStorage(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pump();
      expect(
        tester.widget<TopNavMenu>(find.byType(TopNavMenu)).selectedIndex,
        2,
      );
      await tester.pump(const Duration(milliseconds: 320));
      expect(
        find.byKey(const ValueKey('page-title-Calendario')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('navigation-Favoritos')));
      await tester.pump();
      expect(
        tester.widget<TopNavMenu>(find.byType(TopNavMenu)).selectedIndex,
        0,
      );
      await tester.pump(const Duration(milliseconds: 320));
      expect(
        find.byKey(const ValueKey('page-title-Favoritos')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('active-section-Favoritos')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('navigation-Inicio')));
      await tester.pump(const Duration(milliseconds: 320));
      expect(
        find.byKey(const ValueKey('active-section-Inicio')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pump(const Duration(milliseconds: 320));
      await tester.tap(find.byTooltip('Volver a Inicio'));
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.byKey(const ValueKey('page-title-Inicio')), findsNothing);
      expect(
        find.byKey(const ValueKey('active-section-Inicio')),
        findsOneWidget,
      );
    },
  );

  testWidgets('profile header action saves explicit weekly availability', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final storage = _MemoryUserProfileStorage();
    final profileRepository = UserProfileRepository(storage: storage);
    await tester.pumpWidget(
      MoodyDo(
        taskRepository: TaskRepository(storage: _MemoryTaskStorage()),
        userProfileRepository: profileRepository,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byTooltip('Disponibilidad del perfil'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Disponibilidad habitual'), findsOneWidget);
    await tester.tap(find.text('Lun'));
    await tester.ensureVisible(find.text('Guardar disponibilidad'));
    await tester.pump();
    await tester.tap(find.text('Guardar disponibilidad'));
    await tester.pump(const Duration(milliseconds: 300));

    final profile = await profileRepository.loadProfile();
    expect(profile?.usualAvailability, hasLength(1));
    expect(profile!.usualAvailability.single.weekdays, {Weekday.monday});
  });

  testWidgets('selecting a recommendation saves only the chosen schedule', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final taskStorage = _MemoryTaskStorage();
    final profileStorage = _MemoryUserProfileStorage();
    await UserProfileRepository(
      storage: profileStorage,
    ).saveProfile(_availableProfile());
    final taskRepository = TaskRepository(storage: taskStorage);
    await tester.pumpWidget(
      MoodyDo(
        taskRepository: taskRepository,
        userProfileRepository: UserProfileRepository(storage: profileStorage),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Preparar presentación');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Detalles de tarea'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Duración'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('60 min').first);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Listo'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Buscar horarios recomendados'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Horarios recomendados'), findsOneWidget);
    expect(find.text('Elegir este horario'), findsNWidgets(3));
    await tester.tap(find.text('Elegir este horario').first);
    await tester.pump(const Duration(milliseconds: 350));

    final tasks = await taskRepository.loadTasks();
    expect(tasks, hasLength(1));
    expect(tasks.single.durationMinutes, 60);
    expect(tasks.single.scheduledDate, isNotNull);
    expect(tasks.single.scheduledHour, isNotNull);
    expect(tasks.single.generatedByAlgorithm, isTrue);
    expect(tasks.single.aiReason, isNotEmpty);
  });

  testWidgets('cancelling recommendations preserves manual task creation', (
    WidgetTester tester,
  ) async {
    final profileStorage = _MemoryUserProfileStorage();
    await UserProfileRepository(
      storage: profileStorage,
    ).saveProfile(_availableProfile());
    final taskRepository = TaskRepository(storage: _MemoryTaskStorage());
    await tester.pumpWidget(
      MoodyDo(
        taskRepository: taskRepository,
        userProfileRepository: UserProfileRepository(storage: profileStorage),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Leer capítulo');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Detalles de tarea'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Duración'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('60 min').first);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Listo'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Buscar horarios recomendados'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Cancelar').last);
    await tester.pump(const Duration(milliseconds: 250));

    expect(await taskRepository.loadTasks(), isEmpty);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Leer capítulo',
    );
    await tester.tap(find.byIcon(Icons.eco_rounded).last);
    await tester.pump(const Duration(milliseconds: 400));

    final saved = (await taskRepository.loadTasks()).single;
    expect(saved.title, 'Leer capítulo');
    expect(saved.scheduledDate, isNull);
    expect(saved.generatedByAlgorithm, isFalse);
  });

  testWidgets('user can report an initial energy level from the dashboard', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MoodyDo(
        taskRepository: TaskRepository(storage: _MemoryTaskStorage()),
        userProfileRepository: UserProfileRepository(
          storage: _MemoryUserProfileStorage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Indicar'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('energy-input')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('¿Cómo está tu energía ahora?'), findsOneWidget);

    await tester.tap(find.text('Guardar nivel'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('50%'), findsOneWidget);
  });

  testWidgets('task completion asks for feedback and can be undone', (
    WidgetTester tester,
  ) async {
    final repository = TaskRepository(storage: _MemoryTaskStorage());
    await repository.addTask(
      Task(
        id: null,
        title: 'Leer capítulo',
        scheduledDate: DateTime.now(),
        importance: 3,
        mood: Mood.happy,
        category: 'Trabajo',
      ),
    );

    await tester.pumpWidget(
      MoodyDo(
        taskRepository: repository,
        userProfileRepository: UserProfileRepository(
          storage: _MemoryUserProfileStorage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Leer capítulo'), findsOneWidget);
    expect(find.text('Alta'), findsOneWidget);
    expect(find.text('Satisfacción: Feliz'), findsOneWidget);
    expect(find.text('Trabajo'), findsOneWidget);
    expect(find.text('Avanza a tu ritmo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Un paso a la vez'), findsOneWidget);

    await tester.tap(find.byTooltip('Completar tarea').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('¿Cómo te sentiste haciendo esta tarea?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Completar tarea'), findsOneWidget);
    expect((await repository.loadTasks()).single.isCompleted, isFalse);

    await tester.tap(find.byTooltip('Completar tarea'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('😊 Bien'));
    await tester.pump(const Duration(milliseconds: 400));

    final completed = (await repository.loadTasks()).single;
    expect(completed.isCompleted, isTrue);
    expect(completed.energyFeedback, TaskEnergyFeedback.good);
    expect(completed.completedAt, isNotNull);
    expect(find.text('100%'), findsOneWidget);
    expect(find.byTooltip('Marcar como pendiente'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Marcar como pendiente'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Marcar como pendiente'));
    await tester.pump(const Duration(milliseconds: 400));
    final reopened = (await repository.loadTasks()).single;
    expect(reopened.isCompleted, isFalse);
    expect(reopened.energyFeedback, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('text input keeps focus until dismissed', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MoodyDo(
        taskRepository: TaskRepository(storage: _MemoryTaskStorage()),
        userProfileRepository: UserProfileRepository(
          storage: _MemoryUserProfileStorage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final input = find.byType(TextField);
    await tester.tap(input);
    await tester.enterText(input, 'Terminar informe');
    await tester.pump();

    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);

    await tester.tapAt(const Offset(400, 120));
    await tester.pump();
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);

    await tester.tap(input);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);

    await tester.tap(input);
    await tester.tap(
      find.descendant(
        of: find.byType(InputBar),
        matching: find.byIcon(Icons.eco_rounded),
      ),
    );
    await tester.pump();
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('manual calendar and time can be edited independently', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: InputBar(onSave: (_) {}),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Visitar a Pedro');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Detalles de tarea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fecha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir'));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarDatePicker), findsOneWidget);

    await tester.tap(find.byTooltip('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Elegir hora'), findsOneWidget);
    expect(find.text('Sin hora'), findsOneWidget);

    await tester.tap(find.text('Elegir hora'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsNWidgets(3));

    await tester.tap(find.byTooltip('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quitar fecha'), findsOneWidget);
    expect(find.byTooltip('Quitar hora'), findsOneWidget);

    await tester.tap(find.byTooltip('Quitar hora'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quitar fecha'), findsOneWidget);
    expect(find.byTooltip('Quitar hora'), findsNothing);

    await tester.tap(find.byTooltip('Quitar fecha'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quitar fecha'), findsNothing);
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('duration can be selected and is retained by manual saving', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Task? savedTask;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: InputBar(onSave: (task) => savedTask = task),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Preparar informe');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Detalles de tarea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Duración'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('60 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    expect(find.text('60 min'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.eco_rounded));
    await tester.pump(const Duration(milliseconds: 400));
    expect(savedTask?.durationMinutes, 60);
  });

  testWidgets('type, priority, and mood selectors use the new controls', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: InputBar(onSave: (_) {}),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Llamar a Pedro');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tarea'));
    await tester.pumpAndSettle();
    expect(find.text('Evento'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more_rounded), findsNothing);
    expect(find.byIcon(Icons.attach_file_rounded), findsNothing);

    await tester.tap(find.byTooltip('Detalles de tarea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Prioridad'));
    await tester.pumpAndSettle();
    expect(find.text('Baja'), findsOneWidget);
    expect(find.text('Media'), findsOneWidget);
    expect(find.text('Alta'), findsOneWidget);
    expect(find.byIcon(Icons.flag_rounded), findsNWidgets(3));

    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ánimo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Feliz'), findsOneWidget);
    expect(find.byTooltip('Meh'), findsOneWidget);
    expect(find.byTooltip('Molesto'), findsOneWidget);
    expect(find.byTooltip('Divertido'), findsNothing);
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _MemoryTaskStorage implements TaskStorage {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}

class _MemoryUserProfileStorage implements UserProfileStorage {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}

UserProfile _availableProfile() => UserProfile(
  usualAvailability: [
    WeeklyTimeRange(
      weekdays: Weekday.values.toSet(),
      startMinuteOfDay: 0,
      endMinuteOfDay: 1440,
    ),
  ],
);
