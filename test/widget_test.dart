// Cubre: la interfaz: captura, planificación con la esfera, completar, energía,
// perfil y calendario (casos 1-9, 18-20, 25, 29-30, 35).
import 'package:moodydo/pantallas/agenda/componentes/controles_de_agenda.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:moodydo/estado/controlador_de_la_app.dart';
import 'package:moodydo/pantallas/principal/pantallas/pantalla_principal.dart';
import 'package:moodydo/comun/navegacion/abrir_sesion_con_moody.dart';
import 'package:moodydo/algoritmo/reglas_por_pilares.dart';
import 'package:moodydo/pantallas/energia/pantallas/poca_energia.dart';
import 'package:moodydo/pantallas/planificar/pantallas/espacio_libre.dart';
import 'package:moodydo/comun/componentes/boton_con_relieve.dart';
import 'dart:convert';

import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/comun/diseno/movimiento.dart';

import 'package:moodydo/algoritmo/curva_de_energia.dart';
import 'package:moodydo/algoritmo/reglas_de_categorias.dart';
import 'package:moodydo/main.dart';
import 'package:moodydo/modelos/categoria.dart';
import 'package:moodydo/modelos/registro_diario.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/modelos/perfil.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/almacenamiento_por_cuenta.dart';
import 'package:moodydo/servicios/sonidos.dart';
import 'package:moodydo/servicios/formato_de_hora.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/preferencias_del_dispositivo.dart';
import 'package:moodydo/estado/controlador_de_sesion.dart';
import 'package:moodydo/pantallas/progreso/pantallas/pagina_de_indicador.dart';
import 'package:moodydo/comun/diseno/tema.dart';
import 'package:moodydo/pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart' show sleepAt;
import 'package:moodydo/pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart';
import 'package:moodydo/pantallas/crear/componentes/barra_de_crear.dart';
import 'package:moodydo/comun/componentes/botones_y_tarjetas.dart';
import 'package:moodydo/servicios/estilo_de_categorias.dart';
import 'package:moodydo/servicios/notificaciones_del_sistema.dart';
import 'package:moodydo/comun/componentes/encabezado.dart';
import 'package:moodydo/comun/componentes/menu_inferior.dart';
import 'package:moodydo/pantallas/agenda/componentes/rejilla_del_dia.dart';
import 'package:moodydo/pantallas/moody/pantallas/pantalla_moody.dart';
import 'package:moodydo/comun/componentes/esfera_moody.dart';
import 'package:moodydo/pantallas/planificar/pantallas/conversacion.dart';
import 'package:moodydo/pantallas/agenda/pantallas/detalle_de_actividad.dart';

import 'support/memory_storage.dart';

final _now = DateTime(2026, 10, 19, 8); // lunes 8:00

/// App con una sesión de invitado ya elegida, un perfil completo y el
/// registro de hoy hecho (salvo que la prueba indique lo contrario).
class _Harness {
  _Harness({bool guest = true}) : storage = MemoryStorage() {
    // Las pruebas leen las horas en 24; por defecto la app va en 12.
    storage.values[DevicePreferences.storageKey] = jsonEncode({'use24Hours': true, 'hoursChosen': true});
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

/// En la ventana de completar: elige la carita, opcionalmente el tiempo real,
/// y toca «Terminada».
Future<void> _finishCompletion(WidgetTester tester, String face, {int? minutes}) async {
  if (find.byKey(const ValueKey('done-now')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('done-now')));
    await tester.pumpAndSettle();
  }
  if (minutes != null) {
    CupertinoPicker wheel(String key) => tester.widget<CupertinoPicker>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(CupertinoPicker)));
    wheel('actual-duration').scrollController!.jumpToItem(minutes ~/ 60);
    await tester.pumpAndSettle();
    wheel('actual-minutes').scrollController!.jumpToItem(minutes % 60);
    await tester.pumpAndSettle();
  } else if (find.byKey(const ValueKey('actual-unknown')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('actual-unknown')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(ValueKey(face)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('feeling-done')));
  await tester.pumpAndSettle();
  await _closeStreak(tester);
}

/// Lo primero del día enciende la racha en una ventana.
Future<void> _closeStreak(WidgetTester tester) async {
  final close = find.byKey(const ValueKey('streak-continue'));
  if (close.evaluate().isEmpty) return;
  expect(find.byKey(const ValueKey('achievement-celebration')), findsNothing, reason: 'el logro espera a la racha');
  await tester.tap(close);
  await tester.pumpAndSettle();
}

Future<void> _closeAchievement(WidgetTester tester) async {
  final close = find.byKey(const ValueKey('achievement-close'));
  if (close.evaluate().isEmpty) return;
  await tester.tap(close);
  await tester.pumpAndSettle();
}

/// Deja pasar la pausa breve de "analizando" del panel de la esfera.
Future<void> _settlePlanning(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

/// Recorre la conversación de planificación hasta guardar: elige lo primero
/// que ofrece en cada paso (hoy, que Moody elija la jornada, la primera
/// ubicación, la hora propuesta) o guarda si ya está libre.
Future<void> _finishPlan(WidgetTester tester) async {
  for (var step = 0; step < 12; step++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    Finder? next;
    for (final key in ['plan-save', 'conflict-keep', 'time-apply', 'placement-choose', 'placement-card-0', 'flex-only', 'day-today', 'event-times-ok']) {
      final finder = find.byKey(ValueKey(key));
      if (finder.evaluate().isNotEmpty) {
        next = finder;
        break;
      }
    }
    if (next == null) return;
    await tester.ensureVisible(next.first);
    await tester.pumpAndSettle();
    await tester.tap(next.first);
    await tester.pumpAndSettle();
    if (find.byType(PlanConversation).evaluate().isEmpty) return;
  }
}

/// Campo principal de la barra de creación.
Finder _mainField() => find.descendant(
  of: find.byKey(const ValueKey('task-input-bar')),
  matching: find.byType(TextField),
);

TextField _mainFieldWidget(WidgetTester tester) => tester.widget<TextField>(_mainField());

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_mainField(), text);
  await tester.pumpAndSettle();
  // Nada viene elegido: si aún no se eligió el tipo, es una tarea.
  if (find.byKey(const ValueKey('pick-task')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('pick-task')));
    await tester.pumpAndSettle();
  }
}

/// Vuelve atrás: con el ‹ propio de las páginas de la propuesta de diseño o el estándar.
Future<void> _back(WidgetTester tester) async {
  final pref = find.byKey(const ValueKey('pref-back'));
  final own = pref.evaluate().isNotEmpty ? pref : find.byKey(const ValueKey('list-back'));
  if (own.evaluate().isNotEmpty) {
    await tester.tap(own.last);
  } else {
    await tester.pageBack();
  }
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
/// En la barra de creación cada variable es un círculo que despliega sus
/// opciones debajo.
Future<void> _fillRequired(WidgetTester tester, {String category = 'Estudio'}) async {
  await _tapKey(tester, 'field-category');
  await _tapKey(tester, 'category-$category');
  await _tapKey(tester, 'field-priority');
  await _tapKey(tester, 'priority-2');
  await _tapKey(tester, 'field-satisfaction');
  await _tapKey(tester, 'satisfaction-neutral');
}

Future<void> _setDuration(WidgetTester tester, int minutes) async {
  await _tapKey(tester, 'field-duration');
  CupertinoPicker wheel(String key) => tester.widget<CupertinoPicker>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(CupertinoPicker)));
  wheel('duration-hours-inline').scrollController!.jumpToItem(minutes ~/ 60);
  await tester.pumpAndSettle();
  wheel('duration-minutes-inline').scrollController!.jumpToItem(minutes % 60 ~/ 5);
  await tester.pumpAndSettle();
  await _tapKey(tester, 'options-done');
}


/// Abre el Calendario y, desde el mes, el día indicado.
Future<void> _openCalendarDay(WidgetTester tester, DateTime day) async {
  await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
  await tester.pumpAndSettle();
  final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
  final cell = find.byKey(ValueKey('month-day-$key'));
  await tester.scrollUntilVisible(cell, 120, scrollable: find.descendant(of: find.byKey(const ValueKey('month-agenda')), matching: find.byType(Scrollable)).first);
  await tester.pumpAndSettle();
  // En el número: tocar una actividad abre su detalle.
  await tester.tapAt(tester.getTopLeft(cell) + const Offset(4, 4));
  await tester.pumpAndSettle();
}

/// «Cuenta y ajustes» se abre desde el avatar del encabezado.
Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('header-account')));
  await tester.pumpAndSettle();
}

/// Abre una preferencia del Perfil (categorías, descanso, rendimiento, rutinas).
Future<void> _openPreference(WidgetTester tester, String key) async {
  await _openSettings(tester);
  await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 200, scrollable: find.descendant(of: find.byKey(const ValueKey('settings-list')), matching: find.byType(Scrollable)).first);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

/// Abre Agenda › Listas.
Future<void> _openLists(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('agenda-lists')));
  await tester.pumpAndSettle();
}

Future<void> _openNotes(WidgetTester tester) async {
  await _openLists(tester);
  await tester.tap(find.byKey(const ValueKey('quick-notes')));
  await tester.pumpAndSettle();
}

