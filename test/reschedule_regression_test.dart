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
    const hours = [11, 13, 15];
    for (var i = 0; i < hours.length; i++) {
      final id = (await TaskRepository(storage: scoped).loadTasks()).single.id;
      await tester.tap(find.byKey(ValueKey('task-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail-reschedule')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('plan-when')), 'hoy a las ${hours[i]}');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
      final option = find.byKey(const ValueKey('option-choose-0'));
      expect(option, findsOneWidget);
      await tester.tap(option);
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 10));
      final tasks = await TaskRepository(storage: scoped).loadTasks();
      expect(tasks, hasLength(1), reason: 'sin duplicados en la iteración $i');
      expect(tasks.single.title, 'Recomendada');
      expect(tasks.single.scheduledStart, isNot(previous), reason: 'cambió de horario');
      expect(tasks.single.scheduledHour, hours[i]);
      expect(tasks.single.rescheduleCount, i + 1);
      expect(tester.takeException(), isNull);
      previous = tasks.single.scheduledStart;
    }
  });
}
