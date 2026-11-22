// Cubre: regresión del congelamiento al reprogramar: mover varias veces la misma
// tarea desde la interfaz.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algorithm/category_rules.dart';
import 'package:moodydo/main.dart';
import 'package:moodydo/models/daily_log.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/daily_log_repository.dart';
import 'package:moodydo/services/scoped_storage.dart';
import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';
import 'package:moodydo/state/session_controller.dart';
import 'support/memory_storage.dart';

void main() {
  // Regresión: reprogramar una tarea recomendada (que ya tiene duración)
  // congelaba la app porque el panel planificaba dentro de initState.
  testWidgets('a recommended task can be rescheduled repeatedly without freezing or duplicating', (tester) async {
    final now = DateTime(2026, 10, 19, 8);
    final storage = MemoryStorage()..values[SessionController.sessionKey] = jsonEncode({'mode': 'guest'});
    final scoped = ScopedStorage(storage, const DataScope.guest());
    await UserProfileRepository(storage: scoped, clock: () => now).saveProfile(UserProfile(
      onboardingCompletedAt: DateTime(2026, 10, 1),
      categories: CategoryRules.defaults(),
      usualAvailability: [WeeklyTimeRange(weekdays: Weekday.values.toSet(), startMinuteOfDay: 540, endMinuteOfDay: 1080)],
    ));
    await DailyLogRepository(storage: scoped, clock: () => now).save(DailyLog(dateKey: DailyLog.keyFor(now), skipped: true, updatedAt: now));
    await TaskRepository(storage: scoped, clock: () => now).addTask(Task(id: null, title: 'Recomendada', durationMinutes: 60, category: 'Estudio', importance: 2, satisfaction: 3,
      scheduledDate: DateTime(2026, 10, 19), scheduledHour: 10, generatedByAlgorithm: true, aiReason: 'x',
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable));
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MoodyDo(deviceStorage: storage, clock: () => now, ambientMotion: false));
    await tester.pumpAndSettle();
    DateTime? previous = DateTime(2026, 10, 19, 10);
    for (var i = 0; i < 3; i++) {
      final id = (await TaskRepository(storage: scoped).loadTasks()).single.id;
      // Se abre desde el día de hoy en la Agenda.
      await tester.tap(find.byKey(const ValueKey('navigation-Agenda')));
      await tester.pumpAndSettle();
      if (find.byKey(const ValueKey('agenda-today')).evaluate().isEmpty) {
        await tester.tap(find.byKey(const ValueKey('calendar-back')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('agenda-today')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(ValueKey('block-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('block-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail-reschedule')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
      // La conversación: hoy, que Moody elija la jornada, la primera ubicación
      // y la hora propuesta.
      for (final key in ['day-today', 'part-any', 'placement-card-0', 'placement-choose', 'time-apply']) {
        final finder = find.byKey(ValueKey(key));
        expect(finder, findsOneWidget, reason: key);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 10));
      }
      final tasks = await TaskRepository(storage: scoped).loadTasks();
      expect(tasks, hasLength(1), reason: 'sin duplicados en la iteración $i');
      expect(tasks.single.title, 'Recomendada');
      expect(tasks.single.scheduledStart, isNot(previous), reason: 'cambió de horario');
      expect(tasks.single.rescheduleCount, i + 1);
      expect(tester.takeException(), isNull);
      previous = tasks.single.scheduledStart;
    }
  });
}
