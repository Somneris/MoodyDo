// Qué hace: Notificaciones locales: avisos exactos 10 minutos antes, aviso de lo
//   atrasado a la mañana siguiente e historial con leídas y logros.
// Usado por: estado/controlador_de_la_app.dart, estado/controlador_de_sesion.dart,
//   main.dart, pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: modelos/actividad.dart, servicios/formato_de_hora.dart,
//   servicios/guardar_actividades.dart, paquete flutter_local_notifications,
//   paquete timezone
// Notas: Funciona sin conexión y con la app cerrada (alarmas exactas). Solo se
//   entregan en Android.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../modelos/actividad.dart';
import 'guardar_actividades.dart';
import 'formato_de_hora.dart';

/// Acceso al sistema de notificaciones del dispositivo.
abstract interface class NotificationScheduler {
  /// `true` si la plataforma puede programar notificaciones (Android).
  bool get supportsScheduling;

  Future<void> schedule({required int id, required String title, required String body, required DateTime at, String? payload});

  Future<void> showNow({required int id, required String title, required String body, String? payload});

  Future<void> cancel(int id);

  Future<void> cancelAll();
}

/// Toques en una notificación: llevan el id de la actividad que se debe abrir.
class NotificationTaps {
  NotificationTaps._();

  static final _controller = StreamController<String>.broadcast();

  /// Actividades tocadas mientras la app estaba abierta o en segundo plano.
  static Stream<String> get stream => _controller.stream;

  /// Actividad tocada que abrió la app desde cerrada; se consume una vez.
  static String? pendingLaunch;

  static void add(String? taskId) {
    if (taskId == null || taskId.isEmpty) return;
    _controller.add(taskId);
  }

  static String? takeLaunch() {
    final value = pendingLaunch;
    pendingLaunch = null;
    return value;
  }
}

