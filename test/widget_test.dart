// Cubre: la interfaz: captura, planificación con la esfera, completar, energía,
// perfil y calendario (casos 1-9, 18-20, 25, 29-30, 35).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodydo/algorithm/category_rules.dart';
import 'package:moodydo/main.dart';
import 'package:moodydo/models/category.dart';
import 'package:moodydo/models/daily_log.dart';
import 'package:moodydo/models/energy_state.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/app_settings_repository.dart';
import 'package:moodydo/services/daily_log_repository.dart';
import 'package:moodydo/services/scoped_storage.dart';
import 'package:moodydo/services/sound_service.dart';
import 'package:moodydo/services/time_format.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/state/device_preferences.dart';
import 'package:moodydo/state/session_controller.dart';
import 'package:moodydo/screens/welcome_screen.dart';
import 'package:moodydo/theme/app_theme.dart';
import 'package:moodydo/widgets/app_header.dart';
import 'package:moodydo/widgets/bottom_nav.dart';
import 'package:moodydo/widgets/day_timeline.dart';
import 'package:moodydo/widgets/moody_orb.dart';
import 'package:moodydo/widgets/profile_charts.dart';
import 'package:moodydo/widgets/recommendation_panel.dart';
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
        categories: CategoryRules.defaults(),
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
      satisfaction: 5,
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

/// Deja pasar la pausa breve de "analizando" del panel de la esfera.
Future<void> _settlePlanning(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

Finder _homeScrollable() => find.descendant(
  of: find.byKey(const ValueKey('home-scroll-view')),
  matching: find.byType(Scrollable),
).first;

/// Campo principal de la barra de creación.
Finder _mainField() => find.descendant(
  of: find.byKey(const ValueKey('task-input-bar')),
  matching: find.byType(TextField),
);

TextField _mainFieldWidget(WidgetTester tester) => tester.widget<TextField>(_mainField());

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_mainField(), text);
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Completa los datos obligatorios para planificar.
Future<void> _fillRequired(WidgetTester tester, {String category = 'Estudio'}) async {
  await _tapKey(tester, 'field-category');
  await _tapKey(tester, 'category-$category');
  await _tapKey(tester, 'field-priority');
  await _tapKey(tester, 'option-Media');
  await _tapKey(tester, 'field-satisfaction');
  await _tapKey(tester, 'option-Me da igual');
}

Future<void> _setDuration(WidgetTester tester, int minutes) async {
  await _tapKey(tester, 'field-time');
  await _tapKey(tester, 'time-tab-duration');
  await _tapKey(tester, 'duration-type');
  await tester.enterText(find.byKey(const ValueKey('duration-manual')), '$minutes');
  await tester.pump();
  await _tapKey(tester, 'duration-apply');
}

Finder _profileScroll() => find.descendant(of: find.byKey(const ValueKey('profile-scroll')), matching: find.byType(Scrollable)).first;

Future<void> _scrollProfileTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 250, scrollable: _profileScroll());
  await tester.pumpAndSettle();
}

Future<void> _openSettings(WidgetTester tester) async {
  final toggle = find.byKey(const ValueKey('settings-toggle'));
  await _scrollProfileTo(tester, toggle);
  await tester.tap(toggle);
  await tester.pumpAndSettle();
}

