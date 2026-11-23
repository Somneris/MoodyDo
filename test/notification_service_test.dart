// Cubre: las notificaciones: horario, sin duplicados, cancelaciones, atrasos e
// historial.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/modelos/actividad.dart';
import 'package:moodydo/servicios/notificaciones_del_sistema.dart';
import 'package:moodydo/servicios/formato_de_hora.dart';

import 'support/memory_storage.dart';

/// Sistema de notificaciones simulado: registra lo programado y mostrado.
class FakeScheduler implements NotificationScheduler {
  FakeScheduler({this.supportsScheduling = true});

  @override
  final bool supportsScheduling;
  final Map<int, (String, DateTime)> scheduled = {};
  final Map<int, String?> payloads = {};
  final List<String> shown = [];
  int scheduleCalls = 0;
  int cancelAllCalls = 0;

  /// Lo programado para actividades (sin el aviso de la mañana siguiente).
  Map<int, (String, DateTime)> get tasks => {
    for (final entry in scheduled.entries)
      if (entry.key != NotificationService.overdueMorningId) entry.key: entry.value,
  };

  @override
  Future<void> schedule({required int id, required String title, required String body, required DateTime at, String? payload}) async {
    if (id != NotificationService.overdueMorningId) scheduleCalls++;
    scheduled[id] = (title, at);
    payloads[id] = payload;
  }

  @override
  Future<void> showNow({required int id, required String title, required String body, String? payload}) async => shown.add(title);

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

