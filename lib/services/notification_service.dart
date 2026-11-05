// Qué hace: Notificaciones locales: mantiene los avisos al día con la agenda, sin
//   duplicados, con historial interno y aviso diario de atrasos.
// Usado por: main.dart, state/app_controller.dart, state/session_controller.dart,
//   widgets/notifications_panel.dart
// Depende de: models/task.dart, services/task_repository.dart,
//   services/time_format.dart, paquete flutter_local_notifications, paquete
//   timezone
// Notas: Funciona sin conexión y no depende de Firebase. Solo se entregan en
//   Android.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/task.dart';
import 'task_repository.dart';
import 'time_format.dart';

/// Acceso al sistema de notificaciones del dispositivo.
abstract interface class NotificationScheduler {
  /// `true` si la plataforma puede programar notificaciones (Android).
  bool get supportsScheduling;

  Future<void> schedule({required int id, required String title, required String body, required DateTime at});

  Future<void> showNow({required int id, required String title, required String body});

  Future<void> cancel(int id);

  Future<void> cancelAll();
}

/// Implementación con `flutter_local_notifications` (Android).
///
/// Usa programación inexacta (`inexactAllowWhileIdle`), que no requiere el
/// permiso de alarmas exactas; Android puede retrasar el aviso unos minutos
/// para ahorrar batería. El plugin vuelve a programar las notificaciones
/// tras reiniciar el teléfono (receptor de arranque en el manifiesto).
class LocalNotificationScheduler implements NotificationScheduler {
  LocalNotificationScheduler._(this._plugin, this._ready);

  final FlutterLocalNotificationsPlugin _plugin;
  final bool _ready;

  static const _channel = AndroidNotificationDetails(
    'moodydo_agenda',
    'Agenda',
    channelDescription: 'Avisos de tareas y eventos programados',
    importance: Importance.high,
    priority: Priority.high,
  );

  /// Inicializa el plugin y pide permiso (Android 13+). En otras
  /// plataformas devuelve un programador inactivo: la app sigue funcionando.
  static Future<NotificationScheduler> create() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const _UnsupportedScheduler();
    }
    final plugin = FlutterLocalNotificationsPlugin();
    try {
      tzdata.initializeTimeZones();
      // Se programan instantes absolutos: no hace falta la zona del sistema.
      tz.setLocalLocation(tz.UTC);
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      await plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      return LocalNotificationScheduler._(plugin, true);
    } catch (error) {
      debugPrint('Notificaciones no disponibles: $error');
      return const _UnsupportedScheduler();
    }
  }

  @override
  bool get supportsScheduling => _ready;

  @override
  Future<void> schedule({required int id, required String title, required String body, required DateTime at}) =>
      _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: const NotificationDetails(android: _channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

  @override
  Future<void> showNow({required int id, required String title, required String body}) =>
      _plugin.show(id: id, title: title, body: body, notificationDetails: const NotificationDetails(android: _channel));

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}

class _UnsupportedScheduler implements NotificationScheduler {
  const _UnsupportedScheduler();

  @override
  bool get supportsScheduling => false;
  @override
  Future<void> schedule({required int id, required String title, required String body, required DateTime at}) async {}
  @override
  Future<void> showNow({required int id, required String title, required String body}) async {}
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
}

enum NotificationStatus {
  /// Programada en el sistema para su hora.
  scheduled,

  /// Su hora ya llegó mientras seguía programada (el sistema la mostró).
  reached,

  /// Cancelada porque la tarea se completó, se eliminó o cambió.
  cancelled,

  /// Aviso de tareas atrasadas.
  overdueNotice,
}

/// Entrada del historial interno de notificaciones.
class NotificationRecord {
  const NotificationRecord({
    required this.notificationId,
    required this.taskId,
    required this.title,
    required this.at,
    required this.status,
    required this.updatedAt,
  });