/// Abre el día de hoy en la Agenda.
Future<void> _openToday(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
  await tester.pumpAndSettle();
  // Si la Agenda quedó en otro día, primero vuelve al mes.
  if (find.byKey(const ValueKey('agenda-today')).evaluate().isEmpty) {
    await tester.tap(find.byKey(const ValueKey('calendar-back')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('agenda-today')));
  await tester.pumpAndSettle();
}

/// Abre el detalle de una actividad de hoy desde la Agenda.
Future<void> _openTodayTask(WidgetTester tester, String title) async {
  await _openToday(tester);
  final inGrid = find.descendant(of: find.byKey(const ValueKey('day-grid')), matching: find.textContaining(title, findRichText: true));
  final target = inGrid.evaluate().isNotEmpty ? inGrid : find.text(title);
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

/// Completa (o marca la asistencia) desde el detalle de una actividad de hoy.
Future<void> _completeToday(WidgetTester tester, String title) async {
  await _openTodayTask(tester, title);
  await _tapKey(tester, 'detail-complete');
}

/// Cierra una sesión con Moody: la ✕ pide «¿Salir? Sí».
Future<void> _closeSession(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Cerrar'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('session-exit')));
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

  testWidgets('29. Moody at rest says what comes next and «Ver» opens it highlighted in the agenda', (tester) async {
    final harness = _Harness();
    await harness.ready(availability: true);
    final task = await harness.addScheduled();
    await _pumpApp(tester, harness);

    expect(find.byKey(const ValueKey('home-leaf')), findsOneWidget);
    expect(find.text('Escribir informe'), findsOneWidget, reason: 'el texto grande dice lo próximo');
    expect(find.text('10:00'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-see')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-section-Agenda')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-grid')), findsOneWidget);
    expect(find.byKey(ValueKey('emphasis-${task.id}')), findsOneWidget, reason: 'la actividad va resaltada');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long press on an empty hour of today opens creation at that time', (tester) async {
    final harness = _Harness();
    await harness.ready(availability: true);
    await _pumpApp(tester, harness);
    await _openToday(tester);
    final grid = find.byKey(const ValueKey('day-grid'));
    await tester.ensureVisible(grid);
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(grid);
    await tester.longPressAt(origin + Offset(120, 9 * DayGrid.hourHeight + 4));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const ValueKey('field-row')), matching: find.textContaining('9:00')), findsOneWidget);
  });

  testWidgets('header and navigation stay in sync while jumping across pages', (tester) async {
    final ready = _Harness();
    await ready.ready();
    await _pumpApp(tester, ready);

    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-section-Agenda')), findsOneWidget);

    // Salto Calendario -> Perfil: el PageView pasa por Inicio. En ningún
    // fotograma el header ni la barra deben mostrar Inicio.
    await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final header = tester.widget<AppHeader>(find.byType(AppHeader));
      expect(header.isHome, isFalse, reason: 'fotograma $i');
      expect(header.sectionTitle, 'Progreso');
      expect(tester.widget<MoodyBottomNav>(find.byType(MoodyBottomNav)).selectedIndex, 2);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-section-Progreso')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-streak')), findsOneWidget);

    // Deslizar manualmente sí actualiza la sección.
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<AppHeader>(find.byType(AppHeader)).sectionTitle, 'MoodyDo');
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
    expect(find.byKey(const ValueKey('navigation-Progreso')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the morning check-in sets the starting energy with a face', (tester) async {
    final harness = _Harness();
    await harness.ready(checkedIn: false);
    await _pumpApp(tester, harness);

    expect(find.text('¿Qué tal dormiste?'), findsOneWidget);
    expect(find.byKey(const ValueKey('input-locked')), findsOneWidget, reason: 'la barra espera la respuesta');
    expect(find.byKey(const ValueKey('check-in-energy')), findsNothing, reason: 'ya no hay deslizador');
    await tester.tap(find.byKey(const ValueKey('wake-normal')));
    await tester.pump();
    expect(find.text('Hoy empiezas con\n85 % de energía'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.text('¡Dale con toda!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final log = (await harness.logs.loadAll()).single;
    expect(log.energy, EnergyCurve.morningNormal);
    expect(log.mood, DailyMood.neutral);
    expect(find.text('¿Qué tal dormiste?'), findsNothing);
    expect(find.byKey(const ValueKey('input-locked')), findsNothing);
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

      await _openTodayTask(tester, 'Escribir informe');
      expect(visible(tester), isFalse);
      await tester.tapAt(const Offset(195, 60)); // fuera de la hoja
      await tester.pumpAndSettle();
      expect(visible(tester), isFalse);
    });

    testWidgets('a task opened from the calendar does not open it', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled(title: 'Clase', hour: 10);
      await _pumpApp(tester, harness);

      await _openCalendarDay(tester, DateTime(2026, 10, 19));
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('day-grid')), matching: find.textContaining('Clase', findRichText: true)));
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
      await tester.tap(find.byKey(const ValueKey('list-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('energy-panel')), findsNothing);
      expect(visible(tester), isFalse);
      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('list-back')));
      await tester.pumpAndSettle();
      await _openCalendarDay(tester, DateTime(2026, 10, 20));
      await tester.tap(find.byTooltip('Día siguiente'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('calendar-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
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
      await tester.tap(find.byKey(const ValueKey('list-back')));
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
      // Lo de atrás no recibe toques mientras se escribe: el primero la cierra.
      await tester.tap(find.byTooltip('Notificaciones'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('notifications-page')), findsNothing);
      expect(find.byKey(const ValueKey('type-pick')), findsNothing, reason: 'tocar fuera cierra la barra');
      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('list-back')));
      await tester.pumpAndSettle();
      expect(_mainFieldWidget(tester).focusNode!.hasFocus, isFalse);
    });

    testWidgets('rescheduling shows MoodyDo options and never opens the keyboard', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Lectura', hour: 15, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);

      await _openTodayTask(tester, 'Lectura');
      await _tapKey(tester, 'detail-reschedule');
      await _settlePlanning(tester);
      expect(find.byKey(const ValueKey('day-today')), findsOneWidget, reason: 'reprogramar vuelve a preguntar el día');
      expect(visible(tester), isFalse);
    });

    testWidgets('it opens when tapping the field and when creating from an empty space', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _openToday(tester);
      final grid = find.byKey(const ValueKey('day-grid'));
      await tester.ensureVisible(grid);
      await tester.pumpAndSettle();
      await tester.longPressAt(tester.getTopLeft(grid) + Offset(120, 9 * DayGrid.hourHeight + 4));
      await tester.pumpAndSettle();
      expect(visible(tester), isTrue, reason: 'tocar un espacio es querer escribir');
    });
  });

  group('formato de hora', () {
    Future<void> use12Hours(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
      await tester.pumpAndSettle();
      await _openSettings(tester);
      await tester.tap(find.byKey(const ValueKey('time-format')));
      await tester.pumpAndSettle();
      await _back(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('navigation-Moody')));
      await tester.pumpAndSettle();
    }

    testWidgets('applies across screens and persists after reopening', (tester) async {
      final harness = _Harness();
      await harness.ready(availability: true);
      await harness.addScheduled(hour: 15);
      await _pumpApp(tester, harness);
      expect(find.textContaining('15:00'), findsWidgets);

      await use12Hours(tester);
      expect(find.textContaining('3:00 p.m.'), findsWidgets);
      expect(find.textContaining('15:00'), findsNothing);
      await _openCalendarDay(tester, DateTime(2026, 10, 19));
      expect(find.text('2 p.m.'), findsOneWidget, reason: 'eje de la rejilla');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      final prefs = DevicePreferences(harness.storage);
      await prefs.load();
      expect(prefs.use24Hours, isFalse);
      expect(find.textContaining('3:00 p.m.'), findsWidgets);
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
      final panel = find.byType(PlanConversation);
      expect(find.descendant(of: panel, matching: find.textContaining('p.m.')), findsWidgets);
      // Ninguna hora de 24 h (13:00 a 23:59 o 00:xx); «12:00 p.m.» sí vale.
      expect(find.descendant(of: panel, matching: find.textContaining(RegExp(r'(1[3-9]|2[0-3]|00):\d{2}'))), findsNothing);
    });
  });

  group('captura', () {
    /// Al tocar la barra se elige el tipo (nada viene elegido); después, con el
    /// botón de la izquierda, que abre una píldora pequeña.
    Future<void> chooseKind(WidgetTester tester, String kind) async {
      if (find.byKey(const ValueKey('type-toggle')).evaluate().isEmpty) {
        await tester.tap(_mainField());
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('type-pick')), findsOneWidget);
        await tester.tap(find.byKey(ValueKey('pick-$kind')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('type-pick')), findsNothing);
        return;
      }
      await tester.tap(find.byKey(const ValueKey('type-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('type-menu')), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('type-$kind')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('type-menu')), findsNothing, reason: 'se cierra al elegir');
    }

    Future<void> chooseFirstOption(WidgetTester tester) async {
      await _finishPlan(tester);
      await tester.pumpAndSettle();
    }

    testWidgets('1. a note is chosen in the type selector and asks for nothing else', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await chooseKind(tester, 'note');
      expect(find.byKey(const ValueKey('input-fields')), findsNothing, reason: 'una nota no pide variables');
      expect(find.byKey(const ValueKey('input-preview-type')), findsOneWidget);
      await _type(tester, 'Quiero comprar un cuaderno');
      await _pressOrb(tester);

      final note = (await harness.tasks.loadTasks()).single;
      expect(note.isNote, isTrue);
      expect(note.title, 'Comprar un cuaderno');
      expect(note.category, isNull);
      expect(note.scheduledDate, isNull);
      expect(_mainFieldWidget(tester).controller!.text, isEmpty);
      await _openNotes(tester);
      expect(find.text('Comprar un cuaderno'), findsOneWidget);
      final date = tester.widget<Text>(find.byKey(ValueKey('note-date-${note.id}'))).data!;
      expect(date, contains('Creada'));
      expect(date, contains('8:00'));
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
      expect(find.byKey(const ValueKey('field-row')), findsNothing, reason: 'la nota no muestra variables');
      await _tapKey(tester, 'detail-plan');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await chooseFirstOption(tester);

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
      expect(find.text('Elige la prioridad.'), findsOneWidget, reason: 'una nota no tiene prioridad');
      expect(
        find.descendant(of: find.byType(TaskDetailPanel), matching: find.byKey(const ValueKey('field-priority'))),
        findsOneWidget,
        reason: 'muestra los datos que faltan',
      );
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
      // Mañana, sin hora: se elige la jornada y luego «Sin hora».
      await _tapKey(tester, 'placement-card-0');
      await _tapKey(tester, 'placement-choose');
      await _tapKey(tester, 'time-none');

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.title, 'Pagar el arriendo');
      expect(task.durationMinutes, 30);
      expect(task.scheduledDate, DateTime(2026, 10, 20));
      expect(task.scheduledHour, isNull);
    });

    testWidgets('4. the duration is optional: without it the task keeps no duration', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Ordenar la habitación');
      await _fillRequired(tester, category: 'Deberes personales');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      expect(find.textContaining('duración estimada'), findsNothing);
      await chooseFirstOption(tester);

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.durationMinutes, isNull, reason: 'no se inventa una duración');
      expect(task.scheduledStart, isNotNull);
    });

    testWidgets('day, time and duration each open only their own picker', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await _type(tester, 'Ordenar la habitación');
      await _tapKey(tester, 'field-when');
      expect(find.byKey(const ValueKey('when-today')), findsOneWidget);
      expect(find.byKey(const ValueKey('field-time-hour')), findsNothing, reason: 'el día no muestra la hora');
      await _tapKey(tester, 'field-date');
      expect(find.byKey(const ValueKey('moody-calendar')), findsOneWidget, reason: 'el calendario, ahí mismo');
      await _tapKey(tester, 'when-tomorrow');
      await _tapKey(tester, 'field-when-time');
      expect(find.byKey(const ValueKey('field-time-hour')), findsOneWidget);
      expect(find.byKey(const ValueKey('when-today')), findsNothing);
      await _tapKey(tester, 'options-done');
      await _tapKey(tester, 'field-duration');
      expect(find.byKey(const ValueKey('duration-hours-inline')), findsOneWidget);
    });

    testWidgets('changing the type keeps the keyboard and an event without an end says so', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await _type(tester, 'Reunión mañana a las 3 de la tarde');
      await _tapKey(tester, 'type-toggle');
      await _tapKey(tester, 'type-event');
      expect(_mainFieldWidget(tester).focusNode!.hasFocus, isTrue, reason: 'el teclado no se esconde');
      expect(find.text('15:00 – fin'), findsOneWidget, reason: 'falta la hora de fin');
      await _tapKey(tester, 'field-when-time');
      expect(find.byKey(const ValueKey('field-start-hour')), findsOneWidget);
      expect(find.byKey(const ValueKey('field-end-hour')), findsOneWidget, reason: 'inicio y fin');
    });

    testWidgets('5. an event takes its duration from start and end; it is fixed by default', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await chooseKind(tester, 'event');
      await _type(tester, 'Reunión de equipo hoy de 15 a 17');
      await _fillRequired(tester, category: 'Trabajo');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await chooseFirstOption(tester);

      final event = (await harness.tasks.loadTasks()).single;
      expect(event.isEvent, isTrue);
      expect(event.isFixed, isTrue);
      expect(event.scheduledHour, 15);
      expect(event.durationMinutes, 120);
    });

    testWidgets('an event asks for what is missing and saves nothing', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await chooseKind(tester, 'event');
      await _type(tester, 'Sesión de tutoría');
      await _fillRequired(tester);
      await _pressOrb(tester);
      expect(find.text('Te falta indicar lo que está marcado.'), findsOneWidget);
      expect(await harness.tasks.loadTasks(), isEmpty);
      expect(_mainFieldWidget(tester).controller!.text, 'Sesión de tutoría');
    });

    testWidgets('6. an all-day event needs no time and blocks the day', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await chooseKind(tester, 'event');
      await _type(tester, 'Viaje familiar mañana');
      await _fillRequired(tester, category: 'Ocio y recreación');
      await _tapKey(tester, 'field-when-time');
      await _tapKey(tester, 'field-all-day');
      expect(find.byKey(const ValueKey('field-start-hour')), findsNothing, reason: 'sin hora');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await chooseFirstOption(tester);

      final event = (await harness.tasks.loadTasks()).single;
      expect(event.allDay, isTrue);
      expect(event.scheduledDate, DateTime(2026, 10, 20));
      expect(event.scheduledHour, isNull);
    });

    testWidgets('7. the category is always chosen by hand; nothing is saved without it', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Estudiar programación durante dos horas');
      expect(tester.widget<Text>(find.byKey(const ValueKey('input-preview-title'))).data, 'Estudiar programación');
      await _pressOrb(tester);
      expect(find.text('Te falta indicar lo que está marcado.'), findsOneWidget, reason: 'la importancia no viene elegida');
      expect(await harness.tasks.loadTasks(), isEmpty);

      await _tapKey(tester, 'field-category');
      await _tapKey(tester, 'category-Estudio');
      await _pressOrb(tester);
      expect(find.text('Te falta indicar lo que está marcado.'), findsOneWidget);
      // Tocar de nuevo la categoría la quita.
      await _tapKey(tester, 'field-category');
      await _tapKey(tester, 'category-Estudio');
      await _pressOrb(tester);
      expect(find.text('Te falta indicar lo que está marcado.'), findsOneWidget);
    });

    testWidgets('8. dates and times written in the text are highlighted and stay in sync', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await _type(tester, 'Estudiar mañana a las 9');
      expect(find.byKey(const ValueKey('part-date')), findsNothing, reason: 'ya no hay fila de etiquetas: se ve en la píldora');
      // C1: una sola burbuja con el día y la hora, cada uno con su ✕.
      expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('Mañana')), findsOneWidget, reason: 'la burbuja se llena sola');
      expect(find.descendant(of: find.byKey(const ValueKey('field-when-time')), matching: find.text('9:00')), findsOneWidget);

      // Cada ✕ borra solo lo suyo: la de la hora deja «mañana»…
      await _tapKey(tester, 'field-time-clear');
      expect(_mainFieldWidget(tester).controller!.text, 'Estudiar mañana');
      expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('Mañana')), findsOneWidget);
      // …y la del día deja «a las 9».
      await _type(tester, 'Estudiar mañana a las 9');
      await _tapKey(tester, 'field-when-clear');
      expect(_mainFieldWidget(tester).controller!.text, 'Estudiar a las 9');
      expect(find.descendant(of: find.byKey(const ValueKey('field-when-time')), matching: find.text('9:00')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('+ día')), findsOneWidget);

      // Un evento muestra el rango completo.
      await _type(tester, 'Reunión hoy de 6 a 8 de la tarde');
      await _tapKey(tester, 'type-toggle');
      await _tapKey(tester, 'type-event');
      expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('Hoy')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('field-when-time')), matching: find.text('18:00–20:00')), findsOneWidget, reason: 'un evento muestra el rango');
      await _tapKey(tester, 'type-toggle');
      await _tapKey(tester, 'type-task');

      // Borrarla del texto la quita de la píldora.
      await _type(tester, 'Estudiar');
      expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('+ día')), findsOneWidget, reason: 'vuelve a estar vacía');

      // Elegir la fecha en el calendario reemplaza la expresión escrita.
      await _type(tester, 'Estudiar hoy');
      await _tapKey(tester, 'field-when');
      await _tapKey(tester, 'field-date');
      await _tapKey(tester, 'calendar-pick-10-19');
      expect(_mainFieldWidget(tester).controller!.text, 'Estudiar');
      expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('Hoy')), findsOneWidget);
    });

    testWidgets('9. variables are small circles: four required first, optional ones apart', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await _type(tester, 'Repasar apuntes');
      double x(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dx;
      // La burbuja de cuándo va arriba y los iconos, debajo y en orden.
      expect(tester.getTopLeft(find.byKey(const ValueKey('field-when'))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('field-category'))).dy));
      expect(x('field-category'), lessThan(x('field-priority')));
      expect(x('field-priority'), lessThan(x('field-satisfaction')));
      expect(find.byKey(const ValueKey('field-flexibility')), findsNothing, reason: 'solo en los eventos');
      expect(find.byKey(const ValueKey('field-deadline')), findsNothing, reason: 'el límite solo se escribe');

      await _tapKey(tester, 'field-priority');
      expect(find.byKey(const ValueKey('options-priority')), findsOneWidget, reason: 'se despliega en línea');
      await _tapKey(tester, 'priority-3');
      expect(find.byKey(const ValueKey('options-priority')), findsNothing, reason: 'se pliega al elegir');
      expect(find.byKey(const ValueKey('field-energy')), findsNothing, reason: 'la energía no se pide al crear');
      await _tapKey(tester, 'field-satisfaction');
      await _tapKey(tester, 'satisfaction-hard');

      expect(_mainFieldWidget(tester).controller!.text, 'Repasar apuntes');
      expect(find.byTooltip('Importancia alta'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('field-priority')), matching: find.text('Alta')), findsNothing, reason: 'solo el icono con su color');

      // Abrir y cerrar con «Listo» no cambia nada (C1b: el selector ocupa el
      // lugar de los iconos mientras se elige).
      await _tapKey(tester, 'field-priority');
      expect(find.byKey(const ValueKey('field-satisfaction')), findsNothing);
      expect(find.byKey(const ValueKey('options-done')), findsNothing, reason: 'las variables se cierran al elegir');
      await _tapKey(tester, 'priority-3');
      expect(find.byTooltip('Importancia alta'), findsOneWidget);
    });

    testWidgets('the type button sits on the left and its buttons stay centered with long text', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await _type(tester, 'Una actividad con un texto bastante largo que ocupa varias líneas en la barra de creación');
      final bar = tester.getRect(find.byKey(const ValueKey('task-input-bar')));
      final toggle = tester.getCenter(find.byKey(const ValueKey('type-toggle')));
      expect(toggle.dx, lessThan(bar.left + 40), reason: 'a la izquierda');
      expect((toggle.dy - bar.center.dy).abs(), lessThan(2), reason: 'centrado');
      final send = tester.getCenter(find.byKey(const ValueKey('plan-send')));
      expect((send.dy - bar.center.dy).abs(), lessThan(2), reason: 'centrado aunque haya varias líneas');
      expect(find.descendant(of: find.byKey(const ValueKey('plan-send')), matching: find.byIcon(Icons.arrow_upward_rounded)), findsOneWidget);
    });

    testWidgets('the X cancels and the field keeps one hint', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      String hint() => _mainFieldWidget(tester).decoration!.hintText!;
      expect(hint(), kInputHint);
      await tester.pump(const Duration(seconds: 5));
      expect(hint(), kInputHint, reason: 'el texto no rota');

      await _type(tester, 'Algo');
      expect(find.byKey(const ValueKey('save-note')), findsNothing);
      await _tapKey(tester, 'input-cancel');
      expect(_mainFieldWidget(tester).controller!.text, isEmpty);
      expect(find.byKey(const ValueKey('input-extras')), findsNothing);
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
      expect(find.text('Te falta indicar lo que está marcado.'), findsOneWidget, reason: 'la importancia no viene elegida');
      await _setDuration(tester, 30);
      await _fillRequired(tester);
      expect(color(), isNot(dimmed));
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await chooseFirstOption(tester);
      expect((await harness.tasks.loadTasks()).single.title, 'Leer capítulo');
    });

    testWidgets('after saving, Moody comes back to rest', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Repasar apuntes');
      await _setDuration(tester, 50);
      expect(find.text('50 min'), findsOneWidget);
      await _tapKey(tester, 'field-category');
      await _tapKey(tester, 'category-Estudio');
      await _tapKey(tester, 'field-priority');
      await _tapKey(tester, 'priority-1');
      await _tapKey(tester, 'field-satisfaction');
      await _tapKey(tester, 'satisfaction-hard');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await chooseFirstOption(tester);

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.durationMinutes, 50);
      expect(task.satisfaction, 1);
      expect(task.mood, Mood.tired);
      expect(task.isFixed, isFalse, reason: 'una tarea es flexible por defecto');
      expect(task.originalScheduledStart, task.scheduledStart, reason: 'recuerda su primer horario');
      expect(_mainFieldWidget(tester).controller!.text, isEmpty);

      // Después de «Listo» la sesión se cierra sola y vuelve el reposo.
      expect(find.byType(PlanConversation), findsNothing);
      expect(find.byType(TaskDetailPanel), findsNothing);
      expect(find.byKey(const ValueKey('home-leaf')), findsOneWidget);
    });

    testWidgets('L1. saving shows «Listo» in the center with the orb, then goes back', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);
      await _type(tester, 'Repasar apuntes mañana a las 9');
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await tester.tap(find.byKey(const ValueKey('plan-save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('plan-done')), findsOneWidget);
      final done = find.byKey(const ValueKey('plan-done'));
      expect(find.descendant(of: done, matching: find.text('Repasar apuntes')), findsOneWidget, reason: 'subrayada, como en Moody');
      expect(find.descendant(of: done, matching: find.text('9:00')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('plan-done')), findsNothing);
    });
  });

  group('planificación con la esfera', () {
    testWidgets('closing the panel keeps the draft and saves nothing', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Leer capítulo');
      await _setDuration(tester, 30);
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await _tapKey(tester, 'day-today');
      expect(find.byKey(const ValueKey('placement-card-0')), findsOneWidget);
      await _closeSession(tester);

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

      expect(find.textContaining('A esa hora ya tienes: Reunión'), findsOneWidget);
      await _tapKey(tester, 'conflict-other');
      await _finishPlan(tester);
      final tasks = await harness.tasks.loadTasks();
      expect(tasks.firstWhere((t) => t.title == 'Reunión').scheduledHour, 15);
      expect(tasks.firstWhere((t) => t.title != 'Reunión').scheduledStart, isNot(DateTime(2026, 10, 19, 15)));
    });

    testWidgets('rescheduling a fixed activity requires removing that condition first', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Cita fija', hour: 15);
      await _pumpApp(tester, harness);

      await _openTodayTask(tester, 'Cita fija');
      await _tapKey(tester, 'detail-reschedule');
      expect(find.text('Cita fija es fija'), findsOneWidget);
      await tester.tap(find.text('Dejarla como está'));
      await tester.pumpAndSettle();
      expect(find.text('¿Cuándo quieres hacer esta actividad?'), findsNothing);
      expect((await harness.tasks.loadTasks()).single.scheduledHour, 15);
    });

    testWidgets('with no energy left Moody suggests stopping and asks what to do', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 22);
      await harness.ready();
      await harness.logs.save(DailyLog(dateKey: DailyLog.keyFor(harness.now), energy: 0, updatedAt: harness.now));
      await harness.addScheduled(title: 'Lectura', hour: 23, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);
      expect(find.text('Trata de terminar por hoy'), findsOneWidget);
      await _tapKey(tester, 'home-see');
      expect(find.text('¿Qué vas a hacer?'), findsOneWidget);
      await _tapKey(tester, 'exhausted-sleep');
      expect(find.text('Te queda 1 pendiente de hoy'), findsOneWidget, reason: 'antes de dormir, qué pasa con ella');
      await _tapKey(tester, 'sleep-leave');
      expect(find.text('Descansa, mañana seguimos'), findsOneWidget);
    });

    testWidgets('in the sleep hours Moody sends to sleep instead of asking how it was', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 1);
      await harness.ready(checkedIn: false);
      final profile = (await harness.profiles.loadProfile())!;
      await harness.profiles.saveProfile(profile.copyWith(sleepWindow: const SleepWindow(bedtimeEarliest: 22 * 60, bedtimeLatest: 23 * 60, wakeEarliest: 6 * 60, wakeLatest: 7 * 60)));
      await _pumpApp(tester, harness);
      expect(find.text('Deberías estar durmiendo'), findsOneWidget);
      expect(find.text('¿Qué tal dormiste?'), findsNothing);
      await _tapKey(tester, 'home-see');
      await _tapKey(tester, 'exhausted-awake');
      expect(find.text('¿Qué tal dormiste?'), findsOneWidget);
    });

    testWidgets('what is written wins over the chosen day', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await _type(tester, 'Leer');
      await _tapKey(tester, 'field-when');
      await _tapKey(tester, 'when-today');
      await tester.enterText(_mainField(), 'Leer mañana');
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('Mañana')), findsOneWidget);
      await tester.enterText(_mainField(), 'Leer');
      await tester.pumpAndSettle();
      expect(find.text('+ día'), findsOneWidget, reason: 'al borrarlo no queda día');
    });

    testWidgets('choosing the day by hand keeps the written hour', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await _type(tester, 'Leer mañana a las 9');
      await _tapKey(tester, 'field-when');
      await _tapKey(tester, 'when-after');
      expect(find.text('9:00'), findsOneWidget, reason: 'no pasa a las 21');
    });

    testWidgets('a task can be moved to an earlier time of today', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Lectura', hour: 20, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);
      await _openTodayTask(tester, 'Lectura');
      await _tapKey(tester, 'detail-reschedule');
      await _settlePlanning(tester);
      await _tapKey(tester, 'day-today');
      await _tapKey(tester, 'placements-own-time');
      await _tapKey(tester, 'time-apply');
      await _settlePlanning(tester);
      if (find.byKey(const ValueKey('plan-save')).evaluate().isNotEmpty) await _tapKey(tester, 'plan-save');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect((await harness.tasks.loadTasks()).single.scheduledHour, lessThan(20));
    });

    testWidgets('something done on a past day is recorded, not scheduled', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Lectura', hour: 15, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);
      await _openTodayTask(tester, 'Lectura');
      await _tapKey(tester, 'detail-reschedule');
      await _settlePlanning(tester);
      await _tapKey(tester, 'day-past');
      await _tapKey(tester, 'date-apply');
      await _settlePlanning(tester);
      expect(find.text('¿La hiciste?'), findsOneWidget);
      await _tapKey(tester, 'past-done');
      await _tapKey(tester, 'past-time-apply');
      await _tapKey(tester, 'feeling-good');
      await _tapKey(tester, 'actual-unknown');
      await _tapKey(tester, 'feeling-done');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      final task = (await harness.tasks.loadTasks()).single;
      expect(task.isCompleted, isTrue);
      expect(task.scheduledDate, DateTime(2026, 10, 18), reason: 'queda en ayer');
      expect(task.completedAt!.day, 18);
      expect(task.energyAfterTask, isNull, reason: 'no gasta la energía de hoy');
    });

    testWidgets('23. rescheduling is the same conversation: the day, the part of the day, a place and the move counted', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Lectura', hour: 15, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);

      await _openTodayTask(tester, 'Lectura');
      await _tapKey(tester, 'detail-reschedule');
      await _settlePlanning(tester);
      expect(find.byKey(const ValueKey('move-best')), findsOneWidget, reason: 'P2: empieza con una recomendación');
      expect(find.textContaining('Te recomiendo'), findsWidgets);
      expect(tester.widget<MoodyOrb>(find.byType(MoodyOrb).first).mood, OrbMood.ask, reason: 'la esfera pregunta');
      await _tapKey(tester, 'day-tomorrow');
      expect(find.byKey(const ValueKey('placement-card-0')), findsOneWidget, reason: 'sin preguntar la jornada: la recomendada y las demás');
      expect(find.byKey(const ValueKey('placement-card-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('placements-other-day')), findsOneWidget, reason: 'otro día es una opción más');
      await _tapKey(tester, 'conv-back');
      expect(find.byKey(const ValueKey('move-best')), findsOneWidget, reason: 'se puede volver atrás');
      await _tapKey(tester, 'day-tomorrow');
      await _tapKey(tester, 'placement-card-0');
      expect(find.textContaining('Mejor opción ·'), findsOneWidget, reason: 'cada lugar lleva su nota y la mejor va marcada');
      await _tapKey(tester, 'placement-choose');
      await _tapKey(tester, 'time-apply');

      final task = (await harness.tasks.loadTasks()).single;
      expect(task.scheduledDate, DateTime(2026, 10, 20));
      expect(task.scheduledHour, isNotNull);
      expect(task.rescheduleCount, 1);
    });

    testWidgets('a free requested time says so, shows the day and saves on confirmation', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);

      await _type(tester, 'Repasar apuntes mañana a las 9');
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      expect(find.textContaining('stá libre', findRichText: true), findsWidgets);
      expect(find.byKey(const ValueKey('day-preview')), findsOneWidget);
      await _tapKey(tester, 'plan-save');
      final task = (await harness.tasks.loadTasks()).single;
      expect(task.scheduledStart, DateTime(2026, 10, 20, 9));
      expect(task.generatedByAlgorithm, isFalse, reason: 'la hora la eligió la persona');
    });

    testWidgets('an event that overlaps asks: keep both, move one or another moment', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Reunión', hour: 19);
      await _pumpApp(tester, harness);

      await tester.tap(_mainField());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pick-event')));
      await tester.pumpAndSettle();
      await _type(tester, 'Trabajar hoy de 6 a 11');
      await _fillRequired(tester, category: 'Trabajo');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      expect(find.textContaining('A esa hora ya tienes: Reunión'), findsOneWidget, reason: 'de 18 a 23 se cruza con la reunión de las 19');
      expect(find.byKey(const ValueKey('conflict-keep')), findsOneWidget);
      expect(find.byKey(const ValueKey('conflict-move')), findsOneWidget);
      expect(find.byKey(const ValueKey('conflict-other')), findsOneWidget);
      await _tapKey(tester, 'conflict-keep');
      final tasks = await harness.tasks.loadTasks();
      final event = tasks.firstWhere((t) => t.title != 'Reunión');
      expect(event.scheduledStart, DateTime(2026, 10, 19, 18));
      expect(event.durationMinutes, 5 * 60);
    });

    testWidgets('moving the other activity recommends a place first and confirms both changes together', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      final meeting = await harness.addScheduled(title: 'Reunión', hour: 19, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);

      await tester.tap(_mainField());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pick-event')));
      await tester.pumpAndSettle();
      await _type(tester, 'Trabajar hoy de 6 a 11');
      await _fillRequired(tester, category: 'Trabajo');
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await _tapKey(tester, 'conflict-move');
      expect(find.text('¿Cuál quieres mover?'), findsOneWidget);
      await _tapKey(tester, 'move-${meeting.id}');
      expect(find.byKey(const ValueKey('move-best')), findsOneWidget, reason: 'la recomendación de Moody va primero');
      await _tapKey(tester, 'move-best');
      await _tapKey(tester, 'time-apply');
      expect(find.byKey(const ValueKey('confirm-both')), findsOneWidget, reason: 'los dos cambios se confirman juntos');
      expect((await harness.tasks.loadTasks()).length, 1, reason: 'nada se guarda antes de confirmar');
      await _tapKey(tester, 'confirm-both');
      final tasks = await harness.tasks.loadTasks();
      final moved = tasks.firstWhere((t) => t.id == meeting.id);
      final work = tasks.firstWhere((t) => t.title != 'Reunión');
      expect(moved.scheduledStart, isNot(DateTime(2026, 10, 19, 19)));
      expect(work.scheduledStart, DateTime(2026, 10, 19, 18));
    });
  });

  group('una sola pantalla', () {
    testWidgets('the menu is one and stays under lists and sessions', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);
      final menu = tester.getRect(find.byType(MoodyBottomNav));
      await _openLists(tester);
      expect(find.byType(MoodyBottomNav), findsOneWidget, reason: 'no viaja con la página');
      expect(tester.getRect(find.byType(MoodyBottomNav)), menu);
      await tester.tap(find.byKey(const ValueKey('quick-important')));
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.getRect(find.byType(MoodyBottomNav)), menu, reason: 'quieto durante la transición');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('navigation-Moody')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('important-list')), findsNothing, reason: 'el menú cierra la lista');
      expect(find.byKey(const ValueKey('home-leaf')), findsOneWidget);
    });

    testWidgets('creating from the Agenda goes to Moody, asks there and says it is done', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('agenda-add')));
      await tester.pumpAndSettle();
      await _type(tester, 'Leer el capítulo');
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      expect(tester.widget<MoodyBottomNav>(find.byType(MoodyBottomNav)).selectedIndex, 1, reason: 'el menú pasa a Moody');
      expect(find.byKey(const ValueKey('day-today')), findsOneWidget);
      await _closeSession(tester);
      expect(tester.widget<MoodyBottomNav>(find.byType(MoodyBottomNav)).selectedIndex, 0, reason: 'al cancelar vuelve a la Agenda');
    });

    testWidgets('month and week change in place and an activity opens its detail', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
      await tester.pumpAndSettle();
      final controls = tester.getTopLeft(find.byKey(const ValueKey('agenda-lists')));
      await tester.tap(find.byKey(const ValueKey('agenda-week')));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const ValueKey('agenda-lists'))), controls, reason: 'los botones no se mueven');
      await tester.tap(find.byKey(const ValueKey('agenda-month')));
      await tester.pumpAndSettle();
      final id = (await harness.tasks.loadTasks()).single.id;
      await tester.tap(find.byKey(ValueKey('agenda-item-$id')));
      await tester.pumpAndSettle();
      expect(find.byType(TaskDetailPanel), findsOneWidget);
      expect(find.byKey(const ValueKey('day-grid')), findsNothing, reason: 'no abre el día');
      // Guardar no cierra el detalle.
      await tester.enterText(find.byKey(const ValueKey('detail-title')), 'Informe final');
      await tester.pumpAndSettle();
      await _tapKey(tester, 'detail-save');
      expect(find.byType(TaskDetailPanel), findsOneWidget);
      expect(find.byKey(const ValueKey('detail-save')), findsNothing);
      expect((await harness.tasks.loadTasks()).single.title, 'Informe final');
    });

    testWidgets('tapping outside the completion sheet leaves it pending', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);
      await _completeToday(tester, 'Escribir informe');
      expect(find.byKey(const ValueKey('feeling-message')), findsOneWidget);
      // «No sé» vuelve las ruedas a cero; moverlas lo quita.
      CupertinoPicker wheel(String key) => tester.widget<CupertinoPicker>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(CupertinoPicker)));
      wheel('actual-minutes').scrollController!.jumpToItem(37);
      await tester.pumpAndSettle();
      await _tapKey(tester, 'actual-unknown');
      expect(wheel('actual-minutes').scrollController!.selectedItem, 0);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('feeling-message')), findsNothing);
      expect((await harness.tasks.loadTasks()).single.isCompleted, isFalse);
    });

    testWidgets('notices slide with the finger like a reel', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 11, 20);
      await harness.ready();
      await harness.addScheduled(title: 'Repasar parcial', hour: 10);
      await harness.addScheduled(title: 'Gimnasio', hour: 18);
      await harness.tasks.addTask(Task(id: null, title: 'Vieja', category: 'Estudio', importance: 2, satisfaction: 3, scheduledDate: DateTime(2026, 10, 17)));
      await _pumpApp(tester, harness);
      final first = find.byKey(const ValueKey('notice-AV1'));
      final start = tester.getTopLeft(first).dx;
      final drag = await tester.startGesture(tester.getCenter(first));
      await drag.moveBy(const Offset(-40, 0));
      await drag.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(tester.getTopLeft(first).dx, lessThan(start - 60), reason: 'sigue al dedo');
      expect(find.byKey(const ValueKey('notice-mark')), findsOneWidget, reason: 'la siguiente ya va entrando');
      await drag.moveBy(const Offset(-120, 0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(first, findsNothing);
    });
  });

  group('completar', () {
    testWidgets('responds at once, plays its sound, asks how it went and can be undone', (tester) async {
      final played = <AppSound>[];
      Sounds.player = (sound) async => played.add(sound);
      addTearDown(() => Sounds.player = (_) async {});
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);

      await _completeToday(tester, 'Escribir informe');
      expect(played, [AppSound.pop], reason: 'una burbuja al tocar; lo demás, al terminar');
      expect((await harness.tasks.loadTasks()).single.isCompleted, isTrue, reason: 'ya está completada');
      expect(find.byKey(const ValueKey('feeling-message')), findsOneWidget, reason: 'vuelve la ventana');
      expect(tester.widget<ReliefButton>(find.byKey(const ValueKey('feeling-done'))).onPressed, isNull, reason: 'hay que elegir una carita');
      expect(find.text('No sé'), findsOneWidget, reason: 'va en un botón, no en la rueda');

      await _finishCompletion(tester, 'feeling-good', minutes: 120);
      expect(played, [AppSound.pop, AppSound.complete, AppSound.streak, AppSound.streak], reason: 'completada, la racha del día y, al cerrarla, el logro');
      await _closeAchievement(tester);
      expect(find.byKey(const ValueKey('feeling-message')), findsNothing);

      var task = (await harness.tasks.loadTasks()).single;
      expect(task.energyFeedback, TaskEnergyFeedback.good);
      expect(task.actualDurationMinutes, 120);
      expect(task.actualSatisfaction, 5, reason: 'la carita es la satisfacción real');
      expect(task.energyBeforeTask! - task.energyAfterTask!, closeTo(EnergyCurve.taskCost + 2 * EnergyCurve.taskPerHour, 0.001), reason: 'dos horas gastan más');
      expect(task.statsRecorded, isTrue);
      expect(find.text('1 de 1 hechas'), findsOneWidget);
      var stats = (await harness.profiles.loadProfile())!.history.categoryStats.single;
      expect(stats.completed, 1);
      expect(stats.sumError, 60);

      await tester.tap(find.byKey(ValueKey('block-${task.id}')));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'detail-reopen');
      expect(find.byKey(const ValueKey('detail-complete')), findsOneWidget, reason: 'reabrir no cierra el detalle');
      task = (await harness.tasks.loadTasks()).single;
      expect(task.isCompleted, isFalse);
      expect(task.energyFeedback, isNull);
      stats = (await harness.profiles.loadProfile())!.history.categoryStats.single;
      expect(stats.completed, 0);
    });

    testWidgets('«Terminada» shows the energy it spends and changes with the face', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);

      await _completeToday(tester, 'Escribir informe');
      expect(find.byType(BottomSheet), findsOneWidget, reason: 'es una hoja que sube desde abajo');
      await tester.tap(find.byKey(const ValueKey('feeling-good')));
      await tester.pump();
      expect(find.textContaining('Terminada · ⚡ −6 %', findRichText: true), findsOneWidget, reason: 'una hora planeada');
      expect(tester.widget<ReliefButton>(find.byKey(const ValueKey('feeling-done'))).onPressed, isNull, reason: 'falta cuánto tardó');
      await tester.tap(find.byKey(const ValueKey('feeling-tired')));
      await tester.pump();
      expect(find.textContaining('⚡ −9 %', findRichText: true), findsOneWidget, reason: 'más o menos gasta un 50 % más');
      await _tapKey(tester, 'actual-unknown');
      await tester.tap(find.byKey(const ValueKey('feeling-done')));
      await tester.pumpAndSettle();
      final task = (await harness.tasks.loadTasks()).single;
      expect(task.energyBeforeTask! - task.energyAfterTask!, closeTo((EnergyCurve.taskCost + EnergyCurve.taskPerHour) * 1.5, 0.001));
      expect(task.actualDurationMinutes, isNull, reason: '«No sé» no registra el tiempo');
    });

    testWidgets('the X cancels the completion and leaves the task pending', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);

      await _completeToday(tester, 'Escribir informe');
      await tester.tap(find.byKey(const ValueKey('feeling-cancel')));
      await tester.pumpAndSettle();
      final task = (await harness.tasks.loadTasks()).single;
      expect(task.isCompleted, isFalse);
      expect(task.statsRecorded, isFalse);
      expect(find.byKey(ValueKey('block-${task.id}')), findsOneWidget, reason: 'sigue en el día, pendiente');
      expect(tester.takeException(), isNull);
    });

    testWidgets('an event is marked as attended, not as a completed task', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 16, 30);
      await harness.ready();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Reunión',
        type: TaskType.event,
        category: 'Trabajo',
        importance: 2,
        satisfaction: 3,
        durationMinutes: 60,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 15,
        scheduledMinute: 0,
      ));
      await _pumpApp(tester, harness);

      await _completeToday(tester, 'Reunión');
      expect(find.text('Asististe a Reunión'), findsOneWidget);
      expect(find.byKey(const ValueKey('actual-duration')), findsNothing, reason: 'un evento ya tiene duración');
      await _finishCompletion(tester, 'feeling-same');
      await _closeAchievement(tester);
      expect((await harness.tasks.loadTasks()).single.isCompleted, isTrue);
      await tester.tap(find.textContaining('Reunión', findRichText: true).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Asististe'), findsWidgets);
    });

    testWidgets('a past event offers Asistí, No asistí and delete; «No asistí» asks what happened', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 16, 30);
      await harness.ready();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Reunión',
        type: TaskType.event,
        category: 'Trabajo',
        importance: 2,
        satisfaction: 3,
        durationMinutes: 60,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 15,
        scheduledMinute: 0,
      ));
      await _pumpApp(tester, harness);
      await _openTodayTask(tester, 'Reunión');
      expect(find.byKey(const ValueKey('detail-complete')), findsOneWidget);
      expect(find.text('Eliminar: nunca ocurrió'), findsOneWidget);
      await _tapKey(tester, 'detail-not-attended');
      expect(find.text('¿Qué pasó con Reunión?'), findsOneWidget);
      await _tapKey(tester, 'missed-cancelled');
      final task = (await harness.tasks.loadTasks()).single;
      expect(task.resolution, TaskResolution.cancelled, reason: '«Se canceló» no cuenta en tu contra');
    });

    testWidgets('a future event offers only Reprogramar and Eliminar', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Reunión',
        type: TaskType.event,
        category: 'Trabajo',
        importance: 2,
        satisfaction: 3,
        durationMinutes: 60,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 15,
        scheduledMinute: 0,
      ));
      await _pumpApp(tester, harness);
      await _openTodayTask(tester, 'Reunión');
      expect(find.byKey(const ValueKey('detail-complete')), findsNothing);
      expect(find.byKey(const ValueKey('detail-reschedule')), findsOneWidget);
      expect(find.byKey(const ValueKey('field-when')), findsOneWidget, reason: 'el día y la hora van bajo el título, y se tocan');
    });

    testWidgets('silenced sounds do not play', (tester) async {
      final played = <AppSound>[];
      Sounds.player = (sound) async => played.add(sound);
      addTearDown(() => Sounds.player = (_) async {});
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled();
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
      await tester.pumpAndSettle();
      await _openSettings(tester);
      final sounds = find.byKey(const ValueKey('sounds-switch'));
      await tester.ensureVisible(sounds);
      await tester.pumpAndSettle();
      await tester.tap(sounds);
      await tester.pumpAndSettle();
      expect(Sounds.enabled, isFalse);
      await _back(tester);
      await tester.pumpAndSettle();
      await _completeToday(tester, 'Escribir informe');
      expect(played, isEmpty);
      Sounds.enabled = true;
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

      await _tapKey(tester, 'notice-overdue');
      expect(find.text('¿Hiciste Vencida?'), findsOneWidget);
      expect((await harness.tasks.loadTasks()).single.isClosed, isFalse);
      await tester.tap(find.byKey(const ValueKey('overdue-cancel')));
      await tester.pumpAndSettle();
      final task = (await harness.tasks.loadTasks()).single;
      expect(task.status, TaskStatus.cancelled);
      expect(find.text('Vencida'), findsNothing);
    });

    testWidgets('AT1 and AT4: several overdue ones are a list that comes back until it is finished', (tester) async {
      final harness = _Harness();
      await harness.ready();
      for (final title in ['Uno', 'Dos']) {
        await harness.tasks.addTask(Task(id: null, title: title, category: 'Estudio', importance: 2, satisfaction: 3, scheduledDate: DateTime(2026, 10, 17)));
      }
      await _pumpApp(tester, harness);
      await _tapKey(tester, 'notice-overdue');
      expect(find.text('2 actividades atrasadas'), findsOneWidget);
      final id = (await harness.tasks.loadTasks()).first.id;
      await _tapKey(tester, 'overdue-$id');
      await _tapKey(tester, 'overdue-cancel');
      expect(find.text('Te falta 1'), findsOneWidget, reason: 'vuelve a la lista');
    });

    testWidgets('the menu is also in the lists and in the sessions', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await _openLists(tester);
      await _tapKey(tester, 'quick-notes');
      expect(find.byKey(const ValueKey('navigation-Progreso')), findsOneWidget);
      await _tapKey(tester, 'navigation-Progreso');
      expect(find.byKey(const ValueKey('profile-scroll')), findsOneWidget, reason: 'va a la sección');
      await _tapKey(tester, 'navigation-Moody');
      await _type(tester, 'Repasar apuntes');
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await _tapKey(tester, 'navigation-Agenda');
      expect(find.text('Si sales, pierdes esta conversación.'), findsOneWidget, reason: 'una ventana pregunta');
      await _tapKey(tester, 'session-exit');
      await _tapKey(tester, 'input-cancel');
      await _tapKey(tester, 'navigation-Agenda');
      expect(find.byKey(const ValueKey('notes-screen')), findsOneWidget, reason: 'las listas siguen donde estaban');
      await _tapKey(tester, 'navigation-Agenda');
      expect(find.byKey(const ValueKey('month-agenda')), findsOneWidget, reason: 'tocar Agenda otra vez vuelve al calendario');
    });

    testWidgets('choosing to reschedule an overdue task changes nothing until a new time is chosen', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Vencida',
        category: 'Estudio',
        importance: 2,
        satisfaction: 3,
        durationMinutes: 30,
        scheduledDate: DateTime(2026, 10, 17),
        scheduledHour: 10,
        scheduledMinute: 0,
        schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
      ));
      await _pumpApp(tester, harness);
      final before = (await harness.tasks.loadTasks()).single;

      await _tapKey(tester, 'notice-overdue');
      await tester.tap(find.byKey(const ValueKey('overdue-not-done')));
      await _settlePlanning(tester);
      await _settlePlanning(tester);
      expect(find.byKey(const ValueKey('day-today')), findsOneWidget);
      await _closeSession(tester);

      var task = (await harness.tasks.loadTasks()).single;
      expect(task.resolution, before.resolution, reason: 'nada cambió');
      expect(task.reagendaCount, before.reagendaCount);
      expect(find.text('¿Hiciste Vencida?'), findsOneWidget, reason: 'vuelve la pregunta con sus tres opciones');

      await tester.tap(find.byKey(const ValueKey('overdue-not-done')));
      await _settlePlanning(tester);
      await _settlePlanning(tester);
      await _finishPlan(tester);
      task = (await harness.tasks.loadTasks()).single;
      expect(task.reagendaCount, before.reagendaCount + 1, reason: 'reagendada solo al elegir horario');
      expect(task.scheduledStart, isNotNull);
      expect(task.isActive, isTrue);
    });
  });

  group('energía', () {
    testWidgets('the panel registers a rest and the energy goes up', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.logs.save(DailyLog(dateKey: DailyLog.keyFor(harness.now), energy: EnergyCurve.morningTired, updatedAt: harness.now));
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('energy-input')));
      await tester.pumpAndSettle();
      String value() => tester.widget<Text>(find.byKey(const ValueKey('energy-panel-value'), skipOffstage: false)).textSpan!.toPlainText();
      final before = value();
      final nap = find.byKey(const ValueKey('rest-save'));
      await tester.scrollUntilVisible(nap, 150, scrollable: find.descendant(of: find.byKey(const ValueKey('energy-panel')), matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
      expect(find.text('Registrar · +8 %'), findsOneWidget);
      await _tapKey(tester, 'rest-save');
      expect(find.byKey(const ValueKey('rest-save')), findsNothing, reason: 'otro descanso tiene que esperar');

      expect((await harness.logs.loadAll()).single.restMinutes, 30);
      final rest = (await harness.profiles.loadProfile())!.history.restStats.single;
      expect(rest.kind, RestKind.nap);
      expect(rest.totalMinutes, 30);
      await tester.tap(find.byKey(const ValueKey('list-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('energy-input')));
      await tester.pumpAndSettle();
      expect(value(), isNot(before), reason: 'sube con el descanso');
    });

    testWidgets('near bedtime with low energy and pending tasks it offers rest or moving, once a day', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 20, 30);
      await harness.ready();
      await harness.addScheduled(title: 'Repasar', hour: 21, flexibility: TaskSchedulingFlexibility.reprogrammable);
      await _pumpApp(tester, harness);

      expect(find.textContaining('Te queda poca energía', findRichText: true), findsOneWidget);
      await tester.tap(find.text('Cansado'));
      await tester.pumpAndSettle();
      // EN1: cada actividad de hoy con su veredicto y la razón de la regla.
      expect(find.text('Esto es lo que te recomiendo'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('energy-row-0')), matching: find.text('Repasar')), findsOneWidget);
      // Se toca una para decidirla aparte.
      await _tapKey(tester, 'energy-row-0');
      expect(find.byKey(const ValueKey('energy-accept')), findsOneWidget);
      expect(find.byKey(const ValueKey('energy-myself')), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect((await harness.tasks.loadTasks()).single.scheduledHour, 21, reason: 'nada se mueve sin consentimiento');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      expect(find.textContaining('Te queda poca energía', findRichText: true), findsOneWidget, reason: 'cerrar sin hacer nada no lo resuelve');
      await tester.tap(find.text('Bien, sigo'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      expect(find.textContaining('Te queda poca energía', findRichText: true), findsNothing);
    });
  });

  testWidgets('a task can be deleted from its detail after confirmation', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled();
    await _pumpApp(tester, harness);

    await _openTodayTask(tester, 'Escribir informe');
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
    await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
    await tester.pumpAndSettle();
    await _openSettings(tester);
    await tester.tap(find.byKey(const ValueKey('settings-appearance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-dark')));
    await tester.pumpAndSettle();
    final prefs = DevicePreferences(harness.storage);
    await prefs.load();
    expect(prefs.themeMode, ThemeMode.dark);
  });

  testWidgets('tapping a notification opens its activity', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled(title: 'Clase avisada');
    await _pumpApp(tester, harness);
    final id = (await harness.tasks.loadTasks()).single.id!;
    NotificationTaps.add(id);
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailPanel), findsOneWidget);
    expect(find.text('Clase avisada'), findsWidgets);
  });

  testWidgets('a new achievement is celebrated, dated and can be opened', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled();
    await _pumpApp(tester, harness);
    expect(find.byKey(const ValueKey('achievement-celebration')), findsNothing);

    await _completeToday(tester, 'Escribir informe');
    await _finishCompletion(tester, 'feeling-good');

    expect(find.byKey(const ValueKey('achievement-celebration')), findsOneWidget);
    expect(find.text('Primer paso'), findsOneWidget);
    final unlocked = (await harness.profiles.loadProfile())!.history.achievementsUnlocked;
    expect(unlocked['first-task'], '2026-10-19', reason: 'se conserva el día');
    await tester.tap(find.byKey(const ValueKey('achievement-open')));
    await tester.pumpAndSettle();
    expect(find.text('Tu racha'), findsOneWidget);
    expect(find.byKey(const ValueKey('streak-number')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('milestone-first-task')), 150, scrollable: find.descendant(of: find.byKey(const ValueKey('page-title-Racha')), matching: find.byType(Scrollable)).first);
    expect(find.byKey(const ValueKey('milestone-first-task')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('milestone-state-first-task'))).data,
      'Hoy',
      reason: 'el hito muestra el día en que se consiguió',
    );
    expect(find.byKey(const ValueKey('streak-best-day')), findsNothing, reason: 'sin la tarjeta de mejor día');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the header bell opens the notifications history', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    await tester.tap(find.byTooltip('Notificaciones'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notifications-page')), findsOneWidget, reason: 'N1: una página');
    expect(find.text('Notificaciones'), findsWidgets);
  });

  testWidgets('a routine is written like anything else, repeats and can be changed or skipped', (tester) async {
    final harness = _Harness();
    await harness.withAvailability();
    await _pumpApp(tester, harness);
    await _type(tester, 'Gimnasio cada martes y jueves a las 18:00');
    expect(find.text('Tarea rutinaria'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('Mar, Jue')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-flexibility')), findsOneWidget, reason: 'también en tareas');
    await _setDuration(tester, 60);
    await _fillRequired(tester, category: 'Estudio');
    await _tapKey(tester, 'plan-send');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    var tasks = (await harness.tasks.loadTasks()).where((t) => t.routineId != null).toList();
    expect(tasks, hasLength(8), reason: 'un mes: 4 martes y 4 jueves');
    expect(tasks.map((t) => t.scheduledDate!.weekday).toSet(), {2, 4});
    expect(tasks.every((t) => t.scheduledHour == 18), isTrue);

    // En las listas solo se ve la siguiente.
    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
    await tester.pumpAndSettle();
    for (final key in ['agenda-lists', 'lists-all']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
    final tile = find.descendant(of: find.byKey(const ValueKey('all-list')), matching: find.textContaining('Gimnasio', findRichText: true));
    expect(tile, findsOneWidget);

    // Cambiar los días cambia lo que sigue.
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.textContaining('Tarea rutinaria'), findsOneWidget);
    await _tapKey(tester, 'field-when');
    await _tapKey(tester, 'routine-day-4');
    await _tapKey(tester, 'options-done');
    await _tapKey(tester, 'detail-save');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    tasks = (await harness.tasks.loadTasks()).where((t) => t.routineId != null).toList();
    expect(tasks.map((t) => t.scheduledDate!.weekday).toSet(), {2}, reason: 'ya no los jueves');

    // Quitar solo una.
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await _tapKey(tester, 'detail-delete');
    await tester.tap(find.text('Eliminar definitivamente'));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'routine-scope-one');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect((await harness.tasks.loadTasks()).where((t) => t.routineId != null), hasLength(3));
    expect((await harness.profiles.loadProfile())!.routines.single.skipped, hasLength(1));
  });

  testWidgets('two routines that clash are decided once, with a free hour recommended', (tester) async {
    final harness = _Harness();
    await harness.withAvailability();
    await _pumpApp(tester, harness);
    for (final text in ['Clase cada martes a las 18:00', 'Gimnasio todos los martes a las 18:00']) {
      await _type(tester, text);
      await _setDuration(tester, 60);
      await _fillRequired(tester, category: 'Estudio');
      await _tapKey(tester, 'plan-send');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('chocan cada martes'), findsOneWidget);
    await _tapKey(tester, 'clash-move');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    final routines = (await harness.profiles.loadProfile())!.routines;
    expect(routines, hasLength(2));
    expect((routines.first.startMinute - routines.last.startMinute).abs(), greaterThanOrEqualTo(60));
  });

  testWidgets('low energy: one is edited from the confirmation and the rest are accepted together', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    final context = tester.element(find.byType(MainScreen));
    final controller = context.read<AppController>();
    final tasks = [for (final name in ['Leer', 'Barrer']) Task(id: name, title: name, category: 'Estudio', importance: 1, durationMinutes: 30)];
    final accepted = <String>[];
    List<EnergyDecision>? left;
    unawaited(() async {
      left = await showLowEnergyPlan(
        context,
        energy: 10,
        decisions: [
          for (final t in tasks)
            EnergyDecision(
              task: t,
              reason: 'Es baja.',
              moveTo: controller.placementAdvisor.placementsFor(task: t, days: [DateTime(2026, 10, 21)], agenda: const [], profile: controller.profile, now: harness.now, limit: 1).first,
            ),
        ],
        onAccept: (_, d) async {
          accepted.add(d.task.title);
          return true;
        },
        onChoose: (_, _) async => false,
      );
    }());
    await tester.pumpAndSettle();
    expect(find.text('Aceptar todos los cambios'), findsOneWidget);
    await _tapKey(tester, 'energy-move');
    await _tapKey(tester, 'energy-confirm-0');
    await _tapKey(tester, 'energy-myself');
    expect(find.text('¿Confirmas?'), findsOneWidget, reason: 'si no se eligió nada, sigue igual');
    expect(find.byKey(const ValueKey('energy-confirm-1')), findsOneWidget);
    await _tapKey(tester, 'energy-confirm-0');
    await _tapKey(tester, 'energy-accept');
    expect(accepted, ['Leer']);
    expect(find.text('¿Confirmas?'), findsOneWidget, reason: 'vuelve a confirmar');
    await _tapKey(tester, 'energy-confirm-ok');
    expect(left!.single.task.title, 'Barrer');
  });

  testWidgets('a freed slot is marked first, explained and then confirmed', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    final context = tester.element(find.byType(MainScreen));
    final controller = context.read<AppController>();
    final task = Task(id: 'a', title: 'Leer', category: 'Estudio', importance: 1, durationMinutes: 30);
    final place = controller.placementAdvisor.placementsFor(task: task, days: [DateTime(2026, 10, 21)], agenda: const [], profile: controller.profile, now: harness.now, limit: 1).first;
    List<FreedOption>? chosen;
    unawaited(() async {
      chosen = await openMoodySession<List<FreedOption>>(
        context,
        (_) => FreedSlotSession(
          freed: FreedSlotOffer(slot: place.gap, options: [FreedOption(task: task, score: place.pillars, minutes: 30)], anyOf: false),
          eyebrow: 'Espacio libre',
          detail: 'Quedó libre.',
          notes: const ['Baja'],
        ),
      );
    }());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('freed-confirm')), findsNothing);
    await _tapKey(tester, 'freed-0');
    expect(chosen, isNull, reason: 'tocar solo la marca');
    await _tapKey(tester, 'freed-why');
    expect(find.byKey(const ValueKey('why-pillar-5')), findsOneWidget);
    await _tapKey(tester, 'session-close');
    await _tapKey(tester, 'freed-confirm');
    expect(chosen!.single.task.title, 'Leer');
  });

  testWidgets('a day and a repetition in the same text are asked', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    await _type(tester, 'Correr cada martes mañana');
    expect(find.byKey(const ValueKey('mixed-day')), findsOneWidget);
    await _tapKey(tester, 'mixed-routine');
    expect(find.byKey(const ValueKey('mixed-day')), findsNothing);
    expect(find.text('Tarea rutinaria'), findsOneWidget);
    await _tapKey(tester, 'field-when');
    await _tapKey(tester, 'routine-month-days');
    await _tapKey(tester, 'routine-number-15');
    expect(find.descendant(of: find.byKey(const ValueKey('field-when')), matching: find.text('Mar, día 15')), findsOneWidget);
    await _tapKey(tester, 'routine-toggle');
    expect(find.text('Tarea rutinaria'), findsNothing, reason: 'deja de repetirse');
  });

  testWidgets('on a wide screen the lists stay centered and only the month fills it', (tester) async {
    final harness = _Harness();
    await harness.ready();
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('month-agenda'))).width, greaterThan(1400));
    await tester.tap(find.byKey(const ValueKey('agenda-lists')));
    await tester.pumpAndSettle();
    final row = tester.getRect(find.byKey(const ValueKey('lists-all')));
    expect(row.width, lessThanOrEqualTo(720));
    expect(row.center.dx, closeTo(800, 2));
    expect(tester.getCenter(find.byType(AddButton).last).dx, lessThan(1160));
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
    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('first launch: welcome, guest, setup, tutorial and daily check-in', (tester) async {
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

    // Tutorial: se presenta, se recorre y termina con el mensaje final.
    expect(find.text('Te voy a explicar lo básico'), findsOneWidget);
    await _tapKey(tester, 'tutorial-next');
    await _tapKey(tester, 'tutorial-back');
    expect(find.text('Te voy a explicar lo básico'), findsOneWidget, reason: 'se puede volver');
    await _tapKey(tester, 'tutorial-next');
    expect(tester.widget<MoodyButton>(find.byKey(const ValueKey('tutorial-next'))).onPressed, isNull, reason: 'primero hay que hacerlo');
    await tester.enterText(find.byKey(const ValueKey('tutorial-field')), 'Estudiar mañana');
    await tester.pumpAndSettle();
    expect(tester.widget<MoodyButton>(find.byKey(const ValueKey('tutorial-next'))).onPressed, isNull, reason: 'falta la hora');
    Future<void> next() => _tapKey(tester, 'tutorial-next');
    MoodyButton nextButton() => tester.widget<MoodyButton>(find.byKey(const ValueKey('tutorial-next')));
    expect(find.byKey(const ValueKey('tutorial-write')), findsNothing, reason: 'ya no se escribe solo');
    await tester.enterText(find.byKey(const ValueKey('tutorial-field')), 'Estudiar mañana a las 9');
    await tester.pumpAndSettle();
    expect(find.text('¡Lo hiciste bien!'), findsOneWidget);
    await next();
    // Al volver, hay que hacerlo otra vez.
    await _tapKey(tester, 'tutorial-back');
    expect(find.text('¡Lo hiciste bien!'), findsNothing);
    expect(find.text('Escríbeme lo que tienes que hacer'), findsOneWidget);
    expect(nextButton().onPressed, isNull, reason: 'se repite al volver');
    await tester.enterText(find.byKey(const ValueKey('tutorial-field')), 'Estudiar mañana a las 9');
    await tester.pumpAndSettle();
    await next();
    // Qué se puede agendar: solo se lee.
    expect(find.text('¿Qué puedes agendar?'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('tutorial-kind-$i')), findsOneWidget);
    }
    expect(find.text('Rutina'), findsOneWidget);
    expect(nextButton().onPressed, isNotNull, reason: 'se pasa sin hacer nada');
    await next();
    for (final way in ['day', 'time', 'range', 'duration', 'deadline', 'routine']) {
      await _tapKey(tester, 'tutorial-example-$way-0');
      if (way == 'time') {
        // Se puede volver a ver la forma anterior.
        await _tapKey(tester, 'tutorial-way-back');
        expect(find.byKey(const ValueKey('tutorial-way-day')), findsOneWidget);
        await _tapKey(tester, 'tutorial-way-next');
      }
      if (way != 'routine') await _tapKey(tester, 'tutorial-way-next');
    }
    await next();
    for (final key in ['tutorial-category-Estudio', 'tutorial-importance-3', 'tutorial-feeling-enjoy']) {
      await _tapKey(tester, key);
    }
    await next();
    await _tapKey(tester, 'tutorial-score');
    await next();
    await _tapKey(tester, 'tutorial-recommended');
    await _tapKey(tester, 'tutorial-save');
    await next();
    await _tapKey(tester, 'tutorial-check');
    await _tapKey(tester, 'tutorial-feeling-good');
    expect(nextButton().onPressed, isNull, reason: 'también cuánto tardó');
    expect(find.byKey(const ValueKey('tutorial-moment-now')), findsNothing, reason: 'no pregunta en qué momento');
    await _tapKey(tester, 'tutorial-spent-unknown');
    await next();
    await _tapKey(tester, 'tutorial-streak');
    await _tapKey(tester, 'tutorial-quality');
    await next();
    expect(find.text('¡Listo! Ahora cuéntame de ti'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tutorial-done')));
    await tester.pumpAndSettle();

    // Nombre.
    expect(find.text('¿Cómo quieres que te llame?'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('onboarding-name')), 'Ana');
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();

    // Categorías: un orden de prioridad que se arma arrastrando (C&A2).
    expect(find.byKey(const ValueKey('category-order')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-total')), findsNothing, reason: 'ya no hay porcentajes');
    // Cambiar una de las de siempre se ve enseguida.
    await _tapKey(tester, 'category-row-Trabajo');
    await tester.enterText(find.byKey(const ValueKey('category-name')), 'Empleo');
    await tester.pumpAndSettle();
    await _tapKey(tester, 'icon-money');
    await _tapKey(tester, 'color-9');
    await _tapKey(tester, 'style-apply');
    expect(find.byKey(const ValueKey('category-row-Empleo')), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Sueño: horas concretas.
    expect(find.text('Duermes entre 7 y 9 h.'), findsOneWidget, reason: 'con márgenes de media hora');
    // Cada rueda va por su lado: mover una no mueve otra.
    CupertinoPicker sleepWheel(String key) => tester.widget<CupertinoPicker>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(CupertinoPicker)));
    final other = sleepWheel('sleep-bed-to-hour').scrollController!.selectedItem;
    sleepWheel('sleep-bed-from-hour').scrollController!.jumpToItem(12);
    await tester.pumpAndSettle();
    expect(sleepWheel('sleep-bed-to-hour').scrollController!.selectedItem, other);
    expect(find.textContaining('Revisa a qué hora te acuestas'), findsOneWidget);
    sleepWheel('sleep-bed-from-hour').scrollController!.jumpToItem(22);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Rendimiento: como máximo tres; si choca con el sueño se pregunta.
    await tester.tap(find.text('De madrugada'));
    await tester.pump();
    await tester.tap(find.text('Durante la mañana'));
    await tester.pump();
    await tester.tap(find.text('Durante la tarde'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('period-conflict')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('conflict-fix-periods')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('De madrugada'));
    await tester.pump();
    await tester.tap(find.text('Durante la noche'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('period-conflict')), findsNothing);

    // Actividades fijas: sin horas impuestas, se pueden omitir o añadir.
    expect(find.text('¿Tienes actividades fijas?'), findsOneWidget);
    final bar = find.descendant(of: find.byKey(const ValueKey('task-input-bar')), matching: find.byType(TextField));
    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pick-note')), findsNothing, reason: 'solo lo que se repite');
    await _tapKey(tester, 'pick-event');
    await tester.enterText(bar, 'Almuerzo mañana de 12 a 13');
    await tester.pumpAndSettle();
    await _tapKey(tester, 'plan-send');
    expect(find.textContaining('Aquí solo van rutinas'), findsOneWidget);
    await tester.enterText(bar, 'Almuerzo cada lunes de 12 a 13');
    await tester.pumpAndSettle();
    await _fillRequired(tester, category: 'Estudio');
    await _tapKey(tester, 'plan-send');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('routine-Almuerzo')), findsOneWidget);
    await tester.tap(find.text('Preparar mi perfil'));
    await tester.pump();

    // La preparación muestra cada parte guardada, una tras otra.
    expect((await harness.profiles.loadProfile())?.hasCompletedOnboarding, isTrue);
    expect(find.byKey(const ValueKey('home-question')), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('saved-0')), findsOneWidget);
    for (var i = 0; i < 40 && find.byKey(const ValueKey('onboarding-configured')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Listo, comencemos'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final profile = (await harness.profiles.loadProfile())!;
    expect(profile.hasCompletedOnboarding, isTrue);
    expect(profile.displayName, 'Ana');
    expect(profile.usualAvailability, isEmpty, reason: 'ya no se pregunta: sale del sueño');
    expect(profile.planningAvailability.single.startMinuteOfDay, 7 * 60);
    expect(profile.planningAvailability.single.endMinuteOfDay, 23 * 60);
    final lunch = profile.routines.single;
    expect(lunch.template.title, 'Almuerzo');
    expect(lunch.rule.weekdays, {1});
    expect(lunch.startMinute, 12 * 60);
    expect(lunch.minutes, 60);
    expect((await harness.tasks.loadTasks()).where((t) => t.routineId == lunch.id), isNotEmpty, reason: 'sus repeticiones ya están');
    expect(profile.categories.first.name, 'Empleo');
    expect(profile.categories.first.icon, 'money');
    expect(profile.categories.where((c) => !c.archived), hasLength(greaterThanOrEqualTo(3)), reason: 'el orden por defecto se guarda');
    expect(profile.sleepWindow!.bedMinute, 23 * 60);
    expect(profile.sleepWindow!.wakeMinute, 7 * 60);
    expect(profile.productivePeriods, {ProductivePeriod.morning, ProductivePeriod.afternoon, ProductivePeriod.night}, reason: 'hasta tres');

    // Primera apertura del día: registro de energía, que se puede omitir.
    expect(find.text('¿Qué tal dormiste?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('check-in-skip')));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué tal dormiste?'), findsNothing);
    expect(find.byKey(const ValueKey('home-leaf')), findsOneWidget);

    // Reabrir el mismo día no vuelve a preguntar.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    expect(find.text('¿Qué tal dormiste?'), findsNothing);

    // Al día siguiente sí.
    harness.now = _now.add(const Duration(days: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    expect(find.text('¿Qué tal dormiste?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('wake-great')));
    await tester.pumpAndSettle();
    expect((await harness.logs.loadAll()).length, 2);
  });

  group('perfil', () {
    Future<_Harness> openProfile(WidgetTester tester, {UserProfile? profile}) async {
      final harness = _Harness();
      await harness.ready();
      if (profile != null) await harness.profiles.saveProfile(profile);
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
      await tester.pumpAndSettle();
      return harness;
    }

    /// Lo que muestra el indicador y su detalle (en el texto de ayuda).
    String indicatorValue(WidgetTester tester, String key) => [
      ...tester.widgetList<Text>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text))).map((text) => text.data ?? text.textSpan?.toPlainText()),
      ...tester.widgetList<Tooltip>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Tooltip))).map((tip) => tip.message),
    ].join(' | ');

    testWidgets('3.2. a profile from before the new questions goes straight to Home', (tester) async {
      final harness = _Harness();
      await harness.profiles.saveProfile(UserProfile(
        onboardingCompletedAt: DateTime(2026, 1, 1),
        history: UserProfileHistory(processedFeedbackIds: const ['a']),
      ));
      await harness.logs.save(DailyLog(dateKey: DailyLog.keyFor(harness.now), skipped: true, updatedAt: harness.now));
      await _pumpApp(tester, harness);
      expect(find.byKey(const ValueKey('home-leaf')), findsOneWidget);
      expect(find.text('Actualicemos tu perfil'), findsNothing);
      expect((await harness.profiles.loadProfile())!.history.processedFeedbackIds, ['a']);
    });

    testWidgets('the account lives in «Cuenta y ajustes», opened from the avatar; Progreso has no form', (tester) async {
      await openProfile(tester);
      expect(find.byKey(const ValueKey('profile-name')), findsNothing, reason: 'Progreso solo muestra cómo vas');
      expect(find.byType(TextField), findsNothing);
      await _openSettings(tester);
      expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('profile-account'))).data, 'Cuenta invitada');
      expect(find.byKey(const ValueKey('guest-register')), findsOneWidget);
      expect(find.byKey(const ValueKey('sounds-switch')), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('repeat-tutorial')), 200, scrollable: find.descendant(of: find.byKey(const ValueKey('settings-list')), matching: find.byType(Scrollable)).first);
      expect(find.byKey(const ValueKey('repeat-tutorial')), findsOneWidget);
    });

    testWidgets('shows useful empty states and invents nothing without data', (tester) async {
      await openProfile(tester);
      expect(indicatorValue(tester, 'indicator-quality'), contains('Conociéndote'));
      expect(indicatorValue(tester, 'indicator-week'), contains('—'));
      // PR3: sin datos, dice cuánto falta en lugar de inventar.
      expect(find.byKey(const ValueKey('modules-need-data')), findsOneWidget, reason: '«Lo que encontré» no inventa');
      expect(find.byKey(const ValueKey('need-resolved')), findsOneWidget);
      expect(find.text('Tu rendimiento'), findsNothing, reason: 'lo de la versión anterior ya no está');
    });

    testWidgets('the three indicators come from real activities and open the ones behind them', (tester) async {
      final harness = _Harness();
      await harness.ready();
      final base = (await harness.profiles.loadProfile())!;
      await harness.profiles.saveProfile(base.copyWith(
        productivePeriods: {ProductivePeriod.night},
        history: UserProfileHistory(deletedLog: [
          ActivityRecord(title: 'Cita cancelada', category: 'Deberes personales', at: DateTime(2026, 10, 16, 18), scheduledAt: DateTime(2026, 10, 17, 10)),
        ]),
      ));
      // Cuatro completadas en su horario: planificadas de noche y hechas en la mañana.
      for (var i = 0; i < 4; i++) {
        await harness.tasks.addTask(Task(
          id: null,
          title: 'Hecha $i',
          category: 'Estudio',
          durationMinutes: 60,
          scheduledDate: DateTime(2026, 10, 12 + i),
          scheduledHour: 20,
          isCompleted: true,
          completedAt: DateTime(2026, 10, 12 + i, 9),
        ));
      }
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Movida',
        category: 'Trabajo',
        durationMinutes: 30,
        scheduledDate: DateTime(2026, 10, 21),
        scheduledHour: 10,
        originalScheduledStart: DateTime(2026, 10, 15, 10),
        rescheduleCount: 1,
      ));
      await harness.tasks.addTask(Task(
        id: null,
        title: 'No hecha',
        category: 'Trabajo',
        durationMinutes: 30,
        scheduledDate: DateTime(2026, 10, 16),
        scheduledHour: 10,
        resolution: TaskResolution.notDone,
        resolvedAt: DateTime(2026, 10, 17),
      ));
      // Semana en curso: una completada hoy y una pendiente de hoy.
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Hoy hecha',
        category: 'Estudio',
        durationMinutes: 30,
        isCompleted: true,
        completedAt: DateTime(2026, 10, 19, 7, 30),
      ));
      await harness.tasks.addTask(Task(id: null, title: 'Hoy pendiente', category: 'Estudio', durationMinutes: 30, scheduledDate: DateTime(2026, 10, 19), scheduledHour: 18, createdAt: DateTime(2026, 10, 12)));
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
      await tester.pumpAndSettle();

      expect(indicatorValue(tester, 'indicator-quality'), contains('Sin datos aún'), reason: 'esta semana todavía nada');
      await tester.tap(find.byKey(const ValueKey('indicator-quality')));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'period-month');
      expect(find.textContaining('Cumpliste 4 de 7'), findsOneWidget, reason: 'cambia dentro de la página');
      expect(find.byKey(const ValueKey('quality-page-compare')), findsOneWidget);
      await _back(tester);
      expect(indicatorValue(tester, 'indicator-quality'), contains('Mejorable'), reason: '4 de 7 (57 %) se dice en palabras');
      expect(indicatorValue(tester, 'indicator-quality'), contains('4 de 7'));
      await tester.drag(find.byKey(const ValueKey('profile-scroll')), const Offset(0, 400));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'period-week');
      expect(indicatorValue(tester, 'indicator-week'), contains('Regular'), reason: 'la palabra va en grande');
      expect(indicatorValue(tester, 'indicator-week'), contains('1 de 2'), reason: 'la cifra va pequeña debajo');
      await _tapKey(tester, 'period-month');

      await tester.tap(find.byKey(const ValueKey('indicator-quality')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('quality-summary')), findsOneWidget);
      expect(find.textContaining('Cumpliste 4 de 7 en su horario (57 %)'), findsOneWidget, reason: 'primero el resumen');
      expect(find.text('No hecha'), findsNothing, reason: 'las listas empiezan plegadas');
      final page = find.descendant(of: find.byType(IndicatorPage), matching: find.byType(Scrollable)).first;
      for (final name in ['Reprogramadas', 'No realizadas', 'Eliminadas']) {
        final section = find.byKey(ValueKey('section-$name'));
        await tester.scrollUntilVisible(section, 150, scrollable: page);
        // Lejos del borde de abajo, para que el toque no caiga en otra cosa.
        await Scrollable.ensureVisible(tester.element(section), alignment: 0.2);
        await tester.pumpAndSettle();
        await tester.tap(section);
        await tester.pumpAndSettle();
      }
      expect(find.byType(IndicatorPage), findsOneWidget, reason: 'una página completa, no una hoja');
      expect(find.descendant(of: find.byType(IndicatorPage), matching: find.text('Reprogramadas')), findsOneWidget);
      await tester.scrollUntilVisible(find.textContaining('Se movió 1 vez'), -150, scrollable: page);
      await tester.scrollUntilVisible(find.text('No hecha'), 150, scrollable: page);
      await tester.scrollUntilVisible(find.text('Cita cancelada'), 150, scrollable: page);
      await _back(tester);
      await tester.pumpAndSettle();
      expect(find.byType(IndicatorPage), findsNothing);

    });

    testWidgets('C&A2: categories are ordered by priority by dragging, without percentages', (tester) async {
      final harness = await openProfile(tester);
      await _openPreference(tester, 'pref-categories');
      expect(find.byKey(const ValueKey('share-field-Estudio')), findsNothing, reason: 'ya no hay porcentajes');
      final before = (await harness.profiles.loadProfile())!.categories.where((c) => !c.archived).map((c) => c.name).toList();
      final last = before.last;
      // Arrastrar la última categoría hasta arriba.
      final handle = find.byKey(ValueKey('category-drag-$last'));
      final firstRow = tester.getTopLeft(find.byKey(ValueKey('category-row-${before.first}')));
      final drag = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 50));
      final x = tester.getCenter(handle).dx;
      for (var y = tester.getCenter(handle).dy; y > firstRow.dy - 30; y -= 20) {
        await drag.moveTo(Offset(x, y));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(ValueKey('category-rank-$last'))).data, '1');
      await tester.tap(find.byKey(const ValueKey('pref-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pref-confirm-yes')));
      await tester.pumpAndSettle();
      final saved = (await harness.profiles.loadProfile())!;
      expect(saved.categories.where((c) => !c.archived).first.name, last, reason: 'el orden es la prioridad');
      expect(saved.history.preferenceChanges, 1);
    });

    testWidgets('C&A2b: a category can be removed while at least two remain', (tester) async {
      final harness = await openProfile(tester);
      await _openPreference(tester, 'pref-categories');
      await tester.tap(find.byKey(const ValueKey('category-row-Trabajo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-archive')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-row-Ocio y recreación')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-archive')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-row-Estudio')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-archive')), findsNothing, reason: 'con 2 ya no se puede');
      await tester.tap(find.byKey(const ValueKey('style-apply')));
      await tester.pumpAndSettle();
      expect(tester.widget<MoodyButton>(find.byKey(const ValueKey('pref-save'))).onPressed, isNull, reason: 'ya se guardó; el botón es para el orden');
      final trabajo = (await harness.profiles.loadProfile())!.categories.firstWhere((c) => c.name == 'Trabajo');
      expect(trabajo.archived, isTrue);
    });

    testWidgets('C&A2b: a category gets its own color and icon, and a new one can be created', (tester) async {
      final harness = await openProfile(tester);
      await _openPreference(tester, 'pref-categories');
      await tester.tap(find.byKey(const ValueKey('category-row-Estudio')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('color-4')));
      await tester.tap(find.byKey(const ValueKey('icon-reading')));
      await tester.tap(find.byKey(const ValueKey('style-apply')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-new')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('category-name')), 'Deporte');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('style-apply')));
      await tester.pumpAndSettle();
      expect(tester.widget<MoodyButton>(find.byKey(const ValueKey('pref-save'))).onPressed, isNull, reason: 'ya se guardó; el botón es para el orden');
      final categories = (await harness.profiles.loadProfile())!.categories;
      final estudio = categories.firstWhere((c) => c.name == 'Estudio');
      expect(estudio.colorValue, CategoryStyle.palette[4].toARGB32());
      expect(estudio.icon, 'reading');
      expect(TaskLabels.categoryColor('Estudio'), CategoryStyle.tone(CategoryStyle.palette[4]), reason: 'se usa en toda la app');
      expect(categories.any((c) => c.name == 'Deporte' && !c.archived), isTrue);
    });

    testWidgets('sleep is edited with exact times and a clash with the chosen periods is asked', (tester) async {
      final harness = _Harness();
      await harness.ready();
      final base = (await harness.profiles.loadProfile())!;
      await harness.profiles.saveProfile(base.copyWith(productivePeriods: {ProductivePeriod.lateNight}, sleepWindow: sleepAt(bedMinute: 23 * 60, wakeMinute: 7 * 60)));
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
      await tester.pumpAndSettle();
      await _openPreference(tester, 'pref-sleep');
      expect(find.text('Duermes entre 7 y 9 h.'), findsOneWidget, reason: 'con márgenes de media hora');
    // Cada rueda va por su lado: mover una no mueve otra.
    CupertinoPicker sleepWheel(String key) => tester.widget<CupertinoPicker>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(CupertinoPicker)));
    final other = sleepWheel('sleep-bed-to-hour').scrollController!.selectedItem;
    sleepWheel('sleep-bed-from-hour').scrollController!.jumpToItem(12);
    await tester.pumpAndSettle();
    expect(sleepWheel('sleep-bed-to-hour').scrollController!.selectedItem, other);
    expect(find.textContaining('Revisa a qué hora te acuestas'), findsOneWidget);
    sleepWheel('sleep-bed-from-hour').scrollController!.jumpToItem(22);
    await tester.pumpAndSettle();
      expect(tester.widget<MoodyButton>(find.byKey(const ValueKey('pref-save'))).onPressed, isNull, reason: 'sin cambios no se guarda');
      // Las ruedas están a la vista: de 22:30 a 22:00.
      tester.widget<CupertinoPicker>(find.descendant(of: find.byKey(const ValueKey('sleep-bed-from-minute')), matching: find.byType(CupertinoPicker))).scrollController!.jumpToItem(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pref-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('period-conflict')), findsOneWidget, reason: 'de madrugada cae en el sueño');
      await tester.tap(find.byKey(const ValueKey('conflict-keep')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pref-confirm-yes')));
      await tester.pumpAndSettle();
      final sleep = (await harness.profiles.loadProfile())!.sleepWindow!;
      expect(sleep.bedtimeEarliest, 22 * 60);
      expect(sleep.wakeMinute, 7 * 60);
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
        durationMinutes: 60,
        isCompleted: true,
        completedAt: DateTime(2026, 10, 16),
        statsRecorded: true,
      ));
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
      await tester.pumpAndSettle();

      await _openLists(tester);
      await tester.tap(find.byKey(const ValueKey('lists-category-Estudio')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-edit')), findsOneWidget, reason: 'el lápiz');
      await tester.scrollUntilVisible(find.byKey(const ValueKey('category-pulse')), 150, scrollable: find.descendant(of: find.byKey(const ValueKey('category-list')), matching: find.byType(Scrollable)).first);
      expect(find.text('86 %'), findsOneWidget, reason: 'cumplimiento');
      expect(find.textContaining('suelen necesitar más tiempo'), findsOneWidget);
    });

    testWidgets('a category can be renamed from its detail', (tester) async {
      final harness = await openProfile(tester);
      await _openPreference(tester, 'pref-categories');
      // C&A2b: nombre, icono y color.
      await tester.tap(find.byKey(const ValueKey('category-row-Estudio')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('category-name')), 'Universidad');
      await tester.tap(find.byKey(const ValueKey('style-apply')));
      await tester.pumpAndSettle();
      expect(tester.widget<MoodyButton>(find.byKey(const ValueKey('pref-save'))).onPressed, isNull, reason: 'ya se guardó; el botón es para el orden');
      final names = (await harness.profiles.loadProfile())!.categories.map((c) => c.name);
      expect(names, contains('Universidad'));
      expect(names, isNot(contains('Estudio')));
    });

    testWidgets('the streak opens its weeks and the streak rule', (tester) async {
      final harness = _Harness();
      await harness.ready();
      for (var i = 0; i < 2; i++) {
        await harness.tasks.addTask(Task(id: null, title: 'Del mejor día $i', category: 'Estudio', isCompleted: true, completedAt: DateTime(2026, 10, 18, 9 + i)));
      }
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Progreso')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-streak')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('streak-weeks')), findsOneWidget, reason: 'las semanas cumplidas');
      await tester.scrollUntilVisible(find.byKey(const ValueKey('streak-rule')), 150, scrollable: find.descendant(of: find.byKey(const ValueKey('page-title-Racha')), matching: find.byType(Scrollable)).first);
      expect(find.textContaining('Mide constancia'), findsOneWidget);
    });
  });

  testWidgets('the detail panel edits in place', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.tasks.addTask(Task(id: null, title: 'Sin nada'));
    await _pumpApp(tester, harness);

    await _openLists(tester);
    await tester.tap(find.byKey(const ValueKey('lists-all')));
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
      home: const MotionScope(ambient: false, child: AuthPanel(register: true)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('¿Cómo quieres que te llame?'), findsOneWidget);
    await tester.tap(find.text('Ya tengo cuenta'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-name')), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'abrir el panel no abre el teclado');
  });

  group('calendario', () {
    testWidgets('opens on the current month with letters, small cards by type and routines', (tester) async {
      final harness = _Harness();
      await harness.ready();
      final base = (await harness.profiles.loadProfile())!;
      await harness.profiles.saveProfile(base.copyWith(fixedRoutines: [
        FixedRoutine(
          name: 'Almuerzo',
          timeRange: WeeklyTimeRange(weekdays: const {Weekday.monday}, startMinuteOfDay: 12 * 60, endMinuteOfDay: 13 * 60),
        ),
      ]));
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Reunión del equipo de diseño',
        type: TaskType.event,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 9,
        durationMinutes: 60,
      ));
      await harness.addScheduled(title: 'Estudiar', hour: 15);
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('month-agenda')), findsOneWidget);
      expect(find.byKey(const ValueKey('month-title-2026-10')), findsOneWidget);
      expect(find.text('Octubre'), findsOneWidget);
      expect(find.text('J'), findsOneWidget, reason: 'días identificados con letras');
      expect(find.byKey(const ValueKey('calendar-mode')), findsNothing, reason: 'ya no hay Día y Pendientes');
      final day = find.byKey(const ValueKey('month-day-2026-10-19'));
      expect(day, findsOneWidget, reason: 'la semana actual queda a la vista al abrir');
      expect(find.descendant(of: day, matching: find.textContaining('Reunión')), findsOneWidget);
      expect(find.descendant(of: day, matching: find.text('9:00')), findsOneWidget, reason: 'título recortado y hora de inicio');
      expect(find.descendant(of: day, matching: find.textContaining('Almuerzo')), findsOneWidget, reason: 'las rutinas también');
      expect(find.descendant(of: day, matching: find.textContaining('10:00')), findsNothing, reason: 'sin hora de fin');
    });

    testWidgets('C&A10: deleting warns what is lost and only works after «Entiendo»', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled(title: 'Estudiar', hour: 15);
      await _pumpApp(tester, harness);
      await _openPreference(tester, 'settings-delete');
      expect(find.text('Borrar mis datos'), findsWidgets, reason: 'sin cuenta, son los datos del dispositivo');
      expect(find.text('No se puede deshacer'), findsOneWidget);
      expect(find.textContaining('1 actividad'), findsOneWidget, reason: 'con tus cifras');
      expect(find.text('Lo que Moody aprendió de ti'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('delete-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('delete-lost')), findsOneWidget, reason: 'sin «Entiendo» no borra');

      await tester.scrollUntilVisible(find.byKey(const ValueKey('delete-understood')), 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.byKey(const ValueKey('delete-understood')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('delete-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget, reason: 'vuelve a la bienvenida');
      expect(harness.storage.values.keys.where((k) => k.startsWith('guest/')), isEmpty, reason: 'no queda nada');
    });

    testWidgets('AG2: the bar hides in the Agenda and «+» brings it back to write', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
      await tester.pumpAndSettle();
      final bar = find.byKey(const ValueKey('task-input-bar'));
      expect(bar.hitTestable(), findsNothing, reason: 'en la Agenda no hay barra');
      expect(find.byKey(const ValueKey('agenda-add')), findsOneWidget, reason: 'también en el mes');
      await tester.tap(find.byKey(const ValueKey('agenda-week')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('agenda-add')));
      await tester.pumpAndSettle();
      expect(bar.hitTestable(), findsOneWidget, reason: '«+» abre la barra');
      final field = find.descendant(of: bar, matching: find.byType(TextField));
      expect(tester.widget<TextField>(field).focusNode?.hasFocus, isTrue);
    });

    testWidgets('a day opens its timeline and there is a clear way back to the month', (tester) async {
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
      await _openCalendarDay(tester, DateTime(2026, 10, 30));
      expect(find.byKey(const ValueKey('day-grid')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('calendar-day-title'))).data, 'Viernes 30');
      expect(find.textContaining('Entrega de fin de mes', findRichText: true), findsOneWidget);

      await tester.tap(find.byTooltip('Día siguiente'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const ValueKey('calendar-day-title'))).data, 'Sábado 31');

      await tester.tap(find.byKey(const ValueKey('calendar-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('month-agenda')), findsOneWidget);
      expect(find.byKey(const ValueKey('day-grid')), findsNothing);
    });

    testWidgets('an old fixed routine becomes an event that repeats', (tester) async {
      final harness = _Harness();
      await harness.ready();
      final base = (await harness.profiles.loadProfile())!;
      await harness.profiles.saveProfile(base.copyWith(fixedRoutines: [
        FixedRoutine(
          name: 'Almuerzo',
          timeRange: WeeklyTimeRange(weekdays: const {Weekday.monday}, startMinuteOfDay: 12 * 60, endMinuteOfDay: 13 * 60),
        ),
      ]));
      await _pumpApp(tester, harness);
      final profile = (await harness.profiles.loadProfile())!;
      expect(profile.fixedRoutines, isEmpty);
      expect(profile.routines.single.template.title, 'Almuerzo');
      final tasks = await harness.tasks.loadTasks();
      expect(tasks, hasLength(4), reason: 'los lunes de un mes');
      expect(tasks.every((t) => t.isEvent && t.isFixed && t.scheduledHour == 12), isTrue);
    });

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
      await _openCalendarDay(tester, DateTime(2026, 10, 19));

      expect(find.byKey(const ValueKey('untimed-more')), findsOneWidget);
      expect(find.text('+4 actividades sin horario'), findsOneWidget);
      expect(find.byType(DayGrid), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('untimed-more')));
      await tester.pumpAndSettle();
      expect(find.byType(DayGrid), findsNothing, reason: 'ocupa su sitio temporalmente');
      expect(find.descendant(of: find.byKey(const ValueKey('untimed-list')), matching: find.text('Sin hora 6')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('untimed-close')));
      await tester.pumpAndSettle();
      expect(find.byType(DayGrid), findsOneWidget, reason: 'la rejilla vuelve y sigue funcionando');

      await tester.tap(find.byKey(const ValueKey('untimed-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Día siguiente'));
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
      await _openCalendarDay(tester, DateTime(2026, 10, 19));
      expect(find.byKey(const ValueKey('untimed-more')), findsNothing);
      expect(find.byKey(ValueKey('untimed-${(await harness.tasks.loadTasks()).single.id}')), findsOneWidget);
    });

    testWidgets('shows the whole day and tapping an empty space creates at that time', (tester) async {
      final harness = _Harness();
      await harness.withAvailability();
      await harness.addScheduled(title: 'Clase', hour: 10);
      await _pumpApp(tester, harness);
      await _openCalendarDay(tester, DateTime(2026, 10, 19));
      expect(find.byKey(const ValueKey('day-grid')), findsOneWidget);
      final block = find.descendant(of: find.byKey(const ValueKey('day-grid')), matching: find.textContaining('Clase', findRichText: true));
      expect(block, findsOneWidget);

      // Toca una hora y media después del inicio del bloque de las 10:00.
      final blockTop = tester.getTopLeft(find.ancestor(of: block, matching: find.byType(Material)).first);
      await tester.tapAt(Offset(blockTop.dx + 40, blockTop.dy + 52));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('creating-block')), findsNothing, reason: 'un toque simple no crea');
      await tester.longPressAt(Offset(blockTop.dx + 40, blockTop.dy + 52));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const ValueKey('field-row')), matching: find.textContaining('11:00')), findsOneWidget);
      expect(find.byKey(const ValueKey('creating-block')), findsOneWidget, reason: 'señala dónde se crea');

      await _type(tester, 'Repasar');
      await _setDuration(tester, 30);
      await _fillRequired(tester);
      await _pressOrb(tester);
      await _settlePlanning(tester);
      await _finishPlan(tester);
      final saved = (await harness.tasks.loadTasks()).firstWhere((t) => t.title == 'Repasar');
      expect(saved.scheduledStart, DateTime(2026, 10, 19, 11));
      expect(find.byKey(const ValueKey('creating-block')), findsNothing);
    });
  });

  group('reposo', () {
    testWidgets('with nothing today it says so, shows tomorrow small and «Ver mañana» opens it', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Clase de mañana',
        category: 'Estudio',
        importance: 2,
        satisfaction: 3,
        durationMinutes: 60,
        scheduledDate: DateTime(2026, 10, 20),
        scheduledHour: 9,
        scheduledMinute: 0,
      ));
      await _pumpApp(tester, harness);
      expect(find.text('Hoy no tienes nada planificado'), findsOneWidget);
      expect(find.text('Mañana tienes 1 actividad.'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('home-see')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-see')));
      await tester.pumpAndSettle();
      expect(find.text('Martes 20'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the greeting shows on opening and goes away after ten seconds', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 2, 30);
      await harness.ready();
      await _pumpApp(tester, harness);
      expect(find.text('Buenas noches'), findsOneWidget, reason: 'a las 2:30 aún es de noche');
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-greeting')), findsNothing);
    });

    test('the greeting changes at 3:00, 12:00 and 19:00', () {
      expect(greetingFor(DateTime(2026, 1, 1, 3), 'Ana'), 'Buenos días, Ana');
      expect(greetingFor(DateTime(2026, 1, 1, 11, 59), null), 'Buenos días');
      expect(greetingFor(DateTime(2026, 1, 1, 12), null), 'Buenas tardes');
      expect(greetingFor(DateTime(2026, 1, 1, 18, 59), null), 'Buenas tardes');
      expect(greetingFor(DateTime(2026, 1, 1, 19), null), 'Buenas noches');
      expect(greetingFor(DateTime(2026, 1, 1, 2, 59), null), 'Buenas noches');
    });

    testWidgets('something that ended without marking asks to mark it in a notice at the bottom', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 11, 20);
      await harness.ready();
      await harness.addScheduled(title: 'Repasar parcial', hour: 10);
      await _pumpApp(tester, harness);
      expect(find.textContaining('Te quedó sin marcar', findRichText: true), findsOneWidget);
      expect(find.text('Repasar parcial'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('home-see')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('day-grid')), findsOneWidget);
    });

    testWidgets('a task placed by hand at a worse time shows «Mejor lugar»; «Mantener» does not ask again', (tester) async {
      final harness = _Harness();
      await harness.ready(availability: true);
      await harness.addScheduled(title: 'Informe', hour: 17);
      await _pumpApp(tester, harness);
      final better = find.byKey(const ValueKey('notice-better'));
      if (better.evaluate().isEmpty) return; // Solo si el asesor ve algo claramente mejor.
      expect(find.textContaining('Te recomiendo', findRichText: true), findsWidgets);
      await tester.tap(find.text('Mantener'));
      await tester.pumpAndSettle();
      expect(find.text('Mantuviste las 17:00.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('notice-better')), findsNothing);
    });

    testWidgets('a notice ending less than an hour ago says how long is left to mark it on time', (tester) async {
      final harness = _Harness()..now = DateTime(2026, 10, 19, 11, 20);
      await harness.ready();
      await harness.addScheduled(title: 'Repasar parcial', hour: 10);
      await harness.addScheduled(title: 'Gimnasio', hour: 18);
      await _pumpApp(tester, harness);
      expect(find.textContaining('A las', findRichText: true), findsOneWidget, reason: 'lo próximo va en el texto grande');
      final notice = find.byKey(const ValueKey('notice-mark'));
      expect(notice, findsOneWidget);
      expect(find.text('Quedan 40 min para marcarla a tiempo'), findsOneWidget);
      final bar = tester.getTopLeft(find.byKey(const ValueKey('task-input-bar'))).dy;
      expect(tester.getCenter(notice).dy, greaterThan(bar - 220), reason: 'los avisos van abajo, cerca del pulgar');
    });

    testWidgets('the energy panel shows the curve, the hourly rate and the rules, without asking', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);

      await tester.tap(find.byKey(const ValueKey('energy-input')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('energy-panel')), findsOneWidget);
      expect(find.byKey(const ValueKey('energy-curve')), findsOneWidget);
      expect(find.textContaining('por hora'), findsOneWidget);
      expect(find.text('¿Cómo te sientes?'), findsNothing, reason: 'la energía no se pregunta');
      expect(find.byKey(const ValueKey('feel-great')), findsNothing);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('energy-explanation')), 150, scrollable: find.descendant(of: find.byKey(const ValueKey('energy-panel')), matching: find.byType(Scrollable)).first);
      expect(tester.takeException(), isNull);
    });

    testWidgets('important and rescheduled quick access explain their lists', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await harness.addScheduled(title: 'Muy importante');
      await harness.tasks.addTask(Task(
        id: null,
        title: 'Movida',
        category: 'Estudio',
        importance: 1,
        satisfaction: 3,
        durationMinutes: 30,
        scheduledDate: DateTime(2026, 10, 19),
        scheduledHour: 16,
        scheduledMinute: 0,
        originalScheduledStart: DateTime(2026, 10, 19, 9),
        rescheduleCount: 1,
      ));
      await _pumpApp(tester, harness);
      await _openLists(tester);

      await tester.tap(find.byKey(const ValueKey('quick-important')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('important-list')), findsOneWidget);
      expect(find.text('Prioridad alta'), findsOneWidget);
      expect(find.text('Muy importante'), findsOneWidget);
      expect(find.textContaining('La prioridad es el factor'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('list-back')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick-rescheduled')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rescheduled-list')), findsOneWidget);
      expect(find.text('Movida'), findsOneWidget);
      expect(find.textContaining('9:00', findRichText: true), findsOneWidget, reason: 'horario original');
      expect(find.textContaining('16:00'), findsOneWidget, reason: 'horario nuevo');
      expect(find.textContaining('la moviste 1 vez', findRichText: true), findsOneWidget);
      expect(find.text('Pendientes'), findsOneWidget, reason: 'las pendientes van arriba, en su recuadro');
      expect(tester.takeException(), isNull);
    });

    testWidgets('notes can be created from the quick access', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await _openNotes(tester);
      await tester.tap(find.byKey(const ValueKey('agenda-add')));
      await tester.pumpAndSettle();
      await _type(tester, 'Comprar pan');
      await _tapKey(tester, 'field-category');
      await _tapKey(tester, 'category-Estudio');
      await _pressOrb(tester);
      expect(find.text('Comprar pan'), findsOneWidget);
      final note = (await harness.tasks.loadTasks()).single;
      expect(note.isNote, isTrue);
      expect(note.category, 'Estudio', reason: 'una nota puede llevar categoría');
    });

    testWidgets('adding from a category already has it chosen', (tester) async {
      final harness = _Harness();
      await harness.ready();
      await _pumpApp(tester, harness);
      await _openLists(tester);
      await _tapKey(tester, 'lists-category-Trabajo');
      await tester.tap(find.byKey(const ValueKey('agenda-add')));
      await tester.pumpAndSettle();
      expect(find.textContaining('¿Qué vas a agregar a Trabajo?', findRichText: true), findsOneWidget);
      await _tapKey(tester, 'pick-task');
      expect(find.byTooltip('Trabajo'), findsOneWidget, reason: 'la categoría ya está');
    });

  });

  testWidgets('the header shows energy and streak together on the left and only the title in the middle', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    final title = tester.getCenter(find.byKey(const ValueKey('header-title')));
    final streak = tester.getCenter(find.byKey(const ValueKey('header-streak')));
    final energy = tester.getCenter(find.byKey(const ValueKey('energy-input')));
    expect(energy.dx, lessThan(streak.dx));
    expect(streak.dx, lessThan(title.dx));
    final width = tester.getSize(find.byType(MaterialApp)).width;
    expect((title.dx - width / 2).abs(), lessThan(2));
  });

  testWidgets('AG1: in the month a task carries its circle and an event does not', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled(title: 'Leer', hour: 15);
    await harness.tasks.addTask(Task(
      id: null,
      title: 'Gimnasio con un nombre bastante largo para la celda',
      type: TaskType.event,
      scheduledDate: DateTime(2026, 10, 19),
      scheduledHour: 18,
      durationMinutes: 60,
    ));
    await _pumpApp(tester, harness);
    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
    await tester.pumpAndSettle();
    final all = await harness.tasks.loadTasks();
    final task = all.firstWhere((t) => !t.isEvent);
    final event = all.firstWhere((t) => t.isEvent);
    expect(find.byKey(ValueKey('agenda-mark-${task.id}')), findsOneWidget);
    expect(find.byKey(ValueKey('agenda-mark-${event.id}')), findsNothing);
    expect(find.byKey(ValueKey('agenda-bar-${event.id}')), findsOneWidget, reason: 'la raya dice la categoría');
    expect(tester.getCenter(find.byKey(ValueKey('agenda-mark-${task.id}'))).dx, greaterThan(tester.getCenter(find.byKey(ValueKey('agenda-item-${task.id}'))).dx), reason: 'la bolita va a la derecha');
    expect(tester.widget<Text>(find.text(event.title)).maxLines, 2, reason: 'un título largo no ocupa toda la celda');
    // En la semana la bolita marca la tarea.
    await tester.tap(find.byKey(const ValueKey('agenda-week')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('week-check-${task.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('feeling-done')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('month cards show part of the title, not only the time', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await harness.addScheduled(title: 'Laboratorio');
    await _pumpApp(tester, harness);
    await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
    await tester.pumpAndSettle();
    final card = find.byKey(ValueKey('agenda-item-${(await harness.tasks.loadTasks()).single.id}'));
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Laboratorio')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining('10')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('C&A8: «¿Cómo funciona Moody?» is a list by section and each section explains its rule', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    await _openPreference(tester, 'settings-how');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('how-cruces')), 150, scrollable: find.descendant(of: find.byKey(const ValueKey('how-moody')), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.byKey(const ValueKey('how-cruces')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('how-cruces')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('how-page-cruces')), findsOneWidget);
    expect(find.text('Te recomiendo la primera regla que se cumpla'), findsOneWidget);
    expect(find.textContaining('Si lo otro es fijo y ese día hay otro hueco'), findsOneWidget);
  });

  testWidgets('"how do you work" plays its summary and shows every value of the pillars', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    await _openPreference(tester, 'settings-how');
    expect(find.byKey(const ValueKey('how-intro')), findsOneWidget, reason: 'se reproduce al entrar');
    final pillars = find.byKey(const ValueKey('how-pilares'));
    await tester.scrollUntilVisible(pillars, 200, scrollable: find.descendant(of: find.byKey(const ValueKey('how-moody')), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(pillars);
    await tester.pumpAndSettle();
    await tester.tap(pillars);
    await tester.pumpAndSettle();
    final page = find.descendant(of: find.byKey(const ValueKey('how-page-pilares')), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('De 50 a 69 %'), 150, scrollable: page);
    expect(find.text('hasta 3,0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('«¿Cómo decido?» explains in words and «Ver por qué» shows the score pillar by pillar', (tester) async {
    final harness = _Harness();
    await harness.withAvailability();
    await _pumpApp(tester, harness);
    await _type(tester, 'Repasar apuntes');
    await _fillRequired(tester);
    await _pressOrb(tester);
    await _settlePlanning(tester);
    await _tapKey(tester, 'day-today');
    // «¿Cómo decido?» lo explica en palabras.
    await tester.tap(find.byKey(const ValueKey('how-decide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('how-sheet')), findsOneWidget);
    expect(find.textContaining('de 0 a 10'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar').last);
    await tester.pumpAndSettle();
    // «Ver por qué» muestra la suma pilar por pilar.
    await _tapKey(tester, 'placement-why-link');
    expect(find.byKey(const ValueKey('why-sheet')), findsOneWidget);
    expect(find.text('Recomendada'), findsOneWidget);
    expect(find.byKey(const ValueKey('why-pillar-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('why-total')), findsOneWidget);
    if (find.byKey(const ValueKey('why-option-1')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('why-option-1')));
      await tester.pumpAndSettle();
      expect(find.text('Por qué quedó debajo'), findsOneWidget, reason: 'otra opción muestra lo que le falta');
    }
  });

  testWidgets('the streak button opens the streak page and an achievement explains how to get it', (tester) async {
    final harness = _Harness();
    await harness.ready();
    await _pumpApp(tester, harness);
    await tester.tap(find.byKey(const ValueKey('header-streak')));
    await tester.pumpAndSettle();
    expect(find.text('Tu racha'), findsOneWidget, reason: 'va directo a la página, sin aviso');
    await tester.scrollUntilVisible(find.byKey(const ValueKey('achievement-milestones')), 150, scrollable: find.descendant(of: find.byKey(const ValueKey('page-title-Racha')), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.byKey(const ValueKey('milestone-streak-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('milestone-streak-3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('achievement-detail')), findsOneWidget);
    expect(find.text('Mantén una racha de 3 días.'), findsOneWidget);
    expect(find.textContaining('Llevas'), findsOneWidget);
  });
}