/// Implementación con `flutter_local_notifications` (Android).
///
/// Usa alarmas exactas (`exactAllowWhileIdle`, permiso `USE_EXACT_ALARM`) para
/// que el aviso llegue a su hora aunque la app esté cerrada y el teléfono en
/// reposo. Si el sistema las rechazara, se programa en modo inexacto. El plugin
/// vuelve a programar los avisos tras reiniciar el teléfono.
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
    category: AndroidNotificationCategory.reminder,
    // El icono pequeño es la esfera de MoodyDo en blanco (Android no acepta el
    // icono adaptable de la app ahí).
    icon: 'ic_notification',
    color: Color(0xFF2D7CFF),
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
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
        onDidReceiveNotificationResponse: (response) => NotificationTaps.add(response.payload),
      );
      final launch = await plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        NotificationTaps.pendingLaunch = launch!.notificationResponse?.payload;
      }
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
  Future<void> schedule({required int id, required String title, required String body, required DateTime at, String? payload}) async {
    Future<void> zoned(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: const NotificationDetails(android: _channel),
      androidScheduleMode: mode,
      payload: payload,
    );
    try {
      await zoned(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (error) {
      debugPrint('Sin alarmas exactas, se programa en modo inexacto: $error');
      await zoned(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  @override
  Future<void> showNow({required int id, required String title, required String body, String? payload}) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: const NotificationDetails(android: _channel),
    payload: payload,
  );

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
  Future<void> schedule({required int id, required String title, required String body, required DateTime at, String? payload}) async {}
  @override
  Future<void> showNow({required int id, required String title, required String body, String? payload}) async {}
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

  /// Aviso de actividades atrasadas.
  overdueNotice,

  /// Logro desbloqueado.
  achievement,
}

/// Entrada del historial de notificaciones.
class NotificationRecord {
  const NotificationRecord({
    required this.notificationId,
    required this.taskId,
    required this.title,
    required this.at,
    required this.status,
    required this.updatedAt,
    this.body = '',
    this.read = false,
  });

  final int notificationId;
  final String? taskId;
  final String title;
  final String body;
  final DateTime at;
  final NotificationStatus status;
  final DateTime updatedAt;
  final bool read;

  /// Identifica el aviso dentro del historial (el id del sistema se repite en
  /// los avisos de atrasos y de logros).
  String get key => '$notificationId-${status.name}-${at.millisecondsSinceEpoch}-$title';

  /// Ya ocurrió y se muestra en el historial.
  bool get isFeed =>
      status == NotificationStatus.reached ||
      status == NotificationStatus.overdueNotice ||
      status == NotificationStatus.achievement;

  NotificationRecord copyWith({NotificationStatus? status, DateTime? updatedAt, bool? read}) => NotificationRecord(
    notificationId: notificationId,
    taskId: taskId,
    title: title,
    body: body,
    at: at,
    status: status ?? this.status,
    updatedAt: updatedAt ?? this.updatedAt,
    read: read ?? this.read,
  );

  Map<String, Object?> toJson() => {
    'notificationId': notificationId,
    'taskId': taskId,
    'title': title,
    'body': body,
    'at': at.toIso8601String(),
    'status': status.name,
    'updatedAt': updatedAt.toIso8601String(),
    'read': read,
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
      body: json['body'] as String? ?? '',
      at: at,
      status: status,
      updatedAt: updated,
      read: json['read'] as bool? ?? false,
    );
  }
}

/// Mantiene las notificaciones del sistema alineadas con la agenda y guarda su
/// historial para el panel.
///
/// [reconcile] es idempotente: compara lo que debería estar programado
/// (tareas y eventos pendientes con hora futura) con el historial y solo
/// programa, actualiza o cancela lo necesario. Nunca notifica tareas
/// completadas y no duplica avisos. El aviso de atrasos se programa para las
/// 9:00 del día siguiente, así llega aunque la app esté cerrada. Funciona sin
/// conexión (todo es local).
class NotificationService extends ChangeNotifier {
  NotificationService({required this.scheduler, required this.storage, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const historyKey = 'moodydo.notifications.v1';
  static const overdueDayKey = 'moodydo.notifications.overdue_day.v1';

  /// Aviso inmediato de atrasos (al abrir la app con algo atrasado).
  static const overdueNoticeId = 1;

  /// Aviso de atrasos programado para la mañana siguiente.
  static const overdueMorningId = 2;
  static const maxHistory = 100;

  /// Antelación de los avisos de tareas y eventos.
  /// Avisos antes de empezar: ninguno por defecto (el recordatorio es a la
  /// hora). Se conserva para elegir uno en los ajustes.
  static const leadTime = Duration.zero;

  /// Hora del aviso de lo que quedó sin resolver el día anterior.
  static const overdueMorningHour = 9;

  final NotificationScheduler scheduler;
  final TaskStorage storage;
  final DateTime Function() _clock;

  List<NotificationRecord> _history = const [];
  bool _started = false;

  /// C&A5: hasta dos avisos antes de cada actividad, en minutos («Ninguno»
  /// por defecto). El recordatorio a la hora siempre está.
  List<int> _leads = const [];

  /// El recordatorio temporal para marcar: 10 min después de que termine cada
  /// actividad que siga sin marcar. Moody lo activa y lo apaga solo.
  bool _markReminder = false;

  /// Minutos después del fin para el recordatorio de marcar.
  static const markReminderDelay = Duration(minutes: 10);

  List<int> get leads => _leads;
  bool get markReminder => _markReminder;

  /// Cambia los avisos antes y el recordatorio para marcar; la próxima
  /// conciliación los aplica.
  /// C&A5: avisos importantes (lo atrasado) en el teléfono.
  bool _important = true;

  /// Hora de despertar (minutos): los avisos del día sin hora llegan a esa
  /// hora, nunca mientras duermes.
  int _wakeMinute = 7 * 60;

  /// La idea de la semana (domingo 19:00); `null` la apaga.
  String? _weeklyIdea;

  /// Más de estas tareas sin hora en un día: una sola notificación (N3).
  static const groupAbove = 3;

  void configure({List<int>? leads, bool? markReminder, bool? important, int? wakeMinute, String? weeklyIdea, bool clearIdea = false}) {
    if (important != null) _important = important;
    if (wakeMinute != null) _wakeMinute = wakeMinute;
    if (weeklyIdea != null || clearIdea) _weeklyIdea = weeklyIdea;
    if (leads != null) _leads = [for (final m in leads) if (m > 0) m]..sort((a, b) => b.compareTo(a));
    if (markReminder != null) _markReminder = markReminder;
  }
  Future<void> _queue = Future.value();

  /// Todo el historial, del más reciente al más antiguo.
  List<NotificationRecord> get history => List.unmodifiable(_history.reversed);

  /// Lo que ya llegó (avisos, atrasos y logros), del más reciente al más antiguo.
  List<NotificationRecord> get feed => [
    for (final record in _history.reversed)
      if (record.isFeed) record,
  ];

  /// Avisos programados que aún no llegan, del más próximo al más lejano.
  List<NotificationRecord> get upcoming =>
      _history.where((r) => r.status == NotificationStatus.scheduled && r.notificationId != overdueMorningId).toList()
        ..sort((a, b) => a.at.compareTo(b.at));

  bool get supported => scheduler.supportsScheduling;
  int get upcomingCount => upcoming.length;
  /// Solo cuenta lo reciente: lo de días anteriores ya no se muestra.
  int get unreadCount {
    final from = _clock().subtract(const Duration(hours: 24));
    return feed.where((r) => !r.read && r.at.isAfter(from)).length;
  }

  static String _minutesText(int minutes) => minutes >= 60 && minutes % 60 == 0 ? '${minutes ~/ 60} h' : '$minutes min';

  /// Id estable por tarea (31 bits, distinto de los avisos de atrasos).
  static int idFor(String taskId) {
    var hash = 17;
    for (final unit in taskId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash <= overdueMorningId ? hash + 3 : hash;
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

  /// Pasa al historial los avisos cuya hora ya llegó (por ejemplo, al abrir el
  /// panel), sin tocar el sistema.
  Future<void> refreshReached() {
    _queue = _queue.then((_) async {
      final now = _clock();
      var changed = false;
      _history = [
        for (final record in _history)
          if (record.status == NotificationStatus.scheduled && !record.at.isAfter(now))
            () {
              changed = true;
              return record.notificationId == overdueMorningId
                  ? record.copyWith(status: NotificationStatus.overdueNotice, updatedAt: now)
                  : record.copyWith(status: NotificationStatus.reached, updatedAt: now);
            }()
          else
            record,
      ];
      if (changed) await _save();
    });
    return _queue;
  }

  /// Marca todo el historial como leído.
  Future<void> markAllRead() {
    _queue = _queue.then((_) async {
      _history = [for (final record in _history) record.isFeed ? record.copyWith(read: true) : record];
      await _save();
    });
    return _queue;
  }

  /// Marca como leídos los avisos indicados (por ejemplo, al abrirlos o al
  /// verlos en el panel).
  Future<void> markRead(Iterable<String> keys) {
    final wanted = keys.toSet();
    _queue = _queue.then((_) async {
      var changed = false;
      _history = [
        for (final record in _history)
          if (record.isFeed && !record.read && wanted.contains(record.key))
            () {
              changed = true;
              return record.copyWith(read: true);
            }()
          else
            record,
      ];
      if (changed) await _save();
    });
    return _queue;
  }

  /// Quita un aviso del historial; los demás se conservan.
  Future<void> remove(String key) {
    _queue = _queue.then((_) async {
      final before = _history.length;
      _history = _history.where((record) => !(record.isFeed && record.key == key)).toList();
      if (_history.length != before) await _save();
    });
    return _queue;
  }

  /// Limpia el historial; los avisos programados siguen en pie.
  Future<void> clearFeed() {
    _queue = _queue.then((_) async {
      _history = _history.where((record) => !record.isFeed).toList();
      await _save();
    });
    return _queue;
  }

  /// Registra un logro desbloqueado en el historial.
  Future<void> addAchievement({required String title, required String body}) {
    _queue = _queue.then((_) async {
      final now = _clock();
      _history = [
        ..._history,
        NotificationRecord(
          notificationId: 0,
          taskId: null,
          title: title,
          body: body,
          at: now,
          status: NotificationStatus.achievement,
          updatedAt: now,
        ),
      ];
      await _save();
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
      // Las que ya pasaron pasan al historial; el resto se retira y se vuelve
      // a añadir abajo si sigue vigente.
      _history = [
        for (final record in _history)
          if (record.status != NotificationStatus.scheduled)
            record
          else if (!record.at.isAfter(now))
            record.notificationId == overdueMorningId
                ? record.copyWith(status: NotificationStatus.overdueNotice, updatedAt: now)
                : record.copyWith(status: NotificationStatus.reached, updatedAt: now),
      ];
    }

    // Lo que debería estar programado: (actividad, cuándo, título, texto).
    final desired = <int, (Task, DateTime, String, String)>{};
    for (final task in tasks) {
      final id = task.id;
      final start = task.scheduledStart;
      if (id == null || start == null || !task.isActive) continue;
      // De las rutinas, las próximas dos semanas: Android limita las alarmas.
      if (task.routineId != null && start.difference(now).inDays > 14) continue;
      if (start.isAfter(now)) {
        // A la hora: solo el título y, debajo, de qué hora a qué hora.
        final early = start.subtract(leadTime);
        desired[idFor(id)] = (task, early.isAfter(now) ? early : start, task.title, _body(task, start));
        // C&A5: los avisos antes.
        for (final (k, minutes) in _leads.take(2).toSet().indexed) {
          final at = start.subtract(Duration(minutes: minutes));
          if (!at.isAfter(now)) continue;
          desired[idFor('$id#lead${k + 1}')] = (task, at, task.title, 'Empieza en ${_minutesText(minutes)} · ${_body(task, start)}');
        }
      }
      // El recordatorio temporal para marcar.
      final end = task.scheduledEnd;
      if (_markReminder && !task.allDay && task.hasKnownDuration && end != null && !task.isCompleted) {
        final at = end.add(markReminderDelay);
        if (at.isAfter(now)) desired[idFor('$id#mark')] = (task, at, '¿Terminaste ${task.title}?', 'Márcala para saber cómo te fue.');
      }
    }

    // N2 y N3: las tareas del día sin hora, a la hora de despertar. Hasta 3,
    // una por una; si son más, una sola que abre el día.
    final untimedByDay = <DateTime, List<Task>>{};
    for (final task in tasks) {
      final date = task.scheduledDate;
      if (task.id == null || !task.isActive || task.isEvent || date == null || task.scheduledHour != null) continue;
      final at = DateTime(date.year, date.month, date.day).add(Duration(minutes: _wakeMinute));
      if (!at.isAfter(now)) continue;
      untimedByDay.putIfAbsent(DateTime(date.year, date.month, date.day), () => []).add(task);
    }
    for (final MapEntry(key: day, value: list) in untimedByDay.entries) {
      final at = day.add(Duration(minutes: _wakeMinute));
      if (list.length > groupAbove) {
        final key = '${day.year}-${day.month}-${day.day}';
        desired[idFor('day#$key')] = (list.first, at, 'Tienes ${list.length} tareas para hoy', 'Toca para verlas');
      } else {
        for (final task in list) {
          desired[idFor('${task.id}#day')] = (task, at, task.title, 'Hoy, sin hora');
        }
      }
    }
    // La idea de la semana: el próximo domingo a las 19:00.
    final idea = _weeklyIdea;
    if (idea != null && tasks.isNotEmpty) {
      var sunday = DateTime(now.year, now.month, now.day + (7 - now.weekday) % 7, 19);
      if (!sunday.isAfter(now)) sunday = sunday.add(const Duration(days: 7));
      desired[idFor('idea#week')] = (tasks.first, sunday, 'Tengo una idea para tu semana', idea);
    }

    final next = <NotificationRecord>[];
    final active = <int, NotificationRecord>{};
    for (final record in _history) {
      if (record.status != NotificationStatus.scheduled || record.notificationId == overdueMorningId) {
        if (record.notificationId != overdueMorningId || record.status != NotificationStatus.scheduled) next.add(record);
        continue;
      }
      final wanted = desired[record.notificationId];
      if (!record.at.isAfter(now) && (wanted == null || wanted.$2 == record.at)) {
        next.add(record.copyWith(status: NotificationStatus.reached, updatedAt: now));
      } else if (wanted == null || wanted.$2 != record.at || wanted.$3 != record.title) {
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
        final (task, at, title, body) = entry.value;
        await scheduler.schedule(id: entry.key, title: title, body: body, at: at, payload: task.id);
        next.add(NotificationRecord(
          notificationId: entry.key,
          taskId: task.id,
          title: task.title,
          body: body,
          at: at,
          status: NotificationStatus.scheduled,
          updatedAt: now,
        ));
      }

      // Lo que ya quedó atrasado (de días anteriores): un aviso al día.
      final overdue = _important ? tasks.where((task) => task.isPastDueAt(now)).toList() : const <Task>[];
      final today = '${now.year}-${now.month}-${now.day}';
      if (overdue.isNotEmpty && await storage.read(overdueDayKey) != today) {
        final title = overdue.length == 1 ? 'Tienes 1 actividad atrasada' : 'Tienes ${overdue.length} actividades atrasadas';
        final body = overdue.take(3).map((task) => task.title).join(' · ');
        await scheduler.showNow(id: overdueNoticeId, title: title, body: body, payload: overdue.length == 1 ? overdue.single.id : null);
        await storage.write(overdueDayKey, today);
        next.add(NotificationRecord(
          notificationId: overdueNoticeId,
          taskId: overdue.length == 1 ? overdue.single.id : null,
          title: title,
          body: body,
          at: now,
          status: NotificationStatus.overdueNotice,
          updatedAt: now,
        ));
      }

      // Lo de hoy que siga abierto se pregunta mañana a primera hora, aunque la
      // app esté cerrada.
      await scheduler.cancel(overdueMorningId);
      final tomorrow = DateTime(now.year, now.month, now.day + 1, overdueMorningHour);
      final pendingToday = !_important ? const <Task>[] : tasks.where((task) => task.isActive && !task.isPastDueAt(now) && task.isPastDueAt(tomorrow)).toList();
      if (pendingToday.isNotEmpty) {
        final title = pendingToday.length == 1 ? '¿Pudiste hacer ${pendingToday.single.title}?' : '${pendingToday.length} actividades de ayer siguen abiertas';
        final body = pendingToday.length == 1 ? 'Cuéntame qué pasó para reorganizarla.' : pendingToday.take(3).map((task) => task.title).join(' · ');
        await scheduler.schedule(
          id: overdueMorningId,
          title: title,
          body: body,
          at: tomorrow,
          payload: pendingToday.length == 1 ? pendingToday.single.id : null,
        );
        next.add(NotificationRecord(
          notificationId: overdueMorningId,
          taskId: pendingToday.length == 1 ? pendingToday.single.id : null,
          title: title,
          body: body,
          at: tomorrow,
          status: NotificationStatus.scheduled,
          updatedAt: now,
        ));
      }
    }

    _history = next.length > maxHistory ? next.sublist(next.length - maxHistory) : next;
    await _save();
  }

  Future<void> _save() async {
    await storage.write(historyKey, jsonEncode(_history.map((r) => r.toJson()).toList()));
    notifyListeners();
  }

  static String _body(Task task, DateTime start) {
    final time = TimeFormat.clock(start);
    final end = task.scheduledEnd;
    return task.hasKnownDuration && end != null ? '$time–${TimeFormat.clock(end)}' : 'A las $time';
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