  test('schedules each future item once, at its start, with only its title and its hours', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    final agenda = [task('a', hour: 9), task('b', hour: 14, event: true)];
    await notifications.reconcile(agenda);
    await notifications.reconcile(agenda);
    await notifications.reconcile(agenda);

    expect(scheduler.tasks.length, 2);
    expect(scheduler.scheduleCalls, 2, reason: 'conciliar de nuevo no duplica');
    expect(scheduler.scheduled[NotificationService.idFor('a')]!.$2, DateTime(2026, 11, 2, 9), reason: 'a la hora; los avisos antes son opcionales');
    expect(scheduler.scheduled[NotificationService.idFor('b')]!.$1, 'Tarea b', reason: 'solo el título, sin «Evento:»');
    expect(scheduler.scheduled[NotificationService.idFor('b')]!.$2, DateTime(2026, 11, 2, 14));
    expect(scheduler.payloads[NotificationService.idFor('a')], 'a', reason: 'tocarla abre la actividad');
    expect(notifications.upcomingCount, 2);
  });

  test('with less than 10 minutes left it alerts at the start', () async {
    now = DateTime(2026, 11, 2, 8, 55);
    final scheduler = FakeScheduler();
    await service(scheduler, MemoryStorage()).reconcile([task('a', hour: 9)]);
    expect(scheduler.scheduled[NotificationService.idFor('a')]!.$2, DateTime(2026, 11, 2, 9));
  });

  test('what is still open today is asked about the next morning, even with the app closed', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([task('a', hour: 9), task('later', hour: 9, day: 3)]);
    final morning = scheduler.scheduled[NotificationService.overdueMorningId]!;
    expect(morning.$2, DateTime(2026, 11, 3, 9));
    expect(morning.$1, '¿Pudiste hacer «Tarea a»?');
    expect(scheduler.payloads[NotificationService.overdueMorningId], 'a');

    await notifications.reconcile([task('a', hour: 9, done: true)]);
    expect(scheduler.scheduled.containsKey(NotificationService.overdueMorningId), isFalse, reason: 'ya no hay nada abierto');
  });

  test('changing the time format rewrites pending alerts without duplicating them', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    final agenda = [task('a', hour: 15)];
    await notifications.reconcile(agenda);
    addTearDown(() => TimeFormat.use24Hours = true);
    TimeFormat.use24Hours = false;
    await notifications.refreshTexts(agenda);
    expect(scheduler.tasks.length, 1);
    expect(notifications.upcomingCount, 1);
  });

  test('notes, all-day events and closed activities do not schedule an alert', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([
      Task(id: 'nota', title: 'Nota', isNote: true, scheduledDate: DateTime(2026, 11, 2), scheduledHour: 9),
      Task(id: 'dia', title: 'Todo el día', type: TaskType.event, allDay: true, scheduledDate: DateTime(2026, 11, 2)),
      task('cancelada', hour: 9).copyWith(resolution: TaskResolution.cancelled),
    ]);
    expect(scheduler.tasks, isEmpty);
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
    ]);
    expect(scheduler.tasks, isEmpty);
  });

  test('N2: a task with a day but no time is reminded at wake time; N3: more than 3 become one', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([Task(id: 'date-only', title: 'Solo fecha', scheduledDate: DateTime(2026, 11, 3))]);
    final single = scheduler.tasks.values.single;
    expect(single.$1, 'Solo fecha');
    expect(single.$2, DateTime(2026, 11, 3, 7), reason: 'a la hora de despertar');

    final grouped = FakeScheduler();
    await service(grouped, MemoryStorage()).reconcile([
      for (var i = 0; i < 5; i++) Task(id: 'u$i', title: 'Tarea $i', scheduledDate: DateTime(2026, 11, 3)),
    ]);
    expect(grouped.tasks.values.single.$1, 'Tienes 5 tareas para hoy', reason: 'una sola notificación');
  });

  test('reached alerts move to the history, keep across restarts and can be read and cleared', () async {
    final storage = MemoryStorage();
    final first = FakeScheduler();
    await service(first, storage).reconcile([task('a', hour: 9)]);
    now = DateTime(2026, 11, 2, 10);

    final second = FakeScheduler();
    final restarted = service(second, storage);
    await restarted.reconcile([task('a', hour: 9)]);
    expect(second.cancelAllCalls, 1, reason: 'limpia avisos de otra sesión al iniciar');
    final reached = restarted.feed.single;
    expect(reached.status, NotificationStatus.reached);
    expect(reached.taskId, 'a');
    expect(second.tasks, isEmpty);
    expect(restarted.unreadCount, 1);

    await restarted.addAchievement(title: 'Logro: Primer paso', body: 'Completaste tu primera tarea.');
    expect(restarted.feed.first.status, NotificationStatus.achievement, reason: 'lo más reciente primero');
    expect(restarted.unreadCount, 2);
    await restarted.markAllRead();
    expect(restarted.unreadCount, 0);
    await restarted.clearFeed();
    expect(restarted.feed, isEmpty);
  });

  test('one alert can be read or removed without touching the others', () async {
    final storage = MemoryStorage();
    await service(FakeScheduler(), storage).reconcile([task('a', hour: 9), task('b', hour: 9)]);
    now = DateTime(2026, 11, 2, 10);
    final notifications = service(FakeScheduler(), storage);
    await notifications.reconcile([task('a', hour: 9), task('b', hour: 9)]);
    await notifications.addAchievement(title: 'Logro', body: 'Primer paso');
    expect(notifications.unreadCount, 3);

    final a = notifications.feed.firstWhere((r) => r.taskId == 'a');
    await notifications.markRead([a.key]);
    expect(notifications.unreadCount, 2);
    expect(notifications.feed.firstWhere((r) => r.taskId == 'a').read, isTrue);

    final logro = notifications.feed.firstWhere((r) => r.status == NotificationStatus.achievement);
    await notifications.remove(logro.key);
    expect(notifications.feed, hasLength(2));
    expect(notifications.feed.any((r) => r.status == NotificationStatus.achievement), isFalse);
    expect(service(FakeScheduler(), storage).feed, isEmpty, reason: 'la nueva instancia aún no cargó');
  });

  test('refreshing moves alerts whose time came to the history', () async {
    final scheduler = FakeScheduler();
    final notifications = service(scheduler, MemoryStorage());
    await notifications.reconcile([task('a', hour: 9)]);
    expect(notifications.feed, isEmpty);
    now = DateTime(2026, 11, 2, 9, 5);
    await notifications.refreshReached();
    expect(notifications.feed.single.taskId, 'a');
  });

  test('overdue notice at most once per local day', () async {
    final scheduler = FakeScheduler();
    final storage = MemoryStorage();
    final overdue = Task(id: 'late', title: 'Informe atrasado', deadline: DateTime(2026, 10, 28));
    await service(scheduler, storage).reconcile([overdue]);
    await service(scheduler, storage).reconcile([overdue]);
    expect(scheduler.shown, ['Tienes 1 actividad atrasada']);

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

  test('ids are stable and never collide with the overdue notices', () {
    expect(NotificationService.idFor('x'), NotificationService.idFor('x'));
    expect(NotificationService.idFor('x'), isNot(NotificationService.overdueNoticeId));
    expect(NotificationService.idFor('x'), isNot(NotificationService.overdueMorningId));
  });
}
