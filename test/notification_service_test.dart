// Cubre: las notificaciones: horario, sin duplicados, cancelaciones, atrasos e
// historial.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/models/task.dart';
import 'package:moodydo/services/notification_service.dart';
import 'package:moodydo/services/time_format.dart';

import 'support/memory_storage.dart';

/// Sistema de notificaciones simulado: registra lo programado y mostrado.
class FakeScheduler implements NotificationScheduler {
  FakeScheduler({this.supportsScheduling = true});

  @override
  final bool supportsScheduling;
  final Map<int, (String, DateTime)> scheduled = {};
  final List<String> shown = [];
  int scheduleCalls = 0;
  int cancelAllCalls = 0;

  @override
  Future<void> schedule({required int id, required String title, required String body, required DateTime at}) async {
    scheduleCalls++;
    scheduled[id] = (title, at);
  }

  @override
  Future<void> showNow({required int id, required String title, required String body}) async => shown.add(title);

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }
}

void main() {
  var now = DateTime(2026, 11, 2, 7);
  setUp(() => now = DateTime(2026, 11, 2, 7));

  Task task(String id, {int hour = 9, bool event = false, bool done = false, DateTime? deadline, int? day}) => Task(
    id: id,
    title: 'Tarea $id',
    type: event ? TaskType.event : TaskType.task,
    scheduledDate: day == null ? DateTime(2026, 11, 2) : DateTime(2026, 11, day),
    scheduledHour: hour,
    scheduledMinute: 0,
    durationMinutes: 60,
    isCompleted: done,
    deadline: deadline,
  );

  NotificationService service(FakeScheduler scheduler, MemoryStorage storage) =>
      NotificationService(scheduler: scheduler, storage: storage, clock: () => now);

  test('schedules each future item once at its start time', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    final agenda = [task('a', hour: 9), task('b', hour: 14, event: true)];
    await notifications.reconcile(agenda);
    await notifications.reconcile(agenda);
    await notifications.reconcile(agenda);

    expect(scheduler.scheduled.length, 2);
    expect(scheduler.scheduleCalls, 2, reason: 'conciliar de nuevo no duplica');
    expect(scheduler.scheduled[NotificationService.idFor('a')]!.$2, DateTime(2026, 11, 2, 9));
    expect(scheduler.scheduled[NotificationService.idFor('b')]!.$1, startsWith('Evento'));
    expect(
      scheduler.scheduled[NotificationService.idFor('b')]!.$2,
      DateTime(2026, 11, 2, 13, 45),
      reason: 'un evento próximo avisa antes de empezar',
    );
    expect(notifications.upcomingCount, 2);
  });

  test('changing the time format rewrites pending alerts without duplicating them', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    final agenda = [task('a', hour: 15)];
    await notifications.reconcile(agenda);
    addTearDown(() => TimeFormat.use24Hours = true);
    TimeFormat.use24Hours = false;
    await notifications.refreshTexts(agenda);
    expect(scheduler.scheduled.length, 1);
    expect(notifications.upcomingCount, 1);
    expect(notifications.history.where((r) => r.status == NotificationStatus.scheduled), hasLength(1));
  });

  test('notes, all-day events and closed activities do not schedule an alert', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([
      Task(id: 'nota', title: 'Nota', isNote: true, scheduledDate: DateTime(2026, 11, 2), scheduledHour: 9),
      Task(id: 'dia', title: 'Todo el día', type: TaskType.event, allDay: true, scheduledDate: DateTime(2026, 11, 2)),
      task('cancelada', hour: 9).copyWith(resolution: TaskResolution.cancelled),
    ]);
    expect(scheduler.scheduled, isEmpty);
  });

  test('updates when the time changes and cancels when completed or deleted', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([task('a', hour: 9), task('b', hour: 10)]);

    await notifications.reconcile([task('a', hour: 11), task('b', hour: 10, done: true)]);
    expect(scheduler.scheduled[NotificationService.idFor('a')]!.$2, DateTime(2026, 11, 2, 11));
    expect(scheduler.scheduled.containsKey(NotificationService.idFor('b')), isFalse);

    await notifications.reconcile(const []);
    expect(scheduler.scheduled, isEmpty);
    final statuses = notifications.history.map((r) => r.status).toSet();
    expect(statuses, containsAll([NotificationStatus.cancelled]));
  });

  test('never notifies completed, past or unscheduled tasks', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([
      task('done', done: true),
      task('past', hour: 6),
      Task(id: 'no-time', title: 'Sin hora'),
      Task(id: 'date-only', title: 'Solo fecha', scheduledDate: DateTime(2026, 11, 3)),
    ]);
    expect(scheduler.scheduled, isEmpty);
  });

  test('marks reached notifications and keeps the history across restarts', () async {
    final storage = MemoryStorage();
    final first = FakeScheduler();
    await service(first, storage).reconcile([task('a', hour: 9)]);
    now = DateTime(2026, 11, 2, 10);

    final second = FakeScheduler();
    final restarted = service(second, storage);
    await restarted.reconcile([task('a', hour: 9)]);
    expect(second.cancelAllCalls, 1, reason: 'limpia avisos de otra sesión al iniciar');
    expect(restarted.history.single.status, NotificationStatus.reached);
    expect(second.scheduled, isEmpty);
  });

  test('overdue notice at most once per local day', () async {
    final scheduler = FakeScheduler();
    final storage = MemoryStorage();
    final overdue = Task(id: 'late', title: 'Informe atrasado', deadline: DateTime(2026, 10, 28));
    await service(scheduler, storage).reconcile([overdue]);
    await service(scheduler, storage).reconcile([overdue]);
    expect(scheduler.shown, ['Tienes 1 tarea atrasada']);

    now = DateTime(2026, 11, 3, 8);
    await service(scheduler, storage).reconcile([overdue]);
    expect(scheduler.shown.length, 2, reason: 'otro día, otro aviso');
  });

  test('without platform support nothing is scheduled and nothing fails', () async {
    final scheduler = FakeScheduler(supportsScheduling: false);
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([task('a', hour: 9)]);
    expect(scheduler.scheduled, isEmpty);
    expect(notifications.supported, isFalse);
  });

  test('ids are stable and never collide with the overdue notice', () {
    expect(NotificationService.idFor('x'), NotificationService.idFor('x'));
    expect(NotificationService.idFor('x'), isNot(NotificationService.overdueNoticeId));
  });
}