Future<void> _openNotes(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
  await tester.pumpAndSettle();
  final entry = find.byKey(const ValueKey('open-notes'));
  await _scrollProfileTo(tester, entry);
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

Future<void> _pressOrb(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('plan-send')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => TimeFormat.use24Hours = true);

  // Sin audio real en las pruebas; cada prueba puede observar lo que sonaría.
  setUp(() {
    Sounds.enabled = true;
    Sounds.player = (_) async {};
  });

  testWidgets('29. home answers the question of the day with its timeline', (tester) async {
    final harness = _Harness();
    await harness.ready(availability: true);
    await harness.addScheduled();
    await _pumpApp(tester, harness);

    expect(find.byType(MoodyOrb), findsWidgets);
    expect(find.byKey(const ValueKey('home-question')), findsOneWidget);
    expect(find.text('MoodyDo'), findsWidgets);
    expect(find.text('Escribir informe'), findsOneWidget);
    expect(find.text('0 de 1 listas'), findsOneWidget);
    // Disponible de 9 a 18 con una actividad de 10 a 11.
    expect(find.text('Libre · 2 h'), findsNothing);
    expect(find.text('Libre · 1 h'), findsOneWidget, reason: 'espacio de 9 a 10');
    expect(find.text('Libre · 7 h'), findsOneWidget, reason: 'espacio de 11 a 18');
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a free space on the timeline opens creation at that time', (tester) async {
    final harness = _Harness();
    await harness.ready(availability: true);
    await _pumpApp(tester, harness);

    await _tapKey(tester, 'free-09:00');
    expect(find.descendant(of: find.byKey(const ValueKey('value-time')), matching: find.text('09:00')), findsOneWidget);
  });

  testWidgets('header and navigation stay in sync while jumping across pages', (tester) async {
    final ready = _Harness();
    await ready.ready();
    await _pumpApp(tester, ready);

    await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-section-Calendario')), findsOneWidget);

    // Salto Calendario -> Perfil: el PageView pasa por Inicio. En ningún
    // fotograma el header ni la barra deben mostrar Inicio.
    await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final header = tester.widget<AppHeader>(find.byType(AppHeader));
      expect(header.isHome, isFalse, reason: 'fotograma $i');
      expect(header.sectionTitle, 'Perfil');
      expect(tester.widget<MoodyBottomNav>(find.byType(MoodyBottomNav)).selectedIndex, 2);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-section-Perfil')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-streak')), findsOneWidget);

    // Deslizar manualmente sí actualiza la sección.
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<AppHeader>(find.byType(AppHeader)).sectionTitle, 'Inicio');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the header shows streak, estimated energy and notifications; there is no side menu', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness, size: const Size(1280, 820));

    expect(find.byKey(const ValueKey('header-streak')), findsOneWidget);
    expect(find.byKey(const ValueKey('energy-input')), findsOneWidget);
    expect(find.byTooltip('Notificaciones'), findsOneWidget);
    expect(find.byType(MoodyBottomNav), findsOneWidget, reason: 'también en pantalla ancha');
    expect(find.byKey(const ValueKey('navigation-Perfil')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('energy level can be reported and persists', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('energy-input')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('energy-report')));
    await tester.pumpAndSettle();
    expect(find.text('Tu energía de hoy'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('check-in-save')));
    await tester.pumpAndSettle();

    expect(find.text('60'), findsOneWidget);
    expect((await harness.settings.load()).energyState!.currentEnergy, 60);
    expect((await harness.logs.loadAll()).single.energy, 60, reason: 'reemplaza el registro de hoy');
  });

  group('teclado', () {
    bool visible(WidgetTester tester) => tester.testTextInput.isVisible;

    Future<void> focusBarAndCloseKeyboard(WidgetTester tester) async {
      await tester.tap(_mainField());
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue);
      // Botón atrás del sistema: se oculta el teclado sin soltar el foco.
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pump();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      tester.testTextInput.hide();
      await tester.pump();
    }

    testWidgets('opening an existing task and closing it does not open it', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);

      await tester.tap(find.text('Escribir informe'));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
    });

    testWidgets('a task opened from the calendar does not open it', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled(title: 'Clase', hour: 10);
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clase'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('detail-title')), findsOneWidget);
      expect(visible(tester), isFalse);
    });

    testWidgets('energy, notifications, dates and navigation do not open it', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('energy-input')));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
      await tester.tap(find.byKey(const ValueKey('energy-report')));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
      await tester.tap(find.byKey(const ValueKey('check-in-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Semana siguiente'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
    });

    testWidgets('regression: a panel does not bring it back after it was closed with the back button', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await focusBarAndCloseKeyboard(tester);
      expect(_mainFieldWidget(tester).focusNode!.hasFocus, isFalse, reason: 'el campo suelta el foco');
      await tester.tap(find.byKey(const ValueKey('energy-input')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cerrar').evaluate().isEmpty ? find.text('Decir cómo me siento') : find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
    });

    testWidgets('regression: closing a panel does not return the focus to the bar', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);

      await tester.tap(_mainField());
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue);
      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(_mainFieldWidget(tester).focusNode!.hasFocus, isFalse);
    });

    testWidgets('rescheduling asks when without opening it until the field is tapped', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Lectura', hour: 15, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);

      await tester.tap(find.text('Lectura'));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'detail-reschedule');
      expect(find.byKey(const ValueKey('plan-when')), findsOneWidget);
      expect(visible(tester), isFalse);
      await tester.tap(find.byKey(const ValueKey('plan-when')));
      await tester.pump();
      expect(visible(tester), isTrue);
    });

    testWidgets('it opens when tapping the field and when creating from an empty space', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _tapKey(tester, 'free-09:00');
      expect(visible(tester), isTrue, reason: 'tocar un espacio es querer escribir');
    });
  });

  group('formato de hora', () {
    Future<void> use12Hours(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
      await tester.pumpAndSettle();
      await _openSettings(tester);
      await tester.tap(find.text('12 h'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('navigation-MoodyDo')));
      await tester.pumpAndSettle();
    }

    testWidgets('applies across screens and persists after reopening', (tester) async {
      final harness = _Harness();
      await harness.ready(availability: true);
      await harness.addScheduled(hour: 15);
      await _pumpApp(tester, harness);
      expect(find.text('15:00'), findsOneWidget);

      await use12Hours(tester);
      expect(find.text('3:00 p. m.'), findsOneWidget);
      expect(find.text('15:00'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pumpAndSettle();
      expect(find.text('2 p. m.'), findsOneWidget, reason: 'eje de la rejilla');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      final prefs = DevicePreferences(harness.storage);
      await prefs.load();
      expect(prefs.use24Hours, isFalse);
      expect(find.text('3:00 p. m.'), findsOneWidget);
    });

    testWidgets('the messages of the algorithm follow it', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Reunión', hour: 15);
      await _pumpApp(tester, harness);
      await use12Hours(tester);

      await _type(tester, 'Llamar al banco hoy a las 15:00');
      await _setDuration(tester, 30);
      await _fillRequired(tester, category: 'Deberes personales');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      final panel = find.byType(RecommendationPanel);
      expect(find.descendant(of: panel, matching: find.textContaining('p. m.')), findsWidgets);
      expect(find.descendant(of: panel, matching: find.textContaining(RegExp(r'\b\d{2}:\d{2}\b'))), findsNothing);
    });
  });

  group('captura', () {
    testWidgets('1. a note needs no category or schedule and stays out of planning', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await _type(tester, 'Quiero comprar un cuaderno');
      await _tapKey(tester, 'save-note');

      final note = (await harness.tasks.loadTasks()).single;
      expect(note.isNote, isTrue);
      expect(note.title, 'Comprar un cuaderno');
      expect(note.category, isNull);
      expect(note.scheduledDate, isNull);
      expect(_mainFieldWidget(tester).controller!.text, isEmpty);
      expect(find.text('Comprar un cuaderno'), findsNothing, reason: 'el Home es para planificar');
      await _openNotes(tester);
      expect(find.text('Comprar un cuaderno'), findsOneWidget);
      final date = tester.widget<Text>(find.byKey(ValueKey('note-date-${note.id}'))).data!;
      expect(date, contains('Creada'));
      expect(date, contains('08:00'));
    });

    testWidgets('2. a note becomes a planned task through the algorithm', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Comprar cuaderno',
        isNote: true,
        category: 'Deberes personales',
        importance: 1,
        satisfaction: 3,
        durationMinutes: 30,
        schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      ));
      await _pumpApp(tester, harness);

      await _openNotes(tester);
      await tester.tap(find.text('Comprar cuaderno'));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'detail-plan');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.isNote, isFalse);
      expect(task.scheduledStart, isNotNull);
    });

    testWidgets('2. converting an incomplete note asks for what is missing', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.tasks.addTask(Task(id: null, title: 'Idea suelta', isNote: true));
      await _pumpApp(tester, harness);

      await _openNotes(tester);
      await tester.tap(find.text('Idea suelta'));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'detail-plan');
      expect(find.text('Elige una categoría.'), findsOneWidget);
      final descendant = find.descendant(of: find.byType(TaskDetailPanel), matching: find.byKey(const ValueKey('category-search')));
      expect(descendant, findsOneWidget, reason: 'abre el control del dato que falta');
      expect((await harness.tasks.loadTasks()).single.isNote, isTrue);
    });

    testWidgets('3. a task with a date and no time can stay on that day', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Pagar el arriendo mañana durante media hora');
      await _fillRequired(tester, category: 'Deberes personales');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.ensureVisible(find.text('Guardar así'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar así'));
      await tester.pumpAndSettle();

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.title, 'Pagar el arriendo');
      expect(task.durationMinutes, 30);
      expect(task.scheduledDate, DateTime(2026, 10, 20));
      expect(task.scheduledHour, isNull);
    });

    testWidgets('4. "No lo sé" saves a task without duration and invents nothing', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Ordenar la habitación');
      await _fillRequired(tester, category: 'Deberes personales');
      await _pressOrb(tester);
      expect(find.text('Todavía necesitas indicar la duración.'), findsOneWidget);
      await _tapKey(tester, 'field-time');
      await _tapKey(tester, 'duration-unknown');
      expect(find.text('Duración: no lo sé'), findsOneWidget);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      expect(find.text('¿Cuánto crees que te tomará?'), findsOneWidget);
      // El panel de la esfera queda sobre la barra: se usa su propio control.
      await tester.tap(find.descendant(of: find.byType(RecommendationPanel), matching: find.byKey(const ValueKey('duration-unknown'))));
      await tester.pumpAndSettle();

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.durationMinutes, isNull);
      expect(task.scheduledDate, isNull);
      expect(task.isActive, isTrue);
    });

    testWidgets('5. an event takes its duration from start and end; it is fixed by default', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await tester.tap(find.byTooltip('Cambiar a evento'));
      await tester.pump();
      await _type(tester, 'Reunión de equipo hoy de 15 a 17');
      await _fillRequired(tester, category: 'Trabajo');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();

      final event = (await harness.tasks.loadTasks()).single;
      expect(event.isEvent, isTrue);
      expect(event.isFixed, isTrue);
      expect(event.scheduledHour, 15);
      expect(event.durationMinutes, 120);
    });

    testWidgets('an event asks for what is missing step by step and saves nothing', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await tester.tap(find.byTooltip('Cambiar a evento'));
      await tester.pump();
      await _type(tester, 'Sesión de tutoría');
      await _fillRequired(tester);
      await _pressOrb(tester);
      expect(find.text('Todavía necesitas indicar la fecha, la hora de inicio y la hora de fin.'), findsOneWidget);
      expect(await harness.tasks.loadTasks(), isEmpty);
      expect(_mainFieldWidget(tester).controller!.text, 'Sesión de tutoría');
    });

    testWidgets('6. an all-day event needs no time and blocks the day', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await tester.tap(find.byTooltip('Cambiar a evento'));
      await tester.pump();
      await _type(tester, 'Viaje familiar mañana');
      await _fillRequired(tester, category: 'Ocio y recreación');
      await _tapKey(tester, 'field-time');
      await tester.ensureVisible(find.byKey(const ValueKey('all-day-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('all-day-switch')), matching: find.byType(Switch)));
      await tester.pumpAndSettle();
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();

      final event = (await harness.tasks.loadTasks()).single;
      expect(event.allDay, isTrue);
      expect(event.scheduledDate, DateTime(2026, 10, 20));
      expect(event.scheduledHour, isNull);
    });

    testWidgets('7. nothing planned is saved without a confirmed category', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Estudiar programación durante dos horas');
      expect(tester.widget<Text>(find.byKey(const ValueKey('input-preview-title'))).data, 'Estudiar programación');
      final suggestion = find.byKey(const ValueKey('category-suggestion-Estudio'));
      expect(suggestion, findsOneWidget, reason: 'sugiere, no asigna');
      await _pressOrb(tester);
      expect(find.text('Todavía necesitas indicar la categoría, la prioridad y la satisfacción.'), findsOneWidget);
      expect(await harness.tasks.loadTasks(), isEmpty);

      await tester.tap(suggestion);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-category')), findsOneWidget);
      await _pressOrb(tester);
      expect(find.text('Todavía necesitas indicar la prioridad y la satisfacción.'), findsOneWidget);
      expect(await harness.tasks.loadTasks(), isEmpty);
    });

    testWidgets('8. the category selector filters as you type and uses a removable pill', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await _type(tester, 'Ir a cine');
      await _tapKey(tester, 'field-category');
      await tester.enterText(find.byKey(const ValueKey('category-search')), 'o');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-Ocio y recreación')), findsOneWidget);
      expect(find.byKey(const ValueKey('category-Deberes personales')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('category-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-Ocio y recreación')), findsNothing, reason: 'sin coincidencias no muestra nada');
      await tester.enterText(find.byKey(const ValueKey('category-search')), 'oc');
      await tester.pumpAndSettle();
      await _tapKey(tester, 'category-Ocio y recreación');

      expect(find.text('Ocio y recreación'), findsOneWidget);
      expect(find.byKey(const ValueKey('category-search')), findsNothing, reason: 'el texto de búsqueda desaparece');
      await _tapKey(tester, 'clear-category');
      expect(find.byKey(const ValueKey('value-category')), findsNothing);
    });

    testWidgets('9. choosing options keeps the text and the focus', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await tester.tap(_mainField());
      await _type(tester, 'Repasar apuntes');
      expect(_mainFieldWidget(tester).focusNode!.hasFocus, isTrue);

      await _tapKey(tester, 'field-priority');
      await _tapKey(tester, 'option-Alta');
      await _tapKey(tester, 'field-energy');
      await _tapKey(tester, 'option-Mucha');
      await _tapKey(tester, 'field-satisfaction');
      await _tapKey(tester, 'option-Me cuesta');

      final field = _mainFieldWidget(tester);
      expect(field.controller!.text, 'Repasar apuntes');
      expect(field.focusNode!.hasFocus, isTrue);
      expect(find.text('Prioridad alta'), findsOneWidget);
      expect(find.text('Energía mucha'), findsOneWidget);
      expect(find.text('Me cuesta'), findsOneWidget);

      // Al reabrir, la opción queda marcada; la X retira solo ese valor.
      await _tapKey(tester, 'value-energy');
      expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('option-Mucha'))).selected, isTrue);
      await _tapKey(tester, 'clear-energy');
      expect(find.text('Energía mucha'), findsNothing);
      expect(find.text('Prioridad alta'), findsOneWidget);
      expect(_mainFieldWidget(tester).controller!.text, 'Repasar apuntes');
    });

    testWidgets('a selector collapses after choosing and shows only the value', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await _type(tester, 'Repasar apuntes');
      await _tapKey(tester, 'field-priority');
      expect(find.byKey(const ValueKey('option-Baja')), findsOneWidget);
      await _tapKey(tester, 'option-Alta');
      expect(find.byKey(const ValueKey('option-Baja')), findsNothing, reason: 'se contrae');
      expect(find.byKey(const ValueKey('field-priority')), findsNothing, reason: 'ya no se pregunta');
      await _tapKey(tester, 'clear-priority');
      expect(find.byKey(const ValueKey('field-priority')), findsOneWidget, reason: 'se puede volver a elegir');

      await _setDuration(tester, 45);
      expect(find.byKey(const ValueKey('duration-apply')), findsNothing, reason: 'la duración se contrae');
      expect(find.text('45 min'), findsOneWidget);
      await _tapKey(tester, 'clear-duration');
      expect(find.text('45 min'), findsNothing);
    });

    testWidgets('9.5/9.6. the send button is dimmed until everything is complete', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);
      Color color() => (tester.widget<AnimatedContainer>(find.descendant(
        of: find.byKey(const ValueKey('plan-send')),
        matching: find.byType(AnimatedContainer),
      )).decoration! as BoxDecoration).color!;

      await _type(tester, 'Leer capítulo');
      final dimmed = color();
      await _pressOrb(tester);
      expect(find.text('Todavía necesitas indicar la categoría, la prioridad, la satisfacción y la duración.'), findsOneWidget);
      await _setDuration(tester, 30);
      await _fillRequired(tester);
      expect(color(), isNot(dimmed));
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();
      expect((await harness.tasks.loadTasks()).single.title, 'Leer capítulo');
    });

    testWidgets('several matching categories are offered and none is chosen silently', (tester) async {
      final harness = _Harness();
      await harness.ready();
      final base = (await harness.profiles.loadProfile())!;
      await harness.profiles.saveProfile(base.copyWith(categories: const [
        CategoryPreference(name: 'Trabajo', sharePercent: 40),
        CategoryPreference(name: 'Trabajo social', sharePercent: 30),
        CategoryPreference(name: 'Ocio, recreación y redes', sharePercent: 30),
      ]));
      await _pumpApp(tester, harness);

      await _type(tester, 'Trabajo de campo');
      expect(find.byKey(const ValueKey('category-suggestion-Trabajo')), findsOneWidget);
      expect(find.byKey(const ValueKey('category-suggestion-Trabajo social')), findsOneWidget);
      expect(find.byKey(const ValueKey('value-category')), findsNothing);
      await _tapKey(tester, 'suggestion-dismiss-Trabajo');
      expect(find.byKey(const ValueKey('category-suggestion-Trabajo')), findsNothing);

      await _type(tester, 'Jugar videojuegos un rato');
      expect(find.byKey(const ValueKey('category-suggestion-Ocio, recreación y redes')), findsOneWidget);
      await _tapKey(tester, 'category-suggestion-Ocio, recreación y redes');
      expect(find.byKey(const ValueKey('value-category')), findsOneWidget);
      expect(_mainFieldWidget(tester).controller!.text, 'Jugar videojuegos un rato', reason: 'el texto no se toca');
    });

    testWidgets('a manual duration and satisfaction reach the saved task', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Repasar apuntes');
      await _setDuration(tester, 50);
      expect(find.text('50 min'), findsOneWidget);
      await _tapKey(tester, 'field-category');
      await _tapKey(tester, 'category-Estudio');
      await _tapKey(tester, 'field-priority');
      await _tapKey(tester, 'option-Baja');
      await _tapKey(tester, 'field-satisfaction');
      await _tapKey(tester, 'option-Me cuesta');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.durationMinutes, 50);
      expect(task.satisfaction, 1);
      expect(task.mood, Mood.tired);
      expect(task.isFixed, isFalse, reason: 'una tarea es reprogramable por defecto');
      expect(_mainFieldWidget(tester).controller!.text, isEmpty);
    });
  });

  group('planificación con la esfera', () {
    testWidgets('asks for availability first and saves the choice', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await _type(tester, 'Preparar exposición');
      await _setDuration(tester, 60);
      await _fillRequired(tester);
      await _pressOrb(tester);

      expect(find.text('Disponibilidad habitual'), findsOneWidget);
      await tester.tap(find.text('Guardar disponibilidad'));
      await tester.pumpAndSettle();
      await _settlePlanning(tester);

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

    testWidgets('closing the panel keeps the draft and saves nothing', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Leer capítulo');
      await _setDuration(tester, 30);
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      expect(await harness.tasks.loadTasks(), isEmpty);
      expect(_mainFieldWidget(tester).controller!.text, 'Leer capítulo');
      final stats = (await harness.profiles.loadProfile())!.history.categoryStats.single;
      expect(stats.rejected, 1, reason: 'la memoria registra el rechazo');
    });

    testWidgets('18/19. a conflict with a fixed event explains it and never moves it', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Reunión', hour: 15);
      await _pumpApp(tester, harness);

      await _type(tester, 'Llamar al banco hoy a las 15:00');
      await _setDuration(tester, 30);
      await _fillRequired(tester, category: 'Deberes personales');
      await _pressOrb(tester);
      await _settlePlanning(tester);

      expect(find.text('A esa hora tienes Reunión, que no se puede mover.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();
      final tasks = await harness.tasks.loadTasks();
      expect(tasks.firstWhere((t) => t.title == 'Reunión').scheduledHour, 15);
      expect(tasks.firstWhere((t) => t.title != 'Reunión').scheduledStart, isNot(DateTime(2026, 10, 19, 15)));
    });

    testWidgets('rescheduling a fixed activity requires removing that condition first', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Cita fija', hour: 15);
      await _pumpApp(tester, harness);

      await tester.tap(find.text('Cita fija'));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'detail-reschedule');
      expect(find.text('Es fija'), findsOneWidget);
      await tester.tap(find.text('Dejarla como está'));
      await tester.pumpAndSettle();
      expect(find.text('¿Cuándo quieres hacer esta actividad?'), findsNothing);
      expect((await harness.tasks.loadTasks()).single.scheduledHour, 15);
    });

    testWidgets('23. rescheduling asks when, understands the answer and counts the move', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(
        title: 'Lectura',
        hour: 15,
        flexibility: TaskSchedulingFlexibility.reprogrammable,
      );
      await _pumpApp(tester, harness);

      await tester.tap(find.text('Lectura'));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'detail-reschedule');
      expect(find.text('¿Cuándo quieres hacer esta actividad?'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('plan-when')), 'mañana a las 10');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await _settlePlanning(tester);
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.scheduledStart, DateTime(2026, 10, 20, 10));
      expect(task.rescheduleCount, 1);
    });
  });

  group('completar', () {
    testWidgets('responds at once, plays its sound, asks how you feel and can be undone', (tester) async {
      final played = <AppSound>[];
      Sounds.player = (sound) async => played.add(sound);
      addTearDown(() => Sounds.player = (_) async {});
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await harness.settings.save(AppSettings(energyState: EnergyState(currentEnergy: 60, updatedAt: harness.now)));
      await _pumpApp(tester, harness);

      await tester.tap(find.byTooltip('Completar tarea'));
      await tester.pumpAndSettle();
      expect(find.text('¿Cómo te sientes para continuar?'), findsOneWidget);
      expect(played, [AppSound.complete]);
      expect((await harness.tasks.loadTasks()).single.isCompleted, isTrue, reason: 'ya está completada');

      await tester.tap(find.byKey(const ValueKey('actual-75')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('liked-5')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('feeling-good')));
      await tester.pumpAndSettle();

      var task = (await harness.tasks.loadTasks()).single;
      expect(task.energyFeedback, TaskEnergyFeedback.good);
      expect(task.actualDurationMinutes, 75);
      expect(task.actualSatisfaction, 5);
      expect(task.statsRecorded, isTrue);
      expect(find.text('1 de 1 listas'), findsOneWidget);
      var stats = (await harness.profiles.loadProfile())!.history.categoryStats.single;
      expect(stats.completed, 1);
      expect(stats.sumError, 15);

      await tester.tap(find.byTooltip('Marcar como pendiente'));
      await tester.pumpAndSettle();
      task = (await harness.tasks.loadTasks()).single;
      expect(task.isCompleted, isFalse);
      expect(task.energyFeedback, isNull);
      stats = (await harness.profiles.loadProfile())!.history.categoryStats.single;
      expect(stats.completed, 0);
    });

    testWidgets('silenced sounds do not play', (tester) async {
      final played = <AppSound>[];
      Sounds.player = (sound) async => played.add(sound);
      addTearDown(() => Sounds.player = (_) async {});
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
      await tester.pumpAndSettle();
      await _openSettings(tester);
      final sounds = find.byKey(const ValueKey('sounds-switch'));
      await tester.ensureVisible(sounds);
      await tester.pumpAndSettle();
      await tester.tap(sounds);
      await tester.pumpAndSettle();
      expect(Sounds.enabled, isFalse);
      await tester.tap(find.byKey(const ValueKey('navigation-MoodyDo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Completar tarea'));
      await tester.pumpAndSettle();
      expect(played, isEmpty);
      Sounds.enabled = true;
    });

    testWidgets('tired with demanding tasks left offers a break or another time', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Fácil', hour: 9);
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Exigente',
        category: 'Estudio',
        importance: 3,
        satisfaction: 3,
        complexity: 5,
        durationMinutes: 60,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 15,
        schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      ));
      await _pumpApp(tester, harness);

      await tester.tap(find.byTooltip('Completar tarea').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('feeling-tired')));
      await tester.pumpAndSettle();
      expect(find.text('¿Bajamos el ritmo?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('slow-continue')));
      await tester.pumpAndSettle();
      final exigente = (await harness.tasks.loadTasks()).firstWhere((t) => t.title == 'Exigente');
      expect(exigente.scheduledHour, 15, reason: 'nada se mueve sin consentimiento');
    });

    testWidgets('25. an overdue task asks what happened and each answer gives its state', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Vencida',
        category: 'Estudio',
        importance: 2,
        satisfaction: 3,
        durationMinutes: 30,
        deadline: DateTime(2026, 10, 17, 18),
        schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      ));
      await _pumpApp(tester, harness);

      await tester.scrollUntilVisible(find.text('Por resolver'), 200, scrollable: _homeScrollable());
      await tester.drag(_homeScrollable(), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Completar tarea'));
      await tester.pumpAndSettle();
      expect(find.text('¿Llegaste a realizarla?'), findsOneWidget);
      expect((await harness.tasks.loadTasks()).single.isClosed, isFalse);
      await tester.tap(find.byKey(const ValueKey('overdue-cancel')));
      await tester.pumpAndSettle();
      final task = (await harness.tasks.loadTasks()).single;
      expect(task.status, TaskStatus.cancelled);
      expect(find.text('Vencida'), findsNothing);
    });
  });

  group('energía', () {
    testWidgets('the panel registers a rest and the estimate goes up', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.settings.save(AppSettings(energyState: EnergyState(currentEnergy: 40, updatedAt: harness.now)));
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('energy-input')));
      await tester.pumpAndSettle();
      expect(find.text('Energía estimada: 40 %'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rest-nap')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rest-minutes-30')));
      await tester.pumpAndSettle();

      expect((await harness.settings.load()).energyState!.currentEnergy, greaterThan(40));
      final rest = (await harness.profiles.loadProfile())!.history.restStats.single;
      expect(rest.kind, RestKind.nap);
      expect(rest.totalMinutes, 30);
    });

    testWidgets('low energy is asked once a day and never blocks', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.settings.save(AppSettings(energyState: EnergyState(currentEnergy: 15, updatedAt: harness.now)));
      await _pumpApp(tester, harness);

      expect(find.textContaining('Tu energía estimada parece baja'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('low-good')));
      await tester.pumpAndSettle();
      expect((await harness.settings.load()).energyState!.currentEnergy, greaterThanOrEqualTo(50), reason: 'el reporte manda');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      expect(find.textContaining('Tu energía estimada parece baja'), findsNothing);
    });
  });

  testWidgets('a task can be deleted from its detail after confirmation', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled();
    await _pumpApp(tester, harness);

    await tester.tap(find.text('Escribir informe'));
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
    await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
    await tester.pumpAndSettle();
    await _openSettings(tester);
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

  testWidgets('routines are compact cards edited in a panel and the algorithm respects them', (tester) async {
    final harness = _Harness();
    await harness.withAvailability();
    final base = (await harness.profiles.loadProfile())!;
    await harness.profiles.saveProfile(base.copyWith(fixedRoutines: [
      FixedRoutine(
        name: 'Clases',
        timeRange: WeeklyTimeRange(weekdays: const {Weekday.monday, Weekday.wednesday}, startMinuteOfDay: 15 * 60, endMinuteOfDay: 16 * 60),
      ),
    ]));
    await _pumpApp(tester, harness);
    await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('range-Clases'));
    await tester.scrollUntilVisible(card, 300, scrollable: find.descendant(of: find.byKey(const ValueKey('profile-scroll')), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    expect(find.text('Lun, Mié · 15:00 – 16:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('range-name')), findsNothing, reason: 'sin formularios desplegados');

    await tester.tap(card);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('range-name')), 'Taller');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('range-day-friday')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-save')));
    await tester.pumpAndSettle();
    expect(find.text('Lun, Mié, Vie · 15:00 – 16:00'), findsOneWidget);
    var saved = (await harness.profiles.loadProfile())!.fixedRoutines.single;
    expect(saved.name, 'Taller');
    expect(saved.timeRange.weekdays, contains(Weekday.friday));

    await tester.tap(find.byKey(const ValueKey('navigation-MoodyDo')));
    await tester.pumpAndSettle();
    await _type(tester, 'Llamar al banco hoy a las 15:00');
    await _setDuration(tester, 30);
    await _fillRequired(tester, category: 'Deberes personales');
    await _pressOrb(tester);
    await _settlePlanning(tester);
    expect(find.textContaining('A esa hora tienes Taller'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-Taller')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-delete')));
    await tester.pumpAndSettle();
    expect((await harness.profiles.loadProfile())!.fixedRoutines, isEmpty);
  });

  testWidgets('profile screen edits availability ranges', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);

    await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Disponibilidad habitual'), 300, scrollable: find.descendant(of: find.byKey(const ValueKey('profile-scroll')), matching: find.byType(Scrollable)).first);
    expect(find.text('Disponibilidad habitual'), findsOneWidget);
    await tester.ensureVisible(find.text('Añadir horario').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir horario').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('time-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-end')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('time-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-day-monday')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-save')));
    await tester.pumpAndSettle();

    expect((await harness.profiles.loadProfile())!.usualAvailability, hasLength(1));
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
    await _type(tester, 'Una tarea con un título bastante largo para probar');
    await tester.tap(find.byKey(const ValueKey('navigation-Calendario')), warnIfMissed: false);
    await tester.pumpAndSettle();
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
    // Categorías: los porcentajes iniciales ya suman 100.
    expect(find.byKey(const ValueKey('share-bar')), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    // Sueño: rangos propuestos.
    expect(find.text('Me acuesto entre'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    // Franjas productivas: como máximo dos.
    await tester.tap(find.text('Durante la mañana'));
    await tester.pump();
    await tester.tap(find.text('Durante la noche'));
    await tester.pump();
    await tester.tap(find.text('Durante la tarde'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    // Días y horario.
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    // Actividades fijas: sin horas impuestas, se pueden omitir o añadir.
    expect(find.text('Almuerzo de 12:00 a 13:00'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('range-add')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('range-save'))).onPressed, isNull, reason: 'faltan datos');
    await tester.tap(find.byKey(const ValueKey('range-name-Almuerzo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('time-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-end')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('time-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-day-monday')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('range-save')));
    await tester.pumpAndSettle();
    expect(find.text('Almuerzo'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Así quedó tu perfil'), findsOneWidget);
    await tester.tap(find.text('Preparar mi perfil'));
    await tester.pump();
    // La secuencia final sigue en pantalla aunque el perfil ya esté guardado.
    expect((await harness.profiles.loadProfile())?.hasCompletedOnboarding, isTrue);
    expect(find.text('Así quedó tu perfil'), findsNothing);
    expect(find.byKey(const ValueKey('home-question')), findsNothing);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('saved-0')), findsOneWidget);
    for (var i = 0; i < 30 && find.byKey(const ValueKey('onboarding-understood')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Listo, ya estoy conociéndote mejor. Empecemos a planificar.'), findsOneWidget);
    for (var i = 0; i < 30 && find.byKey(const ValueKey('onboarding-configured')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Todo configurado'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final profile = (await harness.profiles.loadProfile())!;
    expect(profile.hasCompletedOnboarding, isTrue);
    expect(profile.usualAvailability.single.startMinuteOfDay, 8 * 60);
    final lunch = profile.fixedRoutines.single;
    expect(lunch.name, 'Almuerzo');
    expect(lunch.timeRange.weekdays, {Weekday.monday});
    expect(lunch.timeRange.startMinuteOfDay, 9 * 60);
    expect(lunch.timeRange.endMinuteOfDay, 10 * 60);
    expect(profile.categories, hasLength(4));
    expect(profile.sleepWindow, isNotNull);
    expect(profile.productivePeriods, {ProductivePeriod.morning, ProductivePeriod.night}, reason: 'máximo dos');
    expect(profile.perceivedLowEnergyPeriods, isEmpty, reason: 'no se pregunta lo que el algoritmo no necesita');

    // Primera apertura del día: registro de energía, que se puede omitir.
    expect(find.text('¡Buen día! ¿Cómo empiezas?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('check-in-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-question')), findsOneWidget);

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

  group('perfil', () {
    Finder scroll() => find.descendant(of: find.byKey(const ValueKey('profile-scroll')), matching: find.byType(Scrollable)).first;

    Future<_Harness> openProfile(WidgetTester tester, {UserProfile? profile}) async {
      final harness = _Harness();
      await harness.ready();
      if (profile != null) await harness.profiles.saveProfile(profile);
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
      await tester.pumpAndSettle();
      return harness;
    }

    testWidgets('3.2. a profile from before the new questions goes straight to Home', (tester) async {
      final harness = _Harness();
      await harness.profiles.saveProfile(UserProfile(
        onboardingCompletedAt: DateTime(2026, 1, 1),
        history: UserProfileHistory(processedFeedbackIds: const ['a']),
      ));
      await harness.logs.save(DailyLog(dateKey: DailyLog.keyFor(harness.now), skipped: true, updatedAt: harness.now));
      await _pumpApp(tester, harness);
      expect(find.byKey(const ValueKey('home-question')), findsOneWidget);
      expect(find.text('Actualicemos tu perfil'), findsNothing);
      expect((await harness.profiles.loadProfile())!.history.processedFeedbackIds, ['a']);
    });

    testWidgets('changing a percentage keeps the total at 100 and saves', (tester) async {
      final harness = await openProfile(tester);
      await _scrollProfileTo(tester, find.byKey(const ValueKey('edit-categories')));
      expect(find.byType(Slider), findsNothing, reason: 'en consulta no hay formularios');
      await tester.tap(find.byKey(const ValueKey('edit-categories')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('save-sleep')), findsNothing, reason: 'solo esa sección entra en edición');
      final slider = find.byKey(const ValueKey('share-slider-Estudio'));
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      tester.widget<Slider>(slider).onChanged!(60);
      await tester.pumpAndSettle();
      expect(find.text('60 %'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-categories'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing, reason: 'vuelve a consulta');

      final saved = (await harness.profiles.loadProfile())!;
      expect(saved.categories.firstWhere((c) => c.name == 'Estudio').sharePercent, 60);
      expect(saved.categories.fold<int>(0, (sum, c) => sum + c.sharePercent), 100);
      expect(saved.history.preferenceChanges, 1);
    });

    testWidgets('archiving keeps the category and respects the minimum of three', (tester) async {
      final harness = await openProfile(tester);
      await _scrollProfileTo(tester, find.byKey(const ValueKey('edit-categories')));
      await tester.tap(find.byKey(const ValueKey('edit-categories')));
      await tester.pumpAndSettle();
      final archive = find.byKey(const ValueKey('archive-Trabajo'));
      await tester.ensureVisible(archive);
      await tester.pumpAndSettle();
      await tester.tap(archive);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('archive-Estudio')), findsNothing, reason: 'con 3 ya no se puede');
      final save = find.byKey(const ValueKey('save-categories'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      final trabajo = (await harness.profiles.loadProfile())!.categories.firstWhere((c) => c.name == 'Trabajo');
      expect(trabajo.archived, isTrue);
    });

    testWidgets('recommendations show their source data and the category detail its metrics', (tester) async {
      final harness = _Harness();
      await harness.ready();
      final base = (await harness.profiles.loadProfile())!;
      await harness.profiles.saveProfile(base.copyWith(
        history: UserProfileHistory(categoryStats: const [
          CategoryStats(
            category: 'Estudio',
            durationSamples: 6,
            sumEstimatedMinutes: 360,
            sumActualMinutes: 540,
            sumError: 180,
            sumSquaredError: 5400,
            investedMinutes: 540,
            completed: 6,
            rescheduled: 1,
            notDone: 1,
          ),
        ]),
      ));
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Entrega reciente',
        category: 'Estudio',
        isCompleted: true,
        completedAt: DateTime(2026, 10, 16),
        statsRecorded: true,
      ));
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
      await tester.pumpAndSettle();

      final insight = find.text('Tus tareas de estudio suelen necesitar más tiempo del que estimas.');
      await tester.scrollUntilVisible(insight, 200, scrollable: scroll());
      expect(find.textContaining('6 tareas: estimas 60 min y tardas 90 min'), findsOneWidget);

      final open = find.byKey(const ValueKey('category-open-Estudio'));
      await tester.scrollUntilVisible(open, 200, scrollable: scroll());
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('+30 min'), findsOneWidget, reason: 'error promedio');
      expect(find.text('86 %'), findsOneWidget, reason: 'cumplimiento');
      expect(find.byKey(const ValueKey('retention-notice')), findsOneWidget);
      final detail = find.descendant(of: find.byKey(const ValueKey('category-detail')), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.byKey(const ValueKey('week-all')), 200, scrollable: detail);
      await tester.pumpAndSettle();
      expect(find.textContaining('Entrega reciente', findRichText: true), findsOneWidget);

      // Esta semana no la muestra; la anterior y "Todas" sí.
      await tester.tap(find.byKey(const ValueKey('week-previous')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Entrega reciente', findRichText: true), findsNothing);
      await tester.tap(find.byKey(const ValueKey('week-previous')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Entrega reciente', findRichText: true), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('week-all')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Entrega reciente', findRichText: true), findsOneWidget);
    });

    testWidgets('shows useful empty states and invents nothing without data', (tester) async {
      await openProfile(tester);
      expect(tester.widget<StatTile>(find.byKey(const ValueKey('stat-rate'))).value, '—');
      expect(tester.widget<StatTile>(find.byKey(const ValueKey('stat-time'))).value, '—');
      await _scrollProfileTo(tester, find.textContaining('Hacen falta al menos 3 actividades'));
      expect(find.byKey(const ValueKey('chart-parts')), findsNothing);
      await _scrollProfileTo(tester, find.textContaining('Aparecerán cuando haya registros'));
    });

    testWidgets('statistics come from real data and separate learned from configured', (tester) async {
      final harness = _Harness();
      await harness.ready();
      for (var i = 0; i < 4; i++) {
        await harness.tasks.addTask(Task(
          id: null,
          title: 'Hecha $i',
          category: 'Estudio',
          durationMinutes: 60,
          actualDurationMinutes: 80,
          actualSatisfaction: 5,
          satisfaction: 3,
          // Planificada de noche, pero terminada en la mañana.
          scheduledDate: DateTime(2026, 10, 12 + i),
          scheduledHour: 20,
          isCompleted: true,
          completedAt: DateTime(2026, 10, 12 + i, 9),
        ));
      }
      for (var i = 0; i < 3; i++) {
        await harness.logs.save(DailyLog(dateKey: DailyLog.keyFor(DateTime(2026, 10, 12 + i)), energy: 70, updatedAt: harness.now));
      }
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Perfil')));
      await tester.pumpAndSettle();

      expect(find.text('Aprendido'), findsOneWidget);
      expect(tester.widget<StatTile>(find.byKey(const ValueKey('stat-completed'))).value, '4');
      expect(tester.widget<StatTile>(find.byKey(const ValueKey('stat-rate'))).value, '100 %');
      await _scrollProfileTo(tester, find.byKey(const ValueKey('chart-parts')));
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('parts-summary'))).data,
        contains('mañana'),
        reason: 'cuenta cuándo se hizo, no cuándo estaba planificada',
      );
      await _scrollProfileTo(tester, find.byKey(const ValueKey('satisfaction-summary')));
      expect(find.textContaining('5,0 de 5 en 4'), findsOneWidget);
      await _scrollProfileTo(tester, find.text('Configurado por ti'));
    });

    testWidgets('sign out sits under the name and settings stay collapsed', (tester) async {
      await openProfile(tester);
      expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
      expect(find.byKey(const ValueKey('guest-register')), findsOneWidget);
      await _scrollProfileTo(tester, find.byKey(const ValueKey('settings-toggle')));
      expect(find.byKey(const ValueKey('sounds-switch')), findsNothing);
    });

    testWidgets('a category can be renamed from its detail', (tester) async {
      final harness = await openProfile(tester);
      final open = find.byKey(const ValueKey('category-open-Estudio'));
      await tester.scrollUntilVisible(open, 200, scrollable: scroll());
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-rename')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('category-rename-field')), 'Universidad');
      await tester.tap(find.byKey(const ValueKey('category-rename-save')));
      await tester.pumpAndSettle();
      final names = (await harness.profiles.loadProfile())!.categories.map((c) => c.name);
      expect(names, contains('Universidad'));
      expect(names, isNot(contains('Estudio')));
    });

    testWidgets('margins can be configured', (tester) async {
      final harness = await openProfile(tester);
      await _scrollProfileTo(tester, find.byKey(const ValueKey('edit-times')));
      expect(find.textContaining('Espera antes de preguntar'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-times')));
      await tester.pumpAndSettle();
      final grace = find.byKey(const ValueKey('grace-120'));
      await tester.ensureVisible(grace);
      await tester.pumpAndSettle();
      await tester.tap(grace);
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-times'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect((await harness.profiles.loadProfile())!.graceMinutes, 120);
    });

    testWidgets('explains how energy and memory work, and the streak rule', (tester) async {
      await openProfile(tester);
      final how = find.byKey(const ValueKey('how-it-works'));
      await _scrollProfileTo(tester, how);
      await tester.tap(how);
      await tester.pumpAndSettle();
      expect(find.textContaining('no una medición médica'), findsOneWidget);
      expect(find.byKey(const ValueKey('memory-explanation')), findsOneWidget);
      await tester.drag(scroll(), const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-streak')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(const ValueKey('streak-rule')), 200);
      expect(find.textContaining('Mide constancia'), findsOneWidget);
    });
  });

  testWidgets('the detail panel edits in place', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.tasks.addTask(Task(id: null, title: 'Sin nada'));
    await _pumpApp(tester, harness);

    await tester.scrollUntilVisible(find.text('Sin nada'), 200, scrollable: _homeScrollable());
    await tester.drag(_homeScrollable(), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sin nada'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('detail-title')), 'Con título nuevo');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('detail-save')));
    await tester.pumpAndSettle();
    expect((await harness.tasks.loadTasks()).single.title, 'Con título nuevo');
  });

  testWidgets('registration asks how to address the person; signing in does not', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(body: AuthPanel(register: true)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('¿Cómo quieres que te llame?'), findsOneWidget);
    await tester.tap(find.text('Ya tengo cuenta'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-name')), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'abrir el panel no abre el teclado');
  });

  group('calendario', () {
    testWidgets('untimed activities show two thin cards and a bubble that takes the grid space', (tester) async {
      final harness = _Harness();
      await harness.ready();
      for (var i = 1; i <= 6; i++) {
        await harness.tasks.addTask(Task(
          id: null,
          title: 'Sin hora $i',
          category: 'Estudio',
          scheduledDate: DateTime(harness.now.year, harness.now.month, harness.now.day),
          durationMinutes: 30,
        ));
      }
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sin hora'), findsNWidgets(2));
      expect(find.text('+4 actividades sin horario'), findsOneWidget);
      expect(find.byType(DayGrid), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('untimed-more')));
      await tester.pumpAndSettle();
      expect(find.byType(DayGrid), findsNothing, reason: 'ocupa su sitio temporalmente');
      expect(
        find.descendant(of: find.byKey(const ValueKey('untimed-list')), matching: find.text('Sin hora 6')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('untimed-close')));
      await tester.pumpAndSettle();
      expect(find.byType(DayGrid), findsOneWidget, reason: 'la rejilla vuelve y sigue funcionando');
      expect(find.textContaining('Sin hora'), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('untimed-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Semana siguiente'));
      await tester.pumpAndSettle();
      expect(find.byType(DayGrid), findsOneWidget, reason: 'cambiar de día la cierra');
    });

    testWidgets('with two or fewer untimed activities there is no bubble', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Sin hora',
        category: 'Estudio',
        scheduledDate: DateTime(harness.now.year, harness.now.month, harness.now.day),
        durationMinutes: 30,
      ));
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('untimed-more')), findsNothing);
      expect(find.text('Sin hora'), findsOneWidget);
    });

    testWidgets('expands from week to month and selects any date', (tester) async {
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

    testWidgets('shows the whole day and tapping an empty space creates at that time', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Clase', hour: 10);
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('navigation-Calendario')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('day-grid')), findsOneWidget);
      final block = find.text('Clase');
      expect(block, findsOneWidget);

      // Toca una hora y media después del inicio del bloque de las 10:00.
      final blockTop = tester.getTopLeft(find.ancestor(of: block, matching: find.byType(Material)).first);
      await tester.tapAt(Offset(blockTop.dx + 40, blockTop.dy + 75));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const ValueKey('value-time')), matching: find.text('11:00')), findsOneWidget);
      expect(find.byKey(const ValueKey('creating-block')), findsOneWidget, reason: 'señala dónde se crea');

      await _type(tester, 'Repasar');
      await _setDuration(tester, 30);
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.tap(find.byKey(const ValueKey('option-choose-0')));
      await tester.pumpAndSettle();
      final saved = (await harness.tasks.loadTasks()).firstWhere((t) => t.title == 'Repasar');
      expect(saved.scheduledStart, DateTime(2026, 10, 19, 11));
      expect(find.byKey(const ValueKey('creating-block')), findsNothing);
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
      await tester.tap(find.textContaining('Pendientes ('));
      await tester.pumpAndSettle();
      expect(find.text('Vencidas'), findsOneWidget);
      expect(find.text('Sin programar'), findsOneWidget);
      expect(find.text('Programadas'), findsOneWidget);
      expect(find.text('Informe vencido'), findsWidgets);
      expect(find.text('Leer sin fecha'), findsWidgets);
      expect(find.text('Clase programada'), findsWidgets);
    });
  });
}