  final int notificationId;
  final String? taskId;
  final String title;
  final DateTime at;
  final NotificationStatus status;
  final DateTime updatedAt;

  NotificationRecord copyWith({NotificationStatus? status, DateTime? updatedAt}) => NotificationRecord(
    notificationId: notificationId,
    taskId: taskId,
    title: title,
    at: at,
    status: status ?? this.status,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    'notificationId': notificationId,
    'taskId': taskId,
    'title': title,
    'at': at.toIso8601String(),
    'status': status.name,
    'updatedAt': updatedAt.toIso8601String(),
  };

  static NotificationRecord? fromJson(Object? json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse('${json['at']}');
    final updated = DateTime.tryParse('${json['updatedAt']}');
    final status = NotificationStatus.values.where((s) => s.name == json['status']).firstOrNull;
    if (at == null || updated == null || status == null || json['notificationId'] is! num) return null;
    return NotificationRecord(
      notificationId: (json['notificationId'] as num).toInt(),
      taskId: json['taskId'] as String?,
      title: '${json['title']}',
      at: at,
      status: status,
      updatedAt: updated,
    );
  }
}

/// Mantiene las notificaciones del sistema alineadas con la agenda.
///
/// [reconcile] es idempotente: compara lo que debería estar programado
/// (tareas y eventos pendientes con hora futura) con el historial y solo
/// programa, actualiza o cancela lo necesario. Nunca notifica tareas
/// completadas y no duplica avisos. Los avisos de atrasos se limitan a uno
/// por día local. Funciona sin conexión (todo es local).
class NotificationService extends ChangeNotifier {
  NotificationService({required this.scheduler, required this.storage, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const historyKey = 'moodydo.notifications.v1';
  static const overdueDayKey = 'moodydo.notifications.overdue_day.v1';
  static const overdueNoticeId = 1;
  static const maxHistory = 100;

  /// Antelación del aviso de un evento próximo.
  static const eventLeadTime = Duration(minutes: 15);

  final NotificationScheduler scheduler;
  final TaskStorage storage;
  final DateTime Function() _clock;

  List<NotificationRecord> _history = const [];
  bool _started = false;
  Future<void> _queue = Future.value();

  List<NotificationRecord> get history => List.unmodifiable(_history.reversed);
  bool get supported => scheduler.supportsScheduling;
  int get upcomingCount => _history.where((r) => r.status == NotificationStatus.scheduled).length;

  /// Id estable por tarea (31 bits, distinto del aviso de atrasos).
  static int idFor(String taskId) {
    var hash = 17;
    for (final unit in taskId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash <= overdueNoticeId ? hash + 2 : hash;
  }

  /// Serializa las conciliaciones para que dos cambios seguidos no programen
  /// la misma notificación dos veces.
  Future<void> reconcile(List<Task> tasks) {
    _queue = _queue.then((_) => _reconcile(tasks)).catchError((Object error) {
      debugPrint('No se pudieron actualizar las notificaciones: $error');
    });
    return _queue;
  }

  /// Los avisos ya programados llevan la hora escrita en su texto: al cambiar el
  /// formato se cancelan y se vuelven a crear con el texto nuevo.
  Future<void> refreshTexts(List<Task> tasks) {
    _queue = _queue.then((_) async {
      for (final record in _history.where((r) => r.status == NotificationStatus.scheduled).toList()) {
        await scheduler.cancel(record.notificationId);
      }
      _history = _history.where((r) => r.status != NotificationStatus.scheduled).toList();
      await _reconcile(tasks);
    }).catchError((Object error) {
      debugPrint('No se pudieron actualizar las notificaciones: $error');
    });
    return _queue;
  }

  Future<void> _reconcile(List<Task> tasks) async {
    final now = _clock();
    if (!_started) {
      _started = true;
      _history = await _load();
      // Al abrir una sesión el sistema puede tener avisos de otra sesión:
      // se limpian y se vuelve a programar solo lo de esta.
      await scheduler.cancelAll();
      // Las que ya pasaron se marcan como alcanzadas; el resto se retira del
      // historial y se vuelve a añadir abajo si sigue vigente.
      _history = [
        for (final record in _history)
          if (record.status != NotificationStatus.scheduled)
            record
          else if (!record.at.isAfter(now))
            record.copyWith(status: NotificationStatus.reached, updatedAt: now),
      ];
    }

    final desired = <int, (Task, DateTime)>{};
    for (final task in tasks) {
      final id = task.id;
      final start = task.scheduledStart;
      if (id == null || start == null || !task.isActive || !start.isAfter(now)) continue;
      // Los eventos avisan un poco antes para poder llegar; las tareas, al empezar.
      final early = start.subtract(eventLeadTime);
      desired[idFor(id)] = (task, task.isEvent && early.isAfter(now) ? early : start);
    }

    final next = <NotificationRecord>[];
    final active = <int, NotificationRecord>{};
    for (final record in _history) {
      if (record.status != NotificationStatus.scheduled) {
        next.add(record);
        continue;
      }
      final wanted = desired[record.notificationId];
      if (!record.at.isAfter(now) && (wanted == null || wanted.$2 == record.at)) {
        next.add(record.copyWith(status: NotificationStatus.reached, updatedAt: now));
      } else if (wanted == null || wanted.$2 != record.at || wanted.$1.title != record.title) {
        await scheduler.cancel(record.notificationId);
        next.add(record.copyWith(status: NotificationStatus.cancelled, updatedAt: now));
      } else {
        active[record.notificationId] = record;
        next.add(record);
      }
    }

    if (scheduler.supportsScheduling) {
      for (final entry in desired.entries) {
        if (active.containsKey(entry.key)) continue;
        final (task, start) = entry.value;
        await scheduler.schedule(
          id: entry.key,
          title: task.isEvent ? 'Evento: ${task.title}' : 'Tarea: ${task.title}',
          body: _body(task, task.scheduledStart ?? start),
          at: start,
        );
        next.add(NotificationRecord(
          notificationId: entry.key,
          taskId: task.id,
          title: task.title,
          at: start,
          status: NotificationStatus.scheduled,
          updatedAt: now,
        ));
      }

      final overdue = tasks.where((task) => task.isOverdueAt(now)).toList();
      final today = '${now.year}-${now.month}-${now.day}';
      if (overdue.isNotEmpty && await storage.read(overdueDayKey) != today) {
        await scheduler.showNow(
          id: overdueNoticeId,
          title: overdue.length == 1 ? 'Tienes 1 tarea atrasada' : 'Tienes ${overdue.length} tareas atrasadas',
          body: overdue.take(3).map((task) => task.title).join(' · '),
        );
        await storage.write(overdueDayKey, today);
        next.add(NotificationRecord(
          notificationId: overdueNoticeId,
          taskId: null,
          title: '${overdue.length} atrasada${overdue.length == 1 ? '' : 's'}',
          at: now,
          status: NotificationStatus.overdueNotice,
          updatedAt: now,
        ));
      }
    }

    _history = next.length > maxHistory ? next.sublist(next.length - maxHistory) : next;
    await storage.write(historyKey, jsonEncode(_history.map((r) => r.toJson()).toList()));
    notifyListeners();
  }

  static String _body(Task task, DateTime start) {
    final time = TimeFormat.clock(start);
    final duration = task.hasKnownDuration ? ' · ${task.durationMinutes} min' : '';
    return 'Empieza a las $time$duration';
  }

  Future<List<NotificationRecord>> _load() async {
    final encoded = await storage.read(historyKey);
    if (encoded == null || encoded.isEmpty) return [];
    try {
      return (jsonDecode(encoded) as List<dynamic>).map(NotificationRecord.fromJson).whereType<NotificationRecord>().toList();
    } on FormatException {
      return [];
    }
  }
}
