// Qué hace: Estado de la app y casos de uso: tareas, planificación, memoria,
//   energía, vencidas y retención.
// Usado por: comun/componentes/anillo_de_energia.dart,
//   comun/componentes/encabezado.dart, comun/navegacion/flujo_de_rutinas.dart,
//   comun/navegacion/flujos.dart, demostracion/cargar_datos_de_prueba.dart,
//   demostracion/escenario_de_un_mes.dart, demostracion/modo_demostracion.dart,
//   estado/controlador_de_sesion.dart, main.dart,
//   pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/completar/pantallas/preguntas_de_moody.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/cargar_demostracion.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/componentes/estado_de_sincronizacion.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/ajustes_de_notificaciones.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart,
//   pantallas/listas/componentes/como_vas_en_categoria.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: algoritmo/aprendizaje_por_franja.dart,
//   algoritmo/choques_de_rutinas.dart, algoritmo/curva_de_energia.dart,
//   algoritmo/energia_estimada.dart, algoritmo/espacios_libres.dart,
//   algoritmo/gasto_de_energia.dart, algoritmo/indicadores_de_progreso.dart,
//   algoritmo/lo_que_encontre.dart, algoritmo/memoria_por_categoria.dart,
//   algoritmo/motor_de_horarios.dart, algoritmo/mover_actividades.dart,
//   algoritmo/racha_y_logros.dart, algoritmo/recomendar_al_planificar.dart,
//   algoritmo/recomendar_lugar.dart, algoritmo/reglas_de_categorias.dart,
//   algoritmo/reglas_por_pilares.dart, modelos/actividad.dart,
//   modelos/categoria.dart, modelos/estado_de_energia.dart, modelos/perfil.dart,
//   modelos/registro_diario.dart, modelos/rutina.dart,
//   servicios/almacenamiento_por_cuenta.dart, servicios/estilo_de_categorias.dart,
//   servicios/formato_de_hora.dart, servicios/guardar_actividades.dart,
//   servicios/guardar_ajustes.dart, servicios/guardar_perfil.dart,
//   servicios/guardar_registros_diarios.dart,
//   servicios/limpieza_de_lo_antiguo.dart,
//   servicios/notificaciones_del_sistema.dart, sincronizacion/sincronizar.dart
// Notas: Las pantallas solo hablan con este controlador; aquí no hay interfaz.
import '../algoritmo/choques_de_rutinas.dart';
import '../modelos/rutina.dart';
import '../servicios/formato_de_hora.dart';
import '../algoritmo/indicadores_de_progreso.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../algoritmo/mover_actividades.dart';
import '../algoritmo/espacios_libres.dart';
import '../algoritmo/memoria_por_categoria.dart';
import '../algoritmo/reglas_de_categorias.dart';
import '../algoritmo/gasto_de_energia.dart';
import '../algoritmo/curva_de_energia.dart';
import '../algoritmo/energia_estimada.dart';
import '../algoritmo/reglas_por_pilares.dart';
import '../algoritmo/lo_que_encontre.dart';
import '../algoritmo/recomendar_lugar.dart';
import '../algoritmo/recomendar_al_planificar.dart';
import '../algoritmo/aprendizaje_por_franja.dart';
import '../algoritmo/motor_de_horarios.dart';
import '../algoritmo/racha_y_logros.dart';
import '../modelos/categoria.dart';
import '../modelos/registro_diario.dart';
import '../modelos/estado_de_energia.dart';
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';
import '../servicios/estilo_de_categorias.dart';
import '../servicios/guardar_ajustes.dart';
import '../servicios/guardar_registros_diarios.dart';
import '../servicios/notificaciones_del_sistema.dart';
import '../servicios/limpieza_de_lo_antiguo.dart';
import '../servicios/almacenamiento_por_cuenta.dart';
import '../servicios/guardar_actividades.dart';
import '../servicios/guardar_perfil.dart';
import '../sincronizacion/sincronizar.dart';

/// Resultado de una operación que la interfaz comunica al usuario.
class ActionResult {
  const ActionResult(this.message, {this.ok = true});

  const ActionResult.error(this.message) : ok = false;

  final String message;
  final bool ok;
}

/// Resultado de registrar un intento de tarea. Si hay [replanning], la
/// interfaz debe mostrarla y pedir confirmación antes de aplicarla.
class AttemptResult extends ActionResult {
  const AttemptResult(super.message, {super.ok, this.replanning});

  const AttemptResult.error(super.message)
    : replanning = null,
      super(ok: false);

  final ReplanningProposal? replanning;
}

/// Resultado de aplicar una opción de planificación. [freed] propone
/// aprovechar el espacio que quedó libre; nunca se aplica solo.
class PlanOutcome extends ActionResult {
  const PlanOutcome(super.message, {super.ok, this.task, this.freed});

  const PlanOutcome.error(super.message)
    : task = null,
      freed = null,
      super(ok: false);

  final Task? task;
  /// P3: el espacio que quedó libre al reprogramar y qué podría ocuparlo.
  final FreedSlotOffer? freed;
}

/// Respuestas a "¿Llegaste a realizarla?".
enum OverdueAnswer { done, notDone, cancelled }

/// Estado de la aplicación y casos de uso de MoodyDo.
///
/// Las pantallas leen el estado derivado y llaman a estos métodos; la lógica
/// de negocio (algoritmo, persistencia y aprendizaje) no vive en los widgets.
class AppController extends ChangeNotifier {
  AppController({
    TaskRepository? taskRepository,
    UserProfileRepository? profileRepository,
    AppSettingsRepository? settingsRepository,
    DailyLogRepository? dailyLogRepository,
    this.scope = const DataScope.guest(),
    this.initialDisplayName,
    this.isNewAccount = false,
    this.justSignedIn = false,
    this.notifications,
    ScheduleRecommendationEngine? recommendationEngine,
    AgendaReplanner? replanner,
    PlanAdvisor? planAdvisor,
    this.energyCalculator = const EnergyCalculator(),
    this.energyEstimator = const EnergyEstimator(),
    this.retention = const RetentionService(),
    this.profileLearning = const ProfileLearning(),
    this.streakCalculator = const StreakCalculator(),
    this.sync,
    DateTime Function()? clock,
  }) : taskRepository = taskRepository ?? TaskRepository(),
       profileRepository = profileRepository ?? UserProfileRepository(),
       settingsRepository = settingsRepository ?? AppSettingsRepository(),
       dailyLogRepository =
           dailyLogRepository ??
           DailyLogRepository(storage: SharedPreferencesTaskStorage()),
       recommendationEngine =
           recommendationEngine ?? ScheduleRecommendationEngine(),
       replanner = replanner ?? AgendaReplanner(),
       planAdvisor = planAdvisor ?? PlanAdvisor(),
       clock = clock ?? DateTime.now {
    addListener(_syncNotifications);
    // Colores e iconos de las categorías, iguales en toda la app.
    addListener(() => CategoryStyle.configure(_profile.categories));
  }

  final TaskRepository taskRepository;
  final UserProfileRepository profileRepository;
  final AppSettingsRepository settingsRepository;
  final DailyLogRepository dailyLogRepository;

  /// Ámbito de datos de esta sesión (invitado o cuenta).
  final DataScope scope;

  /// Acaba de iniciar sesión en este teléfono.
  final bool justSignedIn;

  /// Nombre pedido al registrarse; se guarda en el perfil al cargar.
  final String? initialDisplayName;

  /// La cuenta se acaba de crear: el cuestionario no espera a ninguna descarga.
  final bool isNewAccount;

  /// Notificaciones locales de la agenda (opcional; local y sin conexión).
  final NotificationService? notifications;
  bool _reconcilePending = false;

  /// Tras cualquier cambio de estado se concilian las notificaciones con la
  /// agenda. Varios cambios seguidos se agrupan en una sola conciliación.
  /// Logro recién desbloqueado en esta sesión, para celebrarlo en el Home.
  final unlockedAchievement = ValueNotifier<Achievement?>(null);
  final _freshAchievements = <Achievement>[];

  /// El siguiente logro por mostrar, si se consiguieron varios a la vez.
  Achievement? takeAchievement() => _freshAchievements.isEmpty ? null : _freshAchievements.removeAt(0);


