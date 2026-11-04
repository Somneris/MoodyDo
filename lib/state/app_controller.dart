import 'dart:async';

import 'package:flutter/foundation.dart';

import '../algorithm/agenda_replanner.dart';
import '../algorithm/energy_calculator.dart';
import '../algorithm/greeting_engine.dart';
import '../algorithm/profile_learning.dart';
import '../algorithm/schedule_recommendation_engine.dart';
import '../algorithm/streak_calculator.dart';
import '../models/daily_log.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/app_settings_repository.dart';
import '../services/daily_log_repository.dart';
import '../services/notification_service.dart';
import '../services/scoped_storage.dart';
import '../services/task_repository.dart';
import '../services/user_profile_repository.dart';
import '../sync/sync_service.dart';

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
    this.notifications,
    ScheduleRecommendationEngine? recommendationEngine,
    AgendaReplanner? replanner,
    this.energyCalculator = const EnergyCalculator(),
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
       clock = clock ?? DateTime.now {
    addListener(_syncNotifications);
  }

  final TaskRepository taskRepository;
  final UserProfileRepository profileRepository;
  final AppSettingsRepository settingsRepository;
  final DailyLogRepository dailyLogRepository;

  /// Ámbito de datos de esta sesión (invitado o cuenta).
  final DataScope scope;

  /// Nombre pedido al registrarse; se guarda en el perfil al cargar.
  final String? initialDisplayName;

  /// Notificaciones locales de la agenda (opcional; local y sin conexión).
  final NotificationService? notifications;
  bool _reconcilePending = false;

  /// Tras cualquier cambio de estado se concilian las notificaciones con la
  /// agenda. Varios cambios seguidos se agrupan en una sola conciliación.
  void _syncNotifications() {
    final service = notifications;
    if (service == null || !isLoaded || _reconcilePending) return;
    _reconcilePending = true;
    scheduleMicrotask(() {
      _reconcilePending = false;
      service.reconcile(_tasks);
    });
  }
  final ScheduleRecommendationEngine recommendationEngine;
  final AgendaReplanner replanner;
  final EnergyCalculator energyCalculator;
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
  EnergyState? get energyState => _settings.energyState;
  List<DailyLog> get dailyLogs => _dailyLogs;
  bool get isGuest => scope.isGuest;
  bool get isLoaded => _tasksLoaded && _profileLoaded;
  bool get profileLoaded => _profileLoaded;
  String? get loadError => _loadError;

  /// Se incrementa al completar una tarea o aplicar una replanificación para
  /// que las animaciones (esfera) reaccionen.
  int get celebration => _celebration;

  Future<void> load() async {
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
    notifyListeners();
    final sync = this.sync;
    if (sync != null && !_syncStarted) {
      _syncStarted = true;
      sync.onRemoteChanges = reloadFromRepositories;
      sync.addListener(notifyListeners);
      unawaited(sync.start());
    }
  }

  bool _syncStarted = false;

  SyncState? get syncState => sync?.state;

  /// Tras una descarga remota se releen los repositorios locales, que ya
  /// contienen la versión fusionada.
  Future<void> reloadFromRepositories() async {
    try {
      _tasks = await taskRepository.loadTasks();
      _profile = await profileRepository.loadProfile() ?? _profile;
      _dailyLogs = await dailyLogRepository.loadAll();
      notifyListeners();
    } catch (error) {
      debugPrint('No se pudieron recargar los datos sincronizados: $error');
    }
  }

  @override
  void dispose() {
    sync?.removeListener(notifyListeners);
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

  /// Tarea actual o próxima del día para la tarjeta "En este momento":
  /// la que está ocurriendo, la siguiente que empieza o, si todas las de hoy
  /// ya pasaron, la pendiente más importante.
  Task? get currentTask => NowSelector.currentOrNext(pendingToday, now: now);

  double get todayProgress {
    final total = todayTasks.length;
    return total == 0 ? 0 : completedToday.length / total;
  }

  StreakSummary get streak => streakCalculator.summarize(_tasks, now);

  List<Achievement> get achievements =>
      streakCalculator.achievements(_tasks, now);

  DayContext get dayContext => DayContext(
    pendingToday: pendingToday.length,
    streakDays: streak.currentStreak,
  );

  List<Task> tasksOn(DateTime day) => _sorted(_tasks.where(
    (task) => _isSameDay(task.scheduledDate, day) && task.resolution == null && !task.isNote,
  ));

  List<Task> get unscheduledTasks => _sorted(
    _tasks.where((task) => task.scheduledDate == null && task.isActive),
  );

  /// Anotaciones: no intervienen en la planificación hasta convertirlas.
  List<Task> get notes => _sorted(_tasks.where((task) => task.isNote && !task.isClosed));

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
      notifyListeners();
      return const ActionResult('Tarea eliminada.');
    } catch (_) {
      return const ActionResult.error('No se pudo eliminar la tarea.');
    }
  }

  // ---------------------------------------------------------------------------
  // Recomendaciones (pieza 6)
  // ---------------------------------------------------------------------------

  bool get needsAvailability => _profile.usualAvailability.isEmpty;

  /// Duración sugerida cuando una tarea no tiene estimación: la duración de
  /// concentración declarada en el cuestionario, si existe. La interfaz la
  /// muestra como sugerencia; nunca se asigna sin que el usuario la elija.
  int? get suggestedDuration => _profile.preferredFocusMinutes;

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
    final scheduled = draft
        .withoutSchedule()
        .scheduledAt(selected.slot.start)
        .copyWith(
          durationMinutes: selected.slot.availableMinutes,
          preferredStartAt: selected.originalUserProposal?.start,
          generatedByAlgorithm: !selected.isUserProposal ||
              selected.userProposalAdjusted,
          aiReason: selected.explanation,
        );
    if (draft.id != null && taskById(draft.id) != null) {
      return updateTask(scheduled, message: 'Horario actualizado.');
    }
    final result = await addTask(scheduled);
    return result.ok
        ? const ActionResult('Horario seleccionado y tarea guardada.')
        : result;
  }

  // ---------------------------------------------------------------------------
  // Retroalimentación y replanificación (pieza 7)
  // ---------------------------------------------------------------------------

  Future<AttemptResult> recordAttempt(
    Task task, {
    required TaskEnergyFeedback feedback,
    int? actualDurationMinutes,
    int? actualSatisfaction,
    TaskAttemptOutcome outcome = TaskAttemptOutcome.completed,
  }) async {
    final at = now;
    final energyBefore = energyState;
    final energyUpdate = energyBefore == null || at.isBefore(energyBefore.updatedAt)
        ? null
        : energyCalculator.update(
            state: energyBefore,
            at: at,
            completedTask: outcome == TaskAttemptOutcome.postponed ? null : task,
          );
    final completed = outcome == TaskAttemptOutcome.completed;
    final updated = task.copyWith(
      isCompleted: completed,
      completedAt: completed ? at : null,
      energyFeedback: feedback,
      actualDurationMinutes: actualDurationMinutes,
      actualSatisfaction: actualSatisfaction,
      lastAttemptOutcome: outcome,
      feedbackEventId: ProfileLearning.feedbackKey(task, at),
      energyBeforeTask: energyUpdate?.energyBefore,
      energyAfterTask: energyUpdate?.energyAfter,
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

    if (energyUpdate != null) {
      _settings = _settings.copyWith(energyState: energyUpdate.state);
      await _saveSettingsQuietly();
    }

    final learning = profileLearning.processFeedback(
      task: updated,
      profile: _profile,
      energyFeedback: feedback,
      actualDurationMinutes: actualDurationMinutes,
      actualSatisfaction: actualSatisfaction,
      outcome: outcome,
      now: at,
    );
    if (learning.hasChanges) {
      try {
        await profileRepository.saveProfile(learning.profile);
        _profile = learning.profile;
      } catch (error) {
        // La tarea ya quedó guardada; solo este aporte al historial se pierde.
        debugPrint('No se pudo guardar el aprendizaje del perfil: $error');
      }
    }

    if (completed) _celebration++;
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

  Future<ActionResult> reopenTask(Task task) => updateTask(
    task.copyWith(
      isCompleted: false,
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
        task
            .withoutSchedule()
            .scheduledAt(change.newSlot.start)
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

  bool get needsOnboarding => _profileLoaded && !_profile.hasCompletedOnboarding;

  DailyLog? get todayLog {
    final key = DailyLog.keyFor(now);
    for (final log in _dailyLogs) {
      if (log.dateKey == key) return log;
    }
    return null;
  }

  /// Primera apertura del día local sin registro (ni omisión) todavía.
  bool get needsDailyCheckIn => isLoaded && !needsOnboarding && todayLog == null;

  /// Guarda el perfil del cuestionario. Conserva el historial existente para
  /// que editar las respuestas no borre lo aprendido.
  Future<ActionResult> completeOnboarding(UserProfile answers) {
    final profile = answers.copyWith(
      history: _profile.history,
      onboardingCompletedAt: _profile.onboardingCompletedAt ?? now,
    );
    return saveProfile(profile, message: 'Tu perfil está listo.');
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
      await reportEnergy(energy);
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

  /// Tareas pendientes agrupadas: sin programar, programadas y vencidas. Los
  /// eventos pasados no completados también cuentan como vencidos.
  ({List<Task> unscheduled, List<Task> scheduled, List<Task> overdue}) get pendingGroups {
    final at = now;
    final pending = _tasks.where((task) => task.isActive);
    final overdue = _sorted(pending.where((task) => task.isOverdueAt(at)));
    final overdueIds = overdue.map((task) => task.id).toSet();
    return (
      unscheduled: _sorted(
        pending.where((task) => task.scheduledDate == null && !overdueIds.contains(task.id)),
      ),
      scheduled: _sorted(
        pending.where((task) => task.scheduledDate != null && !overdueIds.contains(task.id)),
      ),
      overdue: overdue,
    );
  }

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

  Future<void> reportEnergy(double level) async {
    _settings = _settings.copyWith(
      energyState: EnergyState(currentEnergy: level, updatedAt: now),
    );
    notifyListeners();
    await _saveSettingsQuietly();
  }

  /// Energía mostrada: la informada, con el desgaste del tiempo transcurrido.
  double? get displayedEnergy {
    final state = energyState;
    if (state == null) return null;
    final at = now;
    if (at.isBefore(state.updatedAt)) return state.currentEnergy;
    return energyCalculator.update(state: state, at: at).energyAfter;
  }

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