  static String _dateKey(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  /// Guarda el día en que se desbloquea cada logro y celebra los nuevos. Se
  /// llama en orden tras completar o resolver una actividad (y al cargar, sin
  /// celebrar), para no pisar otras escrituras del historial.
  Future<void> _checkAchievements({bool celebrate = true}) async {
    if (!_profileLoaded || _disposed) return;
    final known = _profile.history.achievementsUnlocked;
    final fresh = achievements.where((a) => a.unlocked && !known.containsKey(a.id)).toList();
    if (fresh.isEmpty) return;
    final today = _dateKey(now);
    try {
      await _saveHistory(_profile.history.copyWith(
        achievementsUnlocked: {...known, for (final a in fresh) a.id: today},
      ));
    } catch (error) {
      debugPrint('No se pudo guardar el logro: $error');
      return;
    }
    if (!celebrate || _disposed) return;
    for (final achievement in fresh) {
      await notifications?.addAchievement(title: 'Logro: ${achievement.title}', body: achievement.description);
    }
    _freshAchievements.addAll(fresh);
    if (unlockedAchievement.value == null) unlockedAchievement.value = takeAchievement();
  }

  /// Día en que se desbloqueó un logro, si se conoce.
  DateTime? achievementDate(String id) {
    final key = _profile.history.achievementsUnlocked[id];
    return key == null ? null : DateTime.tryParse(key);
  }

  void _syncNotifications() {
    final service = notifications;
    if (service == null || !isLoaded || _reconcilePending) return;
    _reconcilePending = true;
    scheduleMicrotask(() {
      _reconcilePending = false;
      _updateMarkReminder();
      service.configure(
        leads: _settings.leads,
        markReminder: _settings.markReminderOn,
        important: _settings.importantNotices,
        wakeMinute: _profile.sleepWindow?.wakeMinute,
        weeklyIdea: _settings.moodyIdeas ? weeklyIdea : null,
        clearIdea: !_settings.moodyIdeas || weeklyIdea == null,
      );
      service.reconcile(_tasks);
    });
  }

  // ---------------------------------------------------------------------------
  // Marcar a tiempo (sección 6 del artifact)
  // ---------------------------------------------------------------------------

  /// Margen para marcar a tiempo una actividad con hora: 1 h después del fin.
  static const markMargin = Duration(hours: 1);

  /// Marcada tarde: se marcó después de su margen (con hora) o después de su
  /// día (sin hora). Cuenta como cumplida, pero aparte para «Marcar a tiempo».
  static bool isMarkedLate(Task task) {
    final marked = task.confirmedAt ?? task.completedAt;
    if (!task.isCompleted || marked == null) return false;
    final end = task.scheduledEnd;
    if (end != null && !task.allDay && task.scheduledHour != null) return marked.isAfter(end.add(markMargin));
    final date = task.scheduledDate;
    return date != null && !marked.isBefore(DateTime(date.year, date.month, date.day + 1));
  }

  /// Actividades con hora que ya terminaron en los últimos [days] días:
  /// (marcadas a tiempo, olvidadas o marcadas tarde, total).
  (int, int, int) markStats(int days) {
    final from = now.subtract(Duration(days: days));
    var onTime = 0, forgotten = 0;
    for (final task in _tasks) {
      final end = task.scheduledEnd;
      if (task.isNote || task.allDay || task.scheduledHour == null || end == null) continue;
      if (task.resolution == TaskResolution.cancelled) continue;
      if (end.isBefore(from) || end.add(markMargin).isAfter(now)) continue;
      if (task.isCompleted && !isMarkedLate(task)) {
        onTime++;
      } else {
        forgotten++;
      }
    }
    return (onTime, forgotten, onTime + forgotten);
  }

  /// El recordatorio temporal: se activa si en 14 días se olvidó marcar el
  /// 30 % o más (con al menos 10 actividades) y se apaga cuando en 7 días se
  /// marca a tiempo el 85 % o más.
  void _updateMarkReminder() {
    final on = _settings.markReminderOn;
    bool next = on;
    if (!on) {
      // Si la persona lo apagó, descansa 14 días.
      final off = DateTime.tryParse(_settings.markReminderOffOn ?? '');
      if (off != null && now.difference(off).inDays < 14) return;
      final (_, forgotten, total) = markStats(14);
      next = total >= 10 && forgotten / total >= .30;
    } else {
      final (onTime, _, total) = markStats(7);
      if (total >= 5 && onTime / total >= .85) next = false;
    }
    if (next == on) return;
    _settings = _settings.copyWith(markReminderOn: next);
    unawaited(_saveSettingsQuietly());
  }

  bool get markReminderOn => _settings.markReminderOn;

  /// RE5: la persona apaga el recordatorio para marcar.
  Future<void> turnOffMarkReminder() async {
    _settings = _settings.copyWith(markReminderOn: false, markReminderOffOn: now.toIso8601String());
    await _saveSettingsQuietly();
    notifyListeners();
  }

  /// RE6: recordar, al poner la duración, que esa categoría suele tardar más.
  Future<void> remindDuration(String category, int percent) async {
    _settings = _settings.copyWith(durationReminders: {..._settings.durationReminders, category: percent});
    await _saveSettingsQuietly();
    notifyListeners();
  }

  int? durationReminderFor(String? category) => category == null ? null : _settings.durationReminders[category];

  /// Lo primero que conviene mejorar según «Lo que encontré», para la idea de
  /// la semana; `null` si todo va bien o aún no hay datos.
  String? get weeklyIdea {
    final (ready, _, _) = ProgressModules.readiness(_tasks, now);
    if (!ready) return null;
    for (final module in ideas) {
      return module.tip ?? module.big ?? module.title;
    }
    return null;
  }

  /// Las ideas de Moody: los módulos que conviene mejorar (N1).
  List<ProgressModule> get ideas => [
    for (final m in const ProgressModules().compute(tasks: _tasks, profile: _profile, now: now, sleepPlans: sleepPlansRecent, marks: markStats(14), markReminderOn: markReminderOn))
      if (!m.good && m.code != 'PM9') m,
  ];
  bool get importantNotices => _settings.importantNotices;
  bool get moodyIdeas => _settings.moodyIdeas;

  /// C&A5: los interruptores de avisos importantes e ideas de Moody.
  Future<void> setNoticeSwitches({bool? important, bool? ideas}) async {
    _settings = _settings.copyWith(importantNotices: important, moodyIdeas: ideas);
    notifyListeners();
    await _saveSettingsQuietly();
    _syncNotifications();
  }
  List<int> get leads => _settings.leads;

  /// C&A5: los avisos antes (hasta dos; `null` es «Ninguno»).
  Future<void> setLeads(int? first, int? second) async {
    _settings = _settings.copyWith(leads: [?first, ?second]);
    notifyListeners();
    await _saveSettingsQuietly();
    _syncNotifications();
  }

  /// EV5 «Lo olvidé»: se anota. Devuelve `true` si van 2 en 14 días y no hay
  /// avisos antes: Moody ofrece uno 30 min antes.
  Future<bool> recordForgotEvent() async {
    final from = now.subtract(const Duration(days: 14));
    final kept = [
      for (final day in _settings.forgotEvents)
        if (DateTime.tryParse(day)?.isAfter(from) ?? false) day,
      DailyLog.keyFor(now),
    ];
    _settings = _settings.copyWith(forgotEvents: kept);
    await _saveSettingsQuietly();
    return kept.length >= 2 && _settings.leads.isEmpty;
  }

  /// AV6: planificó 3 veces o más en su horario de sueño en 14 días.
  int get sleepPlansRecent {
    final from = now.subtract(const Duration(days: 14));
    return _profile.history.outOfHoursLog.where((r) => r.reason == 'sleep' && r.at.isAfter(from)).length;
  }

  bool get showSleepNotice {
    if (sleepPlansRecent < 3) return false;
    final dismissed = DateTime.tryParse(_settings.sleepNoticeDismissedOn ?? '');
    return dismissed == null || now.difference(dismissed).inDays >= 7;
  }

  Future<void> dismissSleepNotice() async {
    _settings = _settings.copyWith(sleepNoticeDismissedOn: DailyLog.keyFor(now));
    notifyListeners();
    await _saveSettingsQuietly();
  }
  final ScheduleRecommendationEngine recommendationEngine;
  final AgendaReplanner replanner;
  final PlanAdvisor planAdvisor;

  /// Recomienda dónde (día, jornada y posición) y revisa horarios.
  final PlacementAdvisor placementAdvisor = PlacementAdvisor();
  final EnergyCalculator energyCalculator;
  final EnergyEstimator energyEstimator;
  final RetentionService retention;
  final ProfileLearning profileLearning;
  final StreakCalculator streakCalculator;
  final DateTime Function() clock;

  /// Sincronización remota (opcional). Sin ella la app es solo local.
  final SyncService? sync;

  List<Task> _tasks = const [];
  UserProfile _profile = UserProfile();
  AppSettings _settings = const AppSettings();
  List<DailyLog> _dailyLogs = const [];
  bool _tasksLoaded = false;
  bool _profileLoaded = false;
  String? _loadError;
  int _celebration = 0;

  List<Task> get tasks => _tasks;
  UserProfile get profile => _profile;
  AppSettings get settings => _settings;
  /// La energía de ahora como estado: la usan el puntaje y los avisos.
  EnergyState? get energyState => EnergyState(currentEnergy: displayedEnergy ?? 100, updatedAt: now);

  /// La curva del día con las reglas fijas.
  EnergyCurve get energyCurve => EnergyCurve(_profile);

  /// Con qué energía empezó hoy («¿Cómo amaneciste?»); sin respuesta, 100.
  double get morningEnergy => todayLog?.energy ?? EnergyCurve.morningGreat;

  /// Lo que gastaron hoy las actividades completadas.
  double get spentToday => spentTodayTasks.fold(0.0, (sum, task) {
    final before = task.energyBeforeTask;
    final after = task.energyAfterTask;
    return before != null && after != null && before > after ? sum + (before - after) : sum;
  });

  /// Lo completado hoy (por la fecha en que se completó) que gastó energía.
  List<Task> get spentTodayTasks => _tasks
      .where((task) =>
          task.isCompleted &&
          _isSameDay(task.completedAt, now) &&
          (task.energyBeforeTask ?? 0) > (task.energyAfterTask ?? 0))
      .toList();
  List<DailyLog> get dailyLogs => _dailyLogs;
  bool get isGuest => scope.isGuest;
  bool get isLoaded => _tasksLoaded && _profileLoaded;
  bool get profileLoaded => _profileLoaded;
  String? get loadError => _loadError;

  /// Se incrementa al completar una tarea o aplicar una replanificación para
  /// que las animaciones (esfera) reaccionen.
  int get celebration => _celebration;

  Future<void> load() async {
    _scheduleMinuteTick();
    final errors = <String>[];
    try {
      _settings = await settingsRepository.load();
    } catch (_) {
      errors.add('preferencias');
    }
    try {
      _tasks = await taskRepository.loadTasks();
    } catch (_) {
      errors.add('tareas');
    }
    _tasksLoaded = true;
    try {
      _profile = await profileRepository.loadProfile() ?? UserProfile();
    } catch (_) {
      errors.add('perfil');
    }
    _profileLoaded = true;
    try {
      _dailyLogs = await dailyLogRepository.loadAll();
    } catch (_) {
      errors.add('registros diarios');
    }
    _loadError = errors.isEmpty
        ? null
        : 'No se pudieron cargar: ${errors.join(', ')}.';
    // Nombre pedido al registrarse, o nombre que antes solo estaba en el
    // dispositivo: se lleva al perfil (sincronizado) si aún no tiene uno.
    final pendingName = (initialDisplayName ?? _settings.displayName)?.trim();
    if (errors.isEmpty && _profile.displayName == null && pendingName != null && pendingName.isNotEmpty) {
      try {
        await profileRepository.saveProfile(_profile.copyWith(displayName: pendingName));
        _profile = _profile.copyWith(displayName: pendingName);
      } catch (error) {
        debugPrint('No se pudo guardar el nombre en el perfil: $error');
      }
    }
    if (errors.isEmpty) {
      await _refreshRoutines();
      await _backfillMemory();
      await _applyRetention();
      // Los logros ya cumplidos al abrir se fechan hoy, sin celebrarlos.
      await _checkAchievements(celebrate: false);
    }
    notifyListeners();
    final sync = this.sync;
    if (sync != null && !_syncStarted) {
      _syncStarted = true;
      _expectsDownload = !isNewAccount && (justSignedIn || !_profile.hasCompletedOnboarding);
      sync.onRemoteChanges = reloadFromRepositories;
      sync.addListener(_syncChanged);
      unawaited(_startSync(sync));
    }
  }

  /// Suma a la memoria, una sola vez, las tareas cerradas que aún no lo están
  /// (datos anteriores a esta versión).
  Future<void> _backfillMemory() async {
    final result = CategoryMemory.backfill(
      _profile.history,
      _tasks,
      graceMinutes: _profile.graceMinutes,
    );
    if (result.recorded.isEmpty) return;
    try {
      for (final task in result.recorded) {
        await taskRepository.updateTask(task);
      }
      _tasks = await taskRepository.loadTasks();
      await _saveHistory(result.history);
    } catch (error) {
      debugPrint('No se pudo actualizar la memoria: $error');
    }
  }

  /// Borra una vez al día los registros que superaron el período de conservación,
  /// en local y en Firebase. La memoria agregada y la racha no se pierden.
  Future<void> _applyRetention() async {
    final today = DailyLog.keyFor(now);
    if (_settings.lastRetentionOn == today) return;
    final expired = retention.expired(_tasks, now);
    if (expired.isNotEmpty) {
      try {
        final history = _profile.history;
        await _saveHistory(history.copyWith(
          archivedActiveDays: retention.archivedDays(history.archivedActiveDays, expired),
          archivedCompleted: history.archivedCompleted + expired.where((task) => task.isCompleted).length,
        ));
        for (final task in expired) {
          await taskRepository.deleteTask(task.id!);
        }
        final removed = expired.map((task) => task.id).toSet();
        _tasks = _tasks.where((task) => !removed.contains(task.id)).toList();
      } catch (error) {
        debugPrint('No se pudo aplicar la retención: $error');
        return;
      }
    }
    _settings = _settings.copyWith(lastRetentionOn: today);
    await _saveSettingsQuietly();
  }

  Future<void> _saveHistory(UserProfileHistory history) async {
    final updated = _profile.copyWith(history: history);
    await profileRepository.saveProfile(updated);
    _profile = updated;
  }

  bool _syncStarted = false;
  bool _firstSyncDone = false;
  bool _firstSyncSucceeded = false;

  /// Espera la primera sincronización para saber si la cuenta ya tenía perfil. Si
  /// tarda demasiado se sigue adelante: la descarga terminará por su cuenta.
  Future<void> _startSync(SyncService sync) async {
    try {
      await sync.start().timeout(const Duration(seconds: 30));
    } catch (error) {
      debugPrint('La primera sincronización no terminó: $error');
      _downloadFailed = true;
    }
    if (_disposed) return;
    await reloadFromRepositories();
    if (_disposed) return;
    _firstSyncDone = true;
    if (sync.state.phase == SyncPhase.synced) _markFirstSync();
    notifyListeners();
  }

  /// Hay que esperar a que llegue lo de la cuenta: acaba de entrar o este
  /// teléfono todavía no tiene su información.
  bool _expectsDownload = false;

  /// No pudo traerla (sin conexión, por ejemplo).
  bool _downloadFailed = false;

  /// La información de la cuenta está llegando.
  bool get loadingAccountData => isLoaded && _expectsDownload && !_firstSyncSucceeded && !_downloadFailed;

  /// Este teléfono no tiene nada de la cuenta y no se pudo traer.
  bool get accountDataUnavailable => isLoaded && _expectsDownload && !_firstSyncSucceeded && _downloadFailed && !_profile.hasCompletedOnboarding;

  /// Acaba de llegar: se dice un momento.
  bool get accountDataLoaded => _accountDataLoaded;
  bool _accountDataLoaded = false;

  void dismissAccountDataLoaded() {
    if (!_accountDataLoaded) return;
    _accountDataLoaded = false;
    notifyListeners();
  }

  void _markFirstSync() {
    if (_firstSyncSucceeded) return;
    _firstSyncSucceeded = true;
    _firstSyncDone = true;
    _accountDataLoaded = _expectsDownload && _profile.hasCompletedOnboarding;
  }

  void _syncChanged() {
    final phase = sync?.state.phase;
    if (phase == SyncPhase.offline || phase == SyncPhase.error) _downloadFailed = true;
    // Terminó más tarde de lo esperado (o al volver la conexión).
    if (phase == SyncPhase.synced && _firstSyncDone && !_firstSyncSucceeded) {
      unawaited(reloadFromRepositories().then((_) {
        if (_disposed) return;
        _markFirstSync();
        notifyListeners();
      }));
    }
    notifyListeners();
  }

  SyncState? get syncState => sync?.state;

  /// Tras una descarga remota se releen los repositorios locales, que ya
  /// contienen la versión fusionada.
  Future<void> reloadFromRepositories() async {
    try {
      _tasks = await taskRepository.loadTasks();
      _profile = await profileRepository.loadProfile() ?? _profile;
      _dailyLogs = await dailyLogRepository.loadAll();
      if (_disposed) return;
      await _refreshRoutines();
      notifyListeners();
    } catch (error) {
      debugPrint('No se pudieron recargar los datos sincronizados: $error');
    }
  }

  bool _disposed = false;

  /// Refresca la interfaz al cambiar de minuto, para que lo «próximo», lo
  /// pasado y los avisos sigan la hora aunque nadie toque la pantalla.
  Timer? _minuteTimer;

  void _scheduleMinuteTick() {
    _minuteTimer?.cancel();
    if (_disposed) return;
    final current = clock();
    final wait = Duration(seconds: 60 - current.second, milliseconds: -current.millisecond);
    _minuteTimer = Timer(wait <= Duration.zero ? const Duration(minutes: 1) : wait, () {
      if (_disposed) return;
      // Un día nuevo: se preparan las repeticiones que siguen.
      if (isLoaded && _routinesDay != null && _routinesDay != DailyLog.keyFor(now)) unawaited(_refreshRoutines().then((_) => _disposed ? null : notifyListeners()));
      notifyListeners();
      _scheduleMinuteTick();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _minuteTimer?.cancel();
    unlockedAchievement.dispose();
    leafSay.dispose();
    lastSpend.dispose();
    sync?.removeListener(_syncChanged);
    sync?.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Estado derivado
  // ---------------------------------------------------------------------------

  DateTime get now => clock();

  bool _isSameDay(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  /// Tareas agendadas hoy. Las tareas sin fecha se listan aparte
  /// ([unscheduledTasks]) y no cuentan en el progreso del día, igual que las
  /// no realizadas o canceladas.
  List<Task> get todayTasks {
    final today = now;
    return _sorted(_tasks.where(
      (task) => _isSameDay(task.scheduledDate, today) && task.resolution == null && !task.isNote,
    ));
  }

  List<Task> get pendingToday =>
      todayTasks.where((task) => task.isActive).toList();

  List<Task> get completedToday =>
      todayTasks.where((task) => task.isCompleted).toList();

  double get todayProgress {
    final total = todayTasks.length;
    return total == 0 ? 0 : completedToday.length / total;
  }

  StreakSummary get streak => streakCalculator.summarize(
    _tasks,
    now,
    archivedDays: _profile.history.archivedActiveDays,
    archivedCompleted: _profile.history.archivedCompleted,
  );

  List<Achievement> get achievements => streakCalculator.achievements(
    _tasks,
    now,
    archivedDays: _profile.history.archivedActiveDays,
    archivedCompleted: _profile.history.archivedCompleted,
    adviceFollowed: _settings.adviceFollowed,
    indicators: ProfileIndicators.compute(tasks: _tasks, profile: _profile, now: now),
  );

  List<Task> tasksOn(DateTime day) => _sorted(_tasks.where(
    (task) => _isSameDay(task.scheduledDate, day) && task.resolution == null && !task.isNote,
  ));

  List<Task> get unscheduledTasks => _sorted(
    _tasks.where((task) => task.scheduledDate == null && task.isActive),
  );

  // ---------------------------------------------------------------------------
  // Rutinas: tareas y eventos que se repiten
  // ---------------------------------------------------------------------------

  List<Routine> get routines => _profile.routines;

  Routine? routineById(String? id) => id == null ? null : _profile.routines.where((routine) => routine.id == id).firstOrNull;

  RoutineClashes routineClashes({List<Routine>? routines}) => RoutineClashes(routines: routines ?? _profile.routines, tasks: _tasks, now: now);

  /// En las listas, de cada rutina se ve lo atrasado, lo de hoy y la siguiente:
  /// las demás repeticiones están en la Agenda.
  bool inLists(Task task) {
    if (task.routineId == null || !task.isActive || task.scheduledDate == null) return true;
    final today = DateTime(now.year, now.month, now.day);
    if (!task.scheduledDate!.isAfter(today)) return true;
    for (final other in _tasks) {
      if (other.routineId != task.routineId || !other.isActive || other.scheduledDate == null || !other.scheduledDate!.isAfter(today)) continue;
      if (other.scheduledDate!.isBefore(task.scheduledDate!)) return false;
    }
    return true;
  }

  /// Las rutinas de antes pasan a ser eventos que se repiten. El identificador
  /// sale de su nombre y su hora: en dos teléfonos da la misma.
  List<Routine> _fromOldRoutines() {
    final categories = activeCategories;
    final category = categories.contains(Task.routineCategory) ? Task.routineCategory : (categories.isEmpty ? Task.routineCategory : categories.last);
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (final old in _profile.fixedRoutines)
        Routine(
          id: 'fija-${old.name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9áéíóúñü]+'), '-')}-${old.timeRange.startMinuteOfDay}',
          template: Task(
            id: null,
            title: old.name,
            type: TaskType.event,
            category: category,
            importance: 2,
            satisfaction: 3,
            mood: Mood.neutral,
            scheduledDate: today,
            scheduledHour: old.timeRange.startMinuteOfDay ~/ 60,
            scheduledMinute: old.timeRange.startMinuteOfDay % 60,
            durationMinutes: old.timeRange.endMinuteOfDay - old.timeRange.startMinuteOfDay,
            schedulingFlexibility: TaskSchedulingFlexibility.fixed,
          ),
          rule: RoutineRule(weekdays: [for (final day in old.timeRange.weekdays) day.index + 1]),
          from: today,
        ),
    ];
  }

  String? _routinesDay;

  /// Convierte las rutinas antiguas y prepara las repeticiones que faltan.
  Future<void> _refreshRoutines() async {
    if (_disposed || !_profileLoaded || !_tasksLoaded || needsOnboarding) return;
    try {
      if (_profile.fixedRoutines.isNotEmpty) {
        final known = {for (final routine in _profile.routines) routine.id};
        final updated = _profile.copyWith(fixedRoutines: const [], routines: [..._profile.routines, for (final routine in _fromOldRoutines()) if (!known.contains(routine.id)) routine]);
        await profileRepository.saveProfile(updated);
        _profile = updated;
      }
      _routinesDay = DailyLog.keyFor(now);
      if (_profile.routines.isEmpty) return;
      final today = DateTime(now.year, now.month, now.day);
      final added = await taskRepository.addAll([for (final routine in _profile.routines) for (final day in routine.daysFrom(today)) routine.taskOn(day)]);
      if (added > 0) _tasks = await taskRepository.loadTasks();
    } catch (error) {
      debugPrint('No se pudieron preparar las rutinas: $error');
    }
  }

  /// Guarda una rutina. Lo pasado no cambia; de hoy en adelante, las
  /// repeticiones que nadie ha tocado toman los datos nuevos.
  Future<ActionResult> saveRoutine(Routine routine) async {
    final invalid = routine.template.validateForPlanning();
    if (invalid != null) return ActionResult.error(invalid);
    if (routine.rule.isEmpty) return const ActionResult.error('Elige qué días se repite.');
    if (routine.template.category == null) return const ActionResult.error('Elige una categoría.');
    try {
      final exists = routineById(routine.id) != null;
      final updated = _profile.copyWith(routines: exists ? [for (final r in _profile.routines) r.id == routine.id ? routine : r] : [..._profile.routines, routine]);
      await profileRepository.saveProfile(updated);
      _profile = updated;
      if (exists) {
        for (final task in _upcomingOf(routine.id)) {
          final day = task.scheduledDate!;
          if (routine.occursOn(day)) {
            await taskRepository.updateTask(routine.taskOn(day).copyWith(createdAt: task.createdAt));
          } else {
            await taskRepository.deleteTask(task.id!);
          }
        }
      }
      final today = DateTime(now.year, now.month, now.day);
      await taskRepository.addAll([for (final day in routine.daysFrom(today)) routine.taskOn(day)], revive: exists);
      _tasks = await taskRepository.loadTasks();
      notifyListeners();
      return const ActionResult('Rutina guardada.');
    } catch (_) {
      return const ActionResult.error('No se pudo guardar la rutina.');
    }
  }

  /// De hoy en adelante, abiertas y en su sitio.
  List<Task> _upcomingOf(String id) {
    final today = DateTime(now.year, now.month, now.day);
    return [for (final task in _tasks) if (task.routineId == id && task.isActive && task.rescheduleCount == 0 && task.scheduledDate != null && !task.scheduledDate!.isBefore(today)) task];
  }

  /// Quita la rutina y sus repeticiones de hoy en adelante; lo pasado queda.
  Future<ActionResult> deleteRoutine(String id) async {
    try {
      for (final task in _upcomingOf(id)) {
        await taskRepository.deleteTask(task.id!);
      }
      final updated = _profile.copyWith(routines: [for (final routine in _profile.routines) if (routine.id != id) routine]);
      await profileRepository.saveProfile(updated);
      _profile = updated;
      _tasks = await taskRepository.loadTasks();
      notifyListeners();
      return const ActionResult('Rutina eliminada.');
    } catch (_) {
      return const ActionResult.error('No se pudo eliminar la rutina.');
    }
  }

  /// Quita una sola repetición: ese día no se hace.
  Future<ActionResult> skipRoutineDay(String id, DateTime day) async {
    final routine = routineById(id);
    if (routine == null) return const ActionResult.error('Esa rutina ya no existe.');
    try {
      final updated = _profile.copyWith(routines: [for (final r in _profile.routines) r.id == id ? r.copyWith(skipped: {...r.skipped, Routine.dayKey(day)}) : r]);
      await profileRepository.saveProfile(updated);
      _profile = updated;
      await taskRepository.deleteTask(routine.taskId(day));
      _tasks = await taskRepository.loadTasks();
      notifyListeners();
      return const ActionResult('Ese día no se hace.');
    } catch (_) {
      return const ActionResult.error('No se pudo quitar ese día.');
    }
  }

  /// LIS3 · Notas: las cosas sin fecha ni hora. Reúne las notas y las tareas o
  /// eventos sin día («Sin fecha» ya no es una lista aparte).
  List<Task> get notes => _sorted(_tasks.where((task) => !task.isClosed && (task.isNote || (task.scheduledDate == null && task.isActive))));

  /// Minutos libres que quedan hoy, despierto, fuera de lo ocupado y las
  /// rutinas (para «Hoy te quedan 3 h libres»).
  int get freeMinutesToday {
    final today = DateTime(now.year, now.month, now.day);
    final busy = [
      for (final task in _tasks)
        if (task.isActive && !task.isNote && !task.allDay && task.scheduledStart != null && task.hasKnownDuration && _isSameDay(task.scheduledDate, today)) (task.scheduledStart!, task.scheduledEnd!),
    ];
    var free = 0;
    for (final window in placementAdvisor.dayParts(today, _profile, now)) {
      for (var t = window.start; t.isBefore(window.end); t = t.add(const Duration(minutes: 15))) {
        if (!busy.any((b) => !t.isBefore(b.$1) && t.isBefore(b.$2))) free += 15;
      }
    }
    return free;
  }

  Task? taskById(String? id) {
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  static List<Task> _sorted(Iterable<Task> tasks) {
    final list = tasks.toList();
    list.sort((a, b) {
      final aStart = a.scheduledStart;
      final bStart = b.scheduledStart;
      if (aStart == null && bStart == null) {
        return (b.importance ?? 0).compareTo(a.importance ?? 0);
      }
      if (aStart == null) return 1;
      if (bStart == null) return -1;
      return aStart.compareTo(bStart);
    });
    return list;
  }

  // ---------------------------------------------------------------------------
  // Tareas
  // ---------------------------------------------------------------------------

  Future<ActionResult> addTask(Task draft) async {
    final invalid = draft.validate();
    if (invalid != null) return ActionResult.error(invalid);
    try {
      final task = await taskRepository.addTask(draft);
      _tasks = [..._tasks, task];
      notifyListeners();
      return ActionResult(
        task.type == TaskType.event ? 'Evento guardado.' : 'Tarea guardada.',
      );
    } catch (_) {
      return const ActionResult.error('No se pudo guardar la tarea.');
    }
  }

  Future<ActionResult> updateTask(
    Task task, {
    String message = 'Cambios guardados.',
  }) async {
    final invalid = task.validate();
    if (invalid != null) return ActionResult.error(invalid);
    try {
      await taskRepository.updateTask(task);
      final saved = (await taskRepository.loadTasks()).firstWhere(
        (candidate) => candidate.id == task.id,
        orElse: () => task,
      );
      _tasks = [
        for (final existing in _tasks)
          existing.id == task.id ? saved : existing,
      ];
      notifyListeners();
      return ActionResult(message);
    } catch (_) {
      return const ActionResult.error('No se pudo actualizar la tarea.');
    }
  }

  Future<ActionResult> deleteTask(Task task) async {
    final id = task.id;
    if (id == null) return const ActionResult.error('Tarea sin identificador.');
    try {
      await taskRepository.deleteTask(id);
      _tasks = _tasks.where((existing) => existing.id != id).toList();
      // Se recuerda lo eliminado para que el Perfil pueda justificar sus cifras.
      if (!task.isNote) {
        try {
          await _saveHistory(_profile.history.copyWith(
            deletedLog: UserProfileHistory.append(
              _profile.history.deletedLog,
              ActivityRecord(
                title: task.title,
                category: task.category,
                at: now,
                scheduledAt: task.scheduledStart ?? task.scheduledDate,
                isEvent: task.isEvent,
              ),
            ),
          ));
        } catch (error) {
          debugPrint('No se pudo registrar la eliminación: $error');
        }
      }
      notifyListeners();
      return const ActionResult('Tarea eliminada.');
    } catch (_) {
      return const ActionResult.error('No se pudo eliminar la tarea.');
    }
  }

  // ---------------------------------------------------------------------------
  // Recomendaciones (pieza 6)
  // ---------------------------------------------------------------------------


  /// Revisa lo pedido contra la agenda, la carga, la energía y la memoria.
  PlanDecision planDecisionFor(Task draft) => planAdvisor.evaluate(
    draft: draft,
    agenda: _tasks,
    profile: _profile,
    now: now,
    energyState: energyState,
  );

  /// Último gasto de energía al completar: el encabezado lo anima.
  final ValueNotifier<EnergySpend?> lastSpend = ValueNotifier(null);
  int _spendCount = 0;

  /// Lo que dice la hoja del Home en un globo (saludo, felicitación, aviso).
  final ValueNotifier<LeafSay?> leafSay = ValueNotifier(null);
  int _sayCount = 0;

  void say(String text, {SayTone tone = SayTone.happy, bool pinned = false}) =>
      leafSay.value = LeafSay(text, tone, ++_sayCount, pinned: pinned);

  /// Lo que MoodyDo propondría para una actividad ubicada a mano, si es
  /// claramente mejor.
  ///
  /// AV4: con la nota por pilares, un lugar ese día al menos 1 punto mejor.
  PlanOption? betterSlotFor(Task task) {
    // Una rutina ya tiene su hora: se cambia en la rutina.
    if (task.routineId != null || _settings.keptTimes.contains(_keptKey(task))) return null;
    final current = task.scheduledStart;
    final place = placementAdvisor.betterPlace(
      task: task,
      agenda: _tasks,
      profile: _profile,
      now: now,
      energyState: energyState,
      todayStart: morningEnergy,
      todaySpent: spentToday,
    );
    if (place == null || current == null) return null;
    final mine = placementAdvisor.checkTime(task: task, start: current, agenda: _tasks, profile: _profile, now: now, energyState: energyState, todayStart: morningEnergy, todaySpent: spentToday).pillars;
    final minutes = PillarRules.minutesOf(task);
    return PlanOption(
      kind: PlanOptionKind.recommended,
      label: '',
      reason: mine == null ? '' : 'tiene ${place.pillars.label} frente a ${mine.label}',
      slot: AvailableSlot(start: place.gap.start, end: place.gap.start.add(Duration(minutes: minutes))),
    );
  }

  static String _keptKey(Task task) => '${task.id}@${task.scheduledStart?.toIso8601String()}';

  /// La persona mantuvo su hora sabiendo que había otra mejor: no se le insiste
  /// con esa hora (si la mueve, sí).
  Future<void> keepOwnTime(Task task) async {
    if (task.id == null || task.scheduledStart == null) return;
    final kept = [..._settings.keptTimes.where((key) => key != _keptKey(task)), _keptKey(task)];
    _settings = _settings.copyWith(keptTimes: kept.length > 60 ? kept.sublist(kept.length - 60) : kept);
    notifyListeners();
    await _saveSettingsQuietly();
  }

  /// Registra algo de un día que ya pasó: hecho (con cómo fue) o no hecho. No
  /// gasta la energía de hoy ni cuenta como reprogramación.
  Future<PlanOutcome> registerPast(Task draft, {required bool done, TaskEnergyFeedback? feedback, int? minutes, int? satisfaction}) async {
    final day = draft.scheduledDate;
    if (day == null) return const PlanOutcome.error('Falta el día.');
    final before = _tasks.map((task) => task.id).toSet();
    final existing = taskById(draft.id);
    final placed = draft.copyWith(isNote: false, generatedByAlgorithm: false, clearAiReason: true);
    final saved = existing == null ? await addTask(placed) : await updateTask(placed);
    if (!saved.ok) return PlanOutcome.error(saved.message);
    final task = existing == null ? _tasks.firstWhere((t) => !before.contains(t.id)) : taskById(existing.id)!;
    if (!done) {
      final result = await resolveOverdue(task, OverdueAnswer.notDone);
      return result.ok ? PlanOutcome('Anotada.', task: taskById(task.id)) : PlanOutcome.error(result.message);
    }
    final start = task.scheduledStart;
    final at = start == null || task.allDay ? DateTime(day.year, day.month, day.day, 12) : start.add(Duration(minutes: minutes ?? task.durationMinutes ?? 0));
    final result = await recordAttempt(
      task,
      feedback: feedback ?? TaskEnergyFeedback.normal,
      actualDurationMinutes: minutes,
      actualSatisfaction: satisfaction,
      doneAt: at,
      past: true,
    );
    return result.ok ? PlanOutcome('Registrada.', task: taskById(task.id)) : PlanOutcome.error(result.message);
  }

  /// EN1: con poca energía, qué hacer hoy y qué mover, con la nota por pilares.
  List<EnergyDecision> lowEnergyDecisions() => placementAdvisor.lowEnergyPlan(
    pending: pendingToday.where((task) => !task.isCompleted).toList(),
    agenda: _tasks,
    profile: _profile,
    now: now,
    energyState: energyState,
    todayStart: morningEnergy,
    todaySpent: spentToday,
  );

  /// Opciones alrededor de un día elegido en el calendario.
  PlanDecision planDecisionAround(Task draft, DateTime day) => planAdvisor.evaluateAround(
    draft: draft,
    day: day,
    agenda: _tasks,
    profile: _profile,
    now: now,
    energyState: energyState,
  );

  /// Actividades activas de un día (para los puntos del calendario del panel).
  int dayLoad(DateTime day) => tasksOn(day).where((task) => task.isActive).length;

  /// Aplica la opción elegida por el usuario y los movimientos que autorizó.
  /// Exige los datos de planificación y nunca mueve un compromiso fijo.
  Future<PlanOutcome> applyPlanOption(Task draft, PlanOption option) async {
    final invalid = draft.validateForPlanning();
    if (invalid != null) return PlanOutcome.error(invalid);
    for (final move in option.moves) {
      if (taskById(move.taskId)?.isFixed ?? true) {
        return const PlanOutcome.error('Esa actividad no se puede mover sin tu autorización.');
      }
    }

    final existing = draft.id == null ? null : taskById(draft.id);
    final slot = option.slot;
    final requested = draft.preferredStartAt ?? draft.scheduledStart;
    final byAlgorithm = option.kind != PlanOptionKind.requested && option.kind != PlanOptionKind.dateOnly;
    Task placed;
    if (slot != null) {
      // Una tarea sin duración se guarda a la hora elegida, sin inventarle una.
      final keepsDuration = draft.isEvent || draft.hasKnownDuration;
      placed = draft.withoutSchedule().scheduledAt(slot.start).copyWith(
        durationMinutes: keepsDuration ? slot.availableMinutes : null,
        preferredStartAt: requested,
        generatedByAlgorithm: byAlgorithm,
        aiReason: option.reason,
      );
    } else {
      placed = draft.withoutSchedule().copyWith(
        scheduledDate: option.date,
        generatedByAlgorithm: false,
        clearAiReason: true,
      );
    }
    final oldStart = existing?.scheduledStart;
    final oldEnd = existing?.scheduledEnd;
    final moved = existing != null && _scheduleChanged(existing, placed);
    if (moved) placed = _countScheduleChange(existing, placed);
    // El primer horario se recuerda para mostrar luego lo reprogramado.
    final original = existing?.originalScheduledStart ?? oldStart ?? placed.scheduledStart;
    if (original != null) placed = placed.copyWith(originalScheduledStart: original);

    final before = _tasks.map((task) => task.id).toSet();
    final saved = existing != null
        ? await updateTask(placed, message: 'Listo, quedó programada.')
        : await addTask(placed);
    if (!saved.ok) return PlanOutcome.error(saved.message);

    var moves = 0;
    for (final move in option.moves) {
      final task = taskById(move.taskId);
      if (task == null) continue;
      final result = await updateTask(
        task.withoutSchedule().scheduledAt(move.newSlot.start).copyWith(
          generatedByAlgorithm: true,
          aiReason: move.reason,
          rescheduleCount: task.rescheduleCount + 1,
        ),
      );
      if (!result.ok) {
        return PlanOutcome.error(
          'Se guardó, pero solo se movieron $moves de ${option.moves.length}. Revisa tu conexión.',
        );
      }
      moves++;
    }

    var history = _profile.history;
    if (moved && !_wasMissed(existing)) {
      history = CategoryMemory.recordReschedule(history, draft.category);
    }
    if (byAlgorithm) {
      history = CategoryMemory.recordSuggestion(history, draft.category, accepted: true);
    }
    if (option.outsideHours != null && slot != null) {
      history = history.copyWith(
        outOfHoursLog: UserProfileHistory.append(
          history.outOfHoursLog,
          ActivityRecord(
            title: draft.title,
            category: draft.category,
            at: now,
            scheduledAt: slot.start,
            isEvent: draft.isEvent,
            reason: option.outsideHours,
          ),
        ),
      );
    }
    if (!identical(history, _profile.history)) {
      try {
        await _saveHistory(history);
      } catch (error) {
        debugPrint('No se pudo guardar la memoria: $error');
      }
    }
    _celebration++;
    notifyListeners();

    await _checkAchievements();
    final task = existing != null
        ? taskById(existing.id)!
        : _tasks.firstWhere((task) => !before.contains(task.id));
    FreedSlotOffer? freed;
    if (moved && oldStart != null && oldEnd != null) {
      freed = placementAdvisor.freedSlotOffer(
        freed: AvailableSlot(start: oldStart, end: oldEnd),
        // La actividad que el usuario acaba de mover no vuelve a su sitio.
        agenda: _tasks.where((other) => other.id != existing.id),
        profile: _profile,
        now: now,
        energyState: energyState,
        todayStart: morningEnergy,
        todaySpent: spentToday,
      );
    }
    return PlanOutcome(saved.message, task: task, freed: freed);
  }

  /// El usuario descartó las recomendaciones: la memoria lo registra.
  Future<void> recordPlanRejected(Task draft) async {
    final history = CategoryMemory.recordSuggestion(
      _profile.history,
      draft.category,
      accepted: false,
    );
    if (identical(history, _profile.history)) return;
    try {
      await _saveHistory(history);
    } catch (error) {
      debugPrint('No se pudo guardar la memoria: $error');
    }
  }

  /// Guarda una anotación: sin categoría ni horario, fuera del algoritmo.
  Future<ActionResult> addNote(String title, {String? description, String? category}) async {
    final result = await addTask(Task(
      id: null,
      title: title,
      description: description,
      category: category,
      isNote: true,
      schedulingFlexibility: TaskSchedulingFlexibility.reprogrammable,
    ));
    return result.ok ? const ActionResult('Anotación guardada.') : result;
  }

  bool _scheduleChanged(Task before, Task after) =>
      before.scheduledDate != null &&
      (before.scheduledStart != after.scheduledStart || before.scheduledDate != after.scheduledDate);

  /// No realizada confirmada, o ya pasó su horario o límite.
  bool _wasMissed(Task task) =>
      task.resolution == TaskResolution.notDone ||
      task.isPastDueAt(now);

  /// Antes de incumplirse es reprogramar; después, reagendar. Reagendar reabre
  /// la tarea y la deja lista para sumar su nuevo resultado.
  Task _countScheduleChange(Task before, Task after) => _wasMissed(before)
      ? after.copyWith(
          reagendaCount: before.reagendaCount + 1,
          clearResolution: true,
          statsRecorded: false,
        )
      : after.copyWith(rescheduleCount: before.rescheduleCount + 1);

  /// Guarda preferencias de planificación. El historial no se borra y la memoria
  /// registra que cambiaron.
  Future<ActionResult> savePlanningPreferences(UserProfile updated) => saveProfile(
    updated.copyWith(
      history: updated.history.copyWith(preferenceChanges: updated.history.preferenceChanges + 1),
    ),
    message: 'Guardado. Las próximas recomendaciones lo tendrán en cuenta.',
  );

  /// Renombra una categoría en sus tareas, su memoria y el perfil.
  Future<ActionResult> renameCategory(String from, String to) async {
    final name = to.trim();
    if (name.isEmpty) return const ActionResult.error('Escribe un nombre.');
    final key = from.trim().toLowerCase();
    final taken = _profile.categories.any(
      (category) => category.name.trim().toLowerCase() == name.toLowerCase() && category.name != from,
    );
    if (taken) return const ActionResult.error('Ya tienes una categoría con ese nombre.');
    try {
      for (final task in _tasks.where((task) => task.category?.trim().toLowerCase() == key).toList()) {
        await taskRepository.updateTask(task.copyWith(category: name));
      }
      _tasks = await taskRepository.loadTasks();
      final history = _profile.history;
      final updated = _profile.copyWith(
        categories: [
          for (final category in _profile.categories)
            category.name == from ? category.copyWith(name: name) : category,
        ],
        routines: [
          for (final routine in _profile.routines)
            routine.template.category?.trim().toLowerCase() == key ? routine.copyWith(template: routine.template.copyWith(category: name)) : routine,
        ],
        history: history.copyWith(
          categoryStats: [
            for (final stats in history.categoryStats)
              stats.category.trim().toLowerCase() == key ? stats.copyWith(category: name) : stats,
          ],
        ),
      );
      await profileRepository.saveProfile(updated);
      _profile = updated;
      notifyListeners();
      return const ActionResult('Categoría renombrada.');
    } catch (_) {
      return const ActionResult.error('No se pudo renombrar la categoría.');
    }
  }

  /// Respuesta a "¿Llegaste a realizarla?" para una actividad vencida. Solo este
  /// paso cambia su estado; el vencimiento por sí solo no lo hace.
  Future<ActionResult> resolveOverdue(
    Task task,
    OverdueAnswer answer, {
    DateTime? finishedAt,
  }) async {
    final at = now;
    final Task updated;
    final String message;
    switch (answer) {
      case OverdueAnswer.done:
        final estimated = finishedAt ?? task.scheduledEnd ?? task.deadline ?? at;
        updated = task.copyWith(
          isCompleted: true,
          completedAt: estimated.isAfter(at) ? at : estimated,
          confirmedAt: at,
          lastAttemptOutcome: TaskAttemptOutcome.completed,
          statsRecorded: true,
        );
        message = 'Anotado como hecha.';
      case OverdueAnswer.notDone:
        updated = task.copyWith(
          resolution: TaskResolution.notDone,
          resolvedAt: at,
          statsRecorded: true,
        );
        message = 'Anotado. Puedes volver a ubicarla cuando quieras.';
      case OverdueAnswer.cancelled:
        updated = task.copyWith(
          resolution: TaskResolution.cancelled,
          resolvedAt: at,
          statsRecorded: true,
        );
        message = 'Cancelada.';
    }
    final saved = await updateTask(updated, message: message);
    if (!saved.ok) return saved;
    try {
      await _saveHistory(CategoryMemory.recordOutcome(
        _profile.history,
        updated,
        graceMinutes: _profile.graceMinutes,
      ));
    } catch (error) {
      debugPrint('No se pudo guardar la memoria: $error');
    }
    if (answer == OverdueAnswer.done) _celebration++;
    if (answer == OverdueAnswer.done) await _checkAchievements();
    notifyListeners();
    return saved;
  }

  /// Vencida con margen de cortesía: al completarla se pregunta qué pasó.
  bool isPastDue(Task task) => task.isPastDueAt(now);

  /// Nombres de las categorías que se pueden elegir. Un perfil anterior a las
  /// categorías usa las iniciales hasta que responda las preguntas nuevas.
  List<String> get activeCategories {
    final active = _profile.categories.where((category) => !category.archived);
    return active.isEmpty
        ? CategoryRules.defaultNames
        : active.map((category) => category.name).toList();
  }

  /// Calcula hasta tres alternativas. La programación manual del borrador se
  /// convierte en "hora deseada" para evaluarla como propuesta del usuario.
  ///
  /// Requiere una duración conocida: sin ella no se puede comprobar que un
  /// espacio sea suficiente, y la interfaz debe pedir una estimación antes.
  List<ScheduleRecommendation> recommendationsFor(Task draft) {
    if (!draft.hasKnownDuration) return const [];
    final proposal = draft.preferredStartAt ?? draft.scheduledStart;
    final candidate = draft.withoutSchedule().copyWith(
      preferredStartAt: proposal,
    );
    return recommendationEngine.recommend(
      task: candidate,
      profile: _profile,
      agenda: _tasks.where((task) => task.id != draft.id),
      now: now,
      energyState: energyState,
    );
  }

  Future<ActionResult> scheduleWithRecommendation(
    Task draft,
    ScheduleRecommendation selected,
  ) async {
    if (!selected.isSelectable) {
      return const ActionResult.error('Esa opción no es viable.');
    }
    final existing = draft.id == null ? null : taskById(draft.id);
    final base = draft.withoutSchedule().scheduledAt(selected.slot.start);
    final moved = existing != null && _scheduleChanged(existing, base);
    final scheduled = (moved ? _countScheduleChange(existing, base) : base)
        .copyWith(
          durationMinutes: selected.slot.availableMinutes,
          preferredStartAt: selected.originalUserProposal?.start,
          generatedByAlgorithm: !selected.isUserProposal ||
              selected.userProposalAdjusted,
          aiReason: selected.explanation,
        );
    if (existing != null) {
      final result = await updateTask(scheduled, message: 'Horario actualizado.');
      if (result.ok && moved && !_wasMissed(existing)) {
        try {
          await _saveHistory(CategoryMemory.recordReschedule(_profile.history, draft.category));
        } catch (error) {
          debugPrint('No se pudo guardar la memoria: $error');
        }
      }
      return result;
    }
    final result = await addTask(scheduled);
    return result.ok
        ? const ActionResult('Horario seleccionado y tarea guardada.')
        : result;
  }

  // ---------------------------------------------------------------------------
  // Retroalimentación y replanificación (pieza 7)
  // ---------------------------------------------------------------------------

  /// Marca la tarea como completada de inmediato, antes de preguntar cómo se
  /// siente. Lo suma a la memoria [recordAttempt] o, si la app se cierra antes,
  /// la siguiente carga.
  Future<ActionResult> markDone(Task task) async {
    final result = await updateTask(
      task.copyWith(isCompleted: true, completedAt: now, confirmedAt: now, statsRecorded: false),
      message: 'Completada.',
    );
    if (result.ok) {
      _celebration++;
      notifyListeners();
    }
    return result;
  }

  Future<AttemptResult> recordAttempt(
    Task task, {
    required TaskEnergyFeedback feedback,
    int? actualDurationMinutes,
    int? actualSatisfaction,
    TaskAttemptOutcome outcome = TaskAttemptOutcome.completed,
    DateTime? doneAt,
    bool past = false,
  }) async {
    // Una tarea sin hora dice a qué hora se hizo, más o menos.
    final at = doneAt != null && !doneAt.isAfter(now) ? doneAt : now;
    final completed = outcome == TaskAttemptOutcome.completed;
    // El gasto solo se sabe al terminar: tipo, duración y carita.
    final energyBeforeValue = displayedEnergy ?? EnergyCurve.morningGreat;
    final spend = completed ? EnergyCurve.spend(task, feedback, actualMinutes: actualDurationMinutes) : 0.0;
    final updated = task.copyWith(
      isCompleted: completed,
      completedAt: completed ? at : null,
      energyFeedback: feedback,
      actualDurationMinutes: actualDurationMinutes,
      actualSatisfaction: actualSatisfaction,
      lastAttemptOutcome: outcome,
      feedbackEventId: ProfileLearning.feedbackKey(task, at),
      energyBeforeTask: completed && !past ? energyBeforeValue : null,
      energyAfterTask: completed && !past ? (energyBeforeValue - spend).clamp(0, 100).toDouble() : null,
      confirmedAt: completed ? at : null,
      statsRecorded: completed ? true : null,
      clearActualDurationMinutes: actualDurationMinutes == null,
      clearActualSatisfaction: actualSatisfaction == null,
    );

    final message = switch (outcome) {
      TaskAttemptOutcome.completed =>
        'Tarea completada. Gracias por compartir cómo te sentiste.',
      TaskAttemptOutcome.postponed => 'Tarea pospuesta.',
      TaskAttemptOutcome.interrupted => 'Tarea marcada como interrumpida.',
    };
    final saved = await updateTask(updated, message: message);
    if (!saved.ok) return AttemptResult.error(saved.message);

    if (completed && !past && spend > 0) lastSpend.value = EnergySpend(spend, ++_spendCount);

    final learning = profileLearning.processFeedback(
      task: updated,
      profile: _profile,
      energyFeedback: feedback,
      actualDurationMinutes: actualDurationMinutes,
      actualSatisfaction: actualSatisfaction,
      outcome: outcome,
      now: at,
    );
    final remembered = completed
        ? learning.profile.copyWith(
            history: CategoryMemory.recordOutcome(
              learning.profile.history,
              updated,
              graceMinutes: _profile.graceMinutes,
            ),
          )
        : learning.profile;
    if (learning.hasChanges || completed) {
      try {
        await profileRepository.saveProfile(remembered);
        _profile = remembered;
      } catch (error) {
        // La tarea ya quedó guardada; solo este aporte al historial se pierde.
        debugPrint('No se pudo guardar el aprendizaje del perfil: $error');
      }
    }

    if (completed) _celebration++;
    if (completed) await _checkAchievements();
    notifyListeners();

    ReplanningProposal? replanning;
    if (!completed && updated.scheduledStart != null) {
      replanning = replanner.replan(
        triggerTask: updated,
        trigger: outcome == TaskAttemptOutcome.postponed
            ? ReplanningTrigger.postponed
            : ReplanningTrigger.interrupted,
        agenda: _tasks,
        profile: _profile,
        now: at,
        energyState: energyState,
      );
    }
    return AttemptResult(message, replanning: replanning);
  }

  /// Propuesta para liberar la franja de [task] si colisiona con otras.
  ReplanningProposal conflictsFor(Task task) => replanner.replan(
    triggerTask: task,
    trigger: ReplanningTrigger.conflict,
    agenda: _tasks,
    profile: _profile,
    now: now,
    energyState: energyState,
  );

  /// Reabrir deshace el resultado en la memoria para no contarlo dos veces.
  Future<ActionResult> reopenTask(Task task) async {
    final result = await updateTask(
      task.copyWith(
      isCompleted: false,
      statsRecorded: false,
      clearResolution: true,
      clearConfirmedAt: true,
      clearCompletedAt: true,
      clearEnergyFeedback: true,
      clearActualDurationMinutes: true,
      clearActualSatisfaction: true,
      clearLastAttemptOutcome: true,
      clearFeedbackEventId: true,
      clearEnergyBeforeTask: true,
      clearEnergyAfterTask: true,
    ),
    message: 'La tarea volvió a pendientes.',
    );
    if (result.ok && task.statsRecorded) {
      try {
        await _saveHistory(CategoryMemory.recordOutcome(
          _profile.history,
          task,
          graceMinutes: _profile.graceMinutes,
          undo: true,
        ));
      } catch (error) {
        debugPrint('No se pudo actualizar la memoria: $error');
      }
    }
    return result;
  }

  /// Aplica una propuesta confirmada por el usuario. Si una escritura falla se
  /// informa cuántos cambios quedaron aplicados; no se pierde ninguna tarea.
  Future<ActionResult> applyReplanning(ReplanningProposal proposal) async {
    if (!proposal.isValid || !proposal.hasChanges) {
      return const ActionResult.error('La propuesta no se puede aplicar.');
    }
    var applied = 0;
    for (final change in proposal.changes) {
      final task = taskById(change.taskId);
      if (task == null) continue;
      final result = await updateTask(
        _countScheduleChange(task, task
            .withoutSchedule()
            .scheduledAt(change.newSlot.start))
            .copyWith(
              generatedByAlgorithm: true,
              aiReason: change.reason,
              clearLastAttemptOutcome: true,
            ),
      );
      if (!result.ok) {
        return ActionResult.error(
          'Se aplicaron $applied de ${proposal.changes.length} cambios; revisa tu conexión e inténtalo de nuevo.',
        );
      }
      applied++;
    }
    _celebration++;
    notifyListeners();
    return ActionResult(
      'Agenda replanificada: $applied tarea${applied == 1 ? '' : 's'} movida${applied == 1 ? '' : 's'}.',
    );
  }

  // ---------------------------------------------------------------------------
  // Cuestionario inicial y registro diario
  // ---------------------------------------------------------------------------

  /// El cuestionario solo aparece si de verdad no hay configuración. Una cuenta
  /// que inicia sesión en un dispositivo nuevo aún no tiene su perfil en local:
  /// primero se descarga, y sin conexión no se le vuelve a preguntar.
  bool get needsOnboarding {
    if (!_profileLoaded || _profile.hasCompletedOnboarding) return false;
    if (sync == null || isNewAccount) return true;
    return _firstSyncDone && _firstSyncSucceeded;
  }

  /// Se espera la primera descarga antes de decidir qué mostrar.
  bool get awaitingAccountData =>
      _profileLoaded && !_profile.hasCompletedOnboarding && sync != null && !isNewAccount && !_firstSyncSucceeded && !_downloadFailed;

  /// Faltan las preguntas añadidas después de crear este perfil. No se fuerza:
  /// Perfil ofrece completarlas.
  bool get canCompletePreferences => _profile.needsPlanningPreferences;

  /// La secuencia final del cuestionario sigue en pantalla aunque el perfil ya
  /// se haya guardado.
  bool get showingOnboardingFinish => _showingOnboardingFinish;
  bool _showingOnboardingFinish = false;

  void beginOnboardingFinish() => _showingOnboardingFinish = true;

  void endOnboardingFinish() {
    _showingOnboardingFinish = false;
    notifyListeners();
  }

  DailyLog? get todayLog {
    final key = DailyLog.keyFor(now);
    for (final log in _dailyLogs) {
      if (log.dateKey == key) return log;
    }
    return null;
  }

  /// Primera apertura del día local sin registro (ni omisión) todavía.
  /// Antes de despertar no se pregunta: ese día todavía no empieza.
  bool get needsDailyCheckIn => isLoaded && !needsOnboarding && todayLog == null && !inSleepTime;

  /// Guarda el perfil del cuestionario. Conserva el historial existente para
  /// que editar las respuestas no borre lo aprendido.
  Future<ActionResult> completeOnboarding(UserProfile answers) async {
    // Al repetirla, las rutinas quitadas o cambiadas se llevan a lo que sigue.
    final kept = {for (final routine in answers.routines) routine.id: routine};
    for (final old in [..._profile.routines]) {
      final next = kept[old.id];
      if (next == null) {
        await deleteRoutine(old.id);
      } else if (next.toJson().toString() != old.toJson().toString()) {
        await saveRoutine(next);
      }
    }
    final profile = answers.copyWith(
      history: _profile.history,
      onboardingCompletedAt: _profile.onboardingCompletedAt ?? now,
    );
    return saveProfile(profile, message: 'Tu perfil está listo.').then((result) async {
      if (result.ok) {
        await _refreshRoutines();
        notifyListeners();
      }
      return result;
    });
  }

  /// Registra la energía (y el ánimo opcional) de hoy. La energía alimenta la
  /// compatibilidad energética de las recomendaciones del día.
  Future<ActionResult> saveDailyCheckIn({required double energy, DailyMood? mood}) async {
    try {
      final existing = todayLog;
      final log = await dailyLogRepository.save(
        (existing ?? DailyLog(dateKey: DailyLog.keyFor(now), updatedAt: now)).copyWith(
          energy: energy,
          mood: mood,
          clearMood: mood == null,
          skipped: false,
        ),
      );
      _replaceLog(log);
      notifyListeners();
      return const ActionResult('Energía de hoy registrada.');
    } catch (_) {
      return const ActionResult.error('No se pudo guardar el registro de hoy.');
    }
  }

  /// Omite el registro de hoy (no se vuelve a preguntar hasta mañana).
  Future<ActionResult> skipDailyCheckIn() async {
    try {
      final log = await dailyLogRepository.save(
        DailyLog(dateKey: DailyLog.keyFor(now), skipped: true, updatedAt: now),
      );
      _replaceLog(log);
      notifyListeners();
      return const ActionResult('Puedes registrar tu energía cuando quieras.');
    } catch (_) {
      return const ActionResult.error('No se pudo guardar.');
    }
  }

  void _replaceLog(DailyLog log) {
    _dailyLogs = [
      ..._dailyLogs.where((existing) => existing.dateKey != log.dateKey),
      log,
    ]..sort((a, b) => a.dateKey.compareTo(b.dateKey));
  }

  // ---------------------------------------------------------------------------
  // Pendientes
  // ---------------------------------------------------------------------------

  // ---------------------------------------------------------------------------
  // Perfil, energía y preferencias
  // ---------------------------------------------------------------------------

  Future<ActionResult> saveProfile(
    UserProfile profile, {
    String message = 'Perfil guardado.',
  }) async {
    try {
      await profileRepository.saveProfile(profile);
      _profile = profile;
      notifyListeners();
      return ActionResult(message);
    } catch (_) {
      return const ActionResult.error('No se pudo guardar el perfil.');
    }
  }

  /// Energía mostrada: la curva del día menos lo gastado y más lo descansado.
  double? get displayedEnergy => energyCurve.at(now, start: morningEnergy, spent: spentToday, restMinutes: todayLog?.restMinutes ?? 0);

  /// Cuánto antes de dormir se ofrece bajar el ritmo.
  static const lowEnergyWindow = Duration(hours: 3);

  /// Con poca energía (baja o muy baja), cerca de la hora de dormir y con
  /// cosas pendientes hoy, la actividad que convendría mover (una vez por día).
  Task? get lowEnergyOffer {
    final energy = displayedEnergy;
    if (!isLoaded || energy == null || energy >= EnergyEstimator.lowEnergy) return null;
    if (_settings.lowEnergyAskedOn == DailyLog.keyFor(now)) return null;
    final (_, bed) = energyCurve.awakeRange;
    final minute = now.hour * 60 + now.minute;
    if (bed - minute > lowEnergyWindow.inMinutes) return null;
    final movable = pendingToday.where((task) => !task.isFixed && !task.isCompleted).toList()
      ..sort((x, y) => (y.importance ?? 2).compareTo(x.importance ?? 2));
    return movable.isEmpty ? null : movable.first;
  }

  /// La oferta de bajar el ritmo ya se hizo hoy.
  Future<void> markLowEnergyOffered() async {
    _settings = _settings.copyWith(lowEnergyAskedOn: DailyLog.keyFor(now));
    notifyListeners();
    await _saveSettingsQuietly();
  }

  /// Con esto o menos, ya fue suficiente por hoy.
  static const exhaustedEnergy = 5.0;

  /// La energía se agotó (solo cuando ya se sabe cómo amaneció).
  bool get exhausted => isLoaded && !needsDailyCheckIn && !inSleepTime && (displayedEnergy ?? 100) <= exhaustedEnergy;

  /// Lo de hoy que aún se puede mover (lo fijo no).
  List<Task> get movableToday => [for (final task in pendingToday) if (!task.isNote && !task.isCompleted && !(task.isEvent && task.isFixed)) task];

  /// Lo que queda por decidir antes de dormir. Después de medianoche lo de
  /// «hoy» es del día que empieza: todavía no está pendiente.
  List<Task> get pendingTonight => _nightKey == DailyLog.keyFor(now) ? movableToday : const [];

  /// La noche de ahora: después de medianoche sigue siendo la del día anterior.
  String get _nightKey {
    final wake = _profile.sleepWindow?.wakeMinute ?? UserProfile.defaultAwakeStart;
    final before = now.hour * 60 + now.minute < wake;
    return DailyLog.keyFor(before ? DateTime(now.year, now.month, now.day - 1) : now);
  }

  /// Dijo que se iba a dormir esta noche.
  bool get goneToSleep => _settings.sleepingOn == _nightKey && (exhausted || inSleepTime || minutesToBed <= lateMinutes);

  static const lateMinutes = 240;

  /// Minutos que faltan para su hora de dormir (negativo: ya pasó).
  int get minutesToBed => energyCurve.awakeRange.$2 - (now.hour * 60 + now.minute);

  /// Está en su horario de sueño (y no ha dicho que ya se despertó).
  bool get inSleepTime => _profileLoaded && !needsOnboarding && _profile.sleepsAt(now) && _settings.awakeOn != DailyLog.keyFor(now);

  Future<void> goToSleep() async {
    _settings = _settings.copyWith(sleepingOn: _nightKey);
    notifyListeners();
    await _saveSettingsQuietly();
  }

  Future<void> wakeUp() async {
    _settings = _settings.copyWith(awakeOn: DailyLog.keyFor(now), sleepingOn: '');
    notifyListeners();
    await _saveSettingsQuietly();
  }

  /// Guarda en la cuenta la apariencia y el formato de hora.
  Future<void> savePreferences(Map<String, String> preferences) async {
    if (!_profileLoaded || mapEquals(_profile.preferences, preferences)) return;
    try {
      final updated = _profile.copyWith(preferences: preferences);
      await profileRepository.saveProfile(updated);
      _profile = updated;
    } catch (error) {
      debugPrint('No se pudieron guardar las preferencias en la cuenta: $error');
    }
  }

  /// Qué decir después de guardar: solo dice que se guardó cuando ya está en la
  /// nube; si no, por qué. El segundo valor es `true` si todavía falta subirlo.
  Future<(String, bool)> confirmSaved({String done = 'Cambios guardados.'}) async {
    final sync = this.sync;
    if (sync == null) return (done, false);
    try {
      if (await sync.flush().timeout(const Duration(seconds: 8))) return (done, false);
    } catch (_) {}
    return (
      sync.state.phase == SyncPhase.offline
          ? 'Sin conexión: se guardó en el teléfono y se subirá cuando vuelva internet.'
          : 'Se guardó en el teléfono, pero todavía no pude subirlo. Lo intento solo.',
      true,
    );
  }

  /// Siguió el consejo de un módulo de Progreso.
  Future<void> recordAdviceFollowed() async {
    if (_settings.adviceFollowed) return;
    _settings = _settings.copyWith(adviceFollowed: true);
    await _saveSettingsQuietly();
    await _checkAchievements();
    notifyListeners();
  }

  /// Después de un descanso, otro tiene sentido cuando ya gastó esta energía o
  /// pasó este tiempo.
  static const restAgainEnergy = 15.0;
  static const restAgainAfter = Duration(hours: 3);

  /// Cerca de dormir, un descanso corto: lo demás es dormir.
  static const restNearBed = 60;

  /// Por qué todavía no se puede registrar otro descanso; `null` si se puede.
  String? get restBlocked {
    if (inSleepTime) return 'Es tu hora de dormir: acuéstate y mañana seguimos.';
    final at = DateTime.tryParse(_settings.restedAt ?? '');
    if (at == null || now.difference(at) >= restAgainAfter || now.isBefore(at)) return null;
    final dropped = (_settings.restedEnergy ?? 0) - (displayedEnergy ?? 0);
    if (dropped >= restAgainEnergy) return null;
    return 'Ya descansaste hace poco. Podrás registrar otro cuando gastes un ${(restAgainEnergy - dropped).ceil()} % más o desde las ${TimeFormat.clock(at.add(restAgainAfter))}.';
  }

  /// Lo máximo que puede durar un descanso ahora, en minutos.
  int get restMaxMinutes {
    final left = minutesToBed;
    if (left <= 180) return restNearBed;
    return left.clamp(restNearBed, 12 * 60);
  }

  /// Registra un descanso: suma a la energía de hoy y queda en la memoria.
  Future<void> registerRest(RestKind kind, int minutes) async {
    final stats = _restStats(kind);
    try {
      final existing = todayLog ?? DailyLog(dateKey: DailyLog.keyFor(now), skipped: true, updatedAt: now);
      final log = await dailyLogRepository.save(existing.copyWith(restMinutes: existing.restMinutes + minutes, updatedAt: now));
      _replaceLog(log);
    } catch (error) {
      debugPrint('No se pudo guardar el descanso: $error');
    }
    _settings = _settings.copyWith(restedAt: now.toIso8601String(), restedEnergy: displayedEnergy);
    await _saveSettingsQuietly();
    final current = stats ?? RestStats(kind: kind);
    final updated = current.copyWith(count: current.count + 1, totalMinutes: current.totalMinutes + minutes);
    try {
      await _saveHistory(_profile.history.copyWith(restStats: _withRest(updated)));
    } catch (error) {
      debugPrint('No se pudo guardar el descanso: $error');
    }
    notifyListeners();
  }

  RestStats? _restStats(RestKind kind) {
    for (final entry in _profile.history.restStats) {
      if (entry.kind == kind) return entry;
    }
    return null;
  }

  List<RestStats> _withRest(RestStats updated) => [
    ..._profile.history.restStats.where((entry) => entry.kind != updated.kind),
    updated,
  ];

  /// Nombre visible. Vive en el perfil para sincronizarse con la cuenta;
  /// los nombres guardados antes solo en el dispositivo se leen como respaldo.
  String? get displayName => _profile.displayName ?? _settings.displayName;

  Future<ActionResult> setDisplayName(String? name) async {
    final trimmed = name?.trim();
    final empty = trimmed == null || trimmed.isEmpty;
    if ((_profile.displayName ?? '') == (trimmed ?? '')) return const ActionResult('Sin cambios.');
    return saveProfile(
      _profile.copyWith(displayName: empty ? null : trimmed, clearDisplayName: empty),
      message: 'Nombre guardado.',
    );
  }

  Future<void> _saveSettingsQuietly() async {
    try {
      await settingsRepository.save(_settings);
    } catch (error) {
      debugPrint('No se pudieron guardar las preferencias: $error');
    }
  }
}

/// Tono de lo que dice la hoja; el Home lo traduce a su gesto.
enum SayTone { happy, worried, sad, thinking }

class LeafSay {
  const LeafSay(this.text, this.tone, this.id, {this.pinned = false});

  final String text;
  final SayTone tone;

  /// Se queda (con una X) hasta cerrarlo o hasta que llegue otro fijo; los
  /// demás se van solos.
  final bool pinned;

  /// Distingue dos mensajes iguales seguidos.
  final int id;
}

/// Un gasto de energía al completar (para la animación del encabezado).
class EnergySpend {
  const EnergySpend(this.amount, this.id);

  final double amount;
  final int id;
}
