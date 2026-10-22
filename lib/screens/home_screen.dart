import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../algorithm/greeting_engine.dart';
import '../algorithm/agenda_replanner.dart';
import '../algorithm/energy_calculator.dart';
import '../algorithm/profile_learning.dart';
import '../algorithm/schedule_recommendation_engine.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/task_repository.dart';
import '../services/user_profile_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/input_bar.dart';
import '../widgets/greeting_header.dart';
import '../widgets/leaf_logo.dart';
import '../widgets/moody_orb.dart';
import '../widgets/slot_scoring_debug_panel.dart';
import '../widgets/availability_setup_sheet.dart';
import '../widgets/schedule_recommendation_sheet.dart';
import '../widgets/task_timeline_card.dart';
import '../widgets/top_nav_menu.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.taskRepository,
    this.userProfileRepository,
  });

  final TaskRepository? taskRepository;
  final UserProfileRepository? userProfileRepository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _pageController = PageController(initialPage: 1);
  late final TaskRepository _taskRepository;
  late final UserProfileRepository _userProfileRepository;
  final EnergyCalculator _energyCalculator = const EnergyCalculator();
  final ScheduleRecommendationEngine _recommendationEngine =
      ScheduleRecommendationEngine();
  final ProfileLearning _profileLearning = const ProfileLearning();
  final AgendaReplanner _agendaReplanner = AgendaReplanner();
  int _pageIndex = 1;
  int _encouragementIndex = 0;
  Timer? _encouragementTimer;
  List<Task> _tasks = [];
  UserProfile _userProfile = UserProfile();
  bool _profileLoaded = false;
  EnergyState? _energyState;

  @override
  void initState() {
    super.initState();
    _taskRepository = widget.taskRepository ?? TaskRepository();
    _userProfileRepository =
        widget.userProfileRepository ?? UserProfileRepository();
    _encouragementTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() => _encouragementIndex++);
    });
    _loadTasks();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _userProfileRepository.loadProfile();
      if (!mounted) return;
      setState(() {
        _userProfile = profile ?? UserProfile();
        _profileLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _profileLoaded = true);
      _showMessage('No se pudo cargar la disponibilidad del perfil.');
    }
  }

  Future<void> _loadTasks() async {
    try {
      final tasks = await _taskRepository.loadTasks();
      if (mounted) setState(() => _tasks = tasks);
    } catch (_) {
      if (mounted) _showMessage('No se pudieron cargar las tareas guardadas.');
    }
  }

  void _goTo(int index) {
    if (!_pageController.hasClients) return;
    if (_pageIndex != index) setState(() => _pageIndex = index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
    } else {
      unawaited(
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _editAvailability() async {
    final updatedProfile = await showDialog<UserProfile>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.84,
          ),
          child: AvailabilitySetupSheet(profile: _userProfile),
        ),
      ),
    );
    if (updatedProfile == null || !mounted) return;
    try {
      await _userProfileRepository.saveProfile(updatedProfile);
      if (!mounted) return;
      setState(() => _userProfile = updatedProfile);
      _showMessage('Disponibilidad guardada.');
    } catch (_) {
      if (mounted) _showMessage('No se pudo guardar la disponibilidad.');
    }
  }

  Future<bool> _requestRecommendations(Task draft) async {
    if (!_profileLoaded) {
      _showMessage('Espera a que se cargue tu perfil.');
      return false;
    }
    if (draft.isCompleted ||
        draft.scheduledDate != null ||
        draft.scheduledHour != null ||
        draft.scheduledMinute != null) {
      _showMessage('Esta tarea ya tiene una programación manual.');
      return false;
    }
    if (_userProfile.usualAvailability.isEmpty) {
      final configure = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Configura tu disponibilidad'),
          content: const Text(
            'Necesitamos tus días y horas habituales para encontrar espacios válidos.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Configurar'),
            ),
          ],
        ),
      );
      if (configure != true || !mounted) return false;
      await _editAvailability();
      if (!mounted || _userProfile.usualAvailability.isEmpty) return false;
    }

    final selected = await showDialog<ScheduleRecommendation>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 720,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.86,
          ),
          child: ScheduleRecommendationSheet(
            task: draft,
            profile: _userProfile,
            agenda: _tasks,
            now: DateTime.now(),
            engine: _recommendationEngine,
            energyState: _energyState,
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return false;

    final start = selected.slot.start;
    final scheduledTask = draft.copyWith(
      scheduledDate: DateTime(start.year, start.month, start.day),
      scheduledHour: start.hour,
      scheduledMinute: start.minute,
      generatedByAlgorithm: true,
      aiReason: selected.explanation,
    );
    try {
      final savedTask = await _taskRepository.addTask(scheduledTask);
      if (!mounted) return false;
      setState(() => _tasks = [..._tasks, savedTask]);
      _showMessage('Horario seleccionado y tarea guardada.');
      return true;
    } catch (_) {
      if (mounted) _showMessage('No se pudo guardar la tarea programada.');
      return false;
    }
  }

  Future<void> _addTask(Task draft) async {
    try {
      final task = await _taskRepository.addTask(draft);
      if (!mounted) return;
      setState(() => _tasks = [..._tasks, task]);
      _showMessage('Tarea guardada.');
    } catch (_) {
      if (mounted) _showMessage('No se pudo guardar la tarea.');
    }
  }

  Future<void> _completeTask(
    Task task,
    TaskEnergyFeedback feedback, {
    int? actualDurationMinutes,
    int? actualSatisfaction,
    TaskAttemptOutcome outcome = TaskAttemptOutcome.completed,
  }) async {
    final energyUpdate = _energyState == null
        ? null
        : _energyCalculator.update(
            state: _energyState!,
            at: DateTime.now(),
            completedTask: task,
          );

    // Handle different outcomes
    Task updatedTask;
    String message;
    if (outcome == TaskAttemptOutcome.postponed) {
      // Postpone: keep task as pending but record the feedback
      updatedTask = task.copyWith(
        energyFeedback: feedback,
        actualDurationMinutes: actualDurationMinutes,
        actualSatisfaction: actualSatisfaction,
        lastAttemptOutcome: outcome,
        feedbackEventId: DateTime.now().microsecondsSinceEpoch.toString(),
      );
      message = 'Tarea pospuesta. Se buscará otro horario.';
    } else if (outcome == TaskAttemptOutcome.interrupted) {
      updatedTask = task.copyWith(
        energyFeedback: feedback,
        actualDurationMinutes: actualDurationMinutes,
        actualSatisfaction: actualSatisfaction,
        lastAttemptOutcome: outcome,
        feedbackEventId: DateTime.now().microsecondsSinceEpoch.toString(),
      );
      message = 'Tarea marcada como interrumpida.';
    } else {
      // Completed
      updatedTask = task.copyWith(
        isCompleted: true,
        completedAt: DateTime.now(),
        energyFeedback: feedback,
        actualDurationMinutes: actualDurationMinutes,
        actualSatisfaction: actualSatisfaction,
        lastAttemptOutcome: outcome,
        feedbackEventId: DateTime.now().microsecondsSinceEpoch.toString(),
      );
      message = 'Tarea completada. Gracias por compartir cómo te sentiste.';
    }

    final updated = await _updateTask(updatedTask, message: message);
    if (updated && energyUpdate != null && mounted) {
      setState(() => _energyState = energyUpdate.state);
    }

    // Actualizar perfil con aprendizaje heurístico (solo para tareas completadas)
    if (updated && outcome == TaskAttemptOutcome.completed && mounted) {
      final learningResult = _profileLearning.processFeedback(
        task: updatedTask,
        profile: _userProfile,
        energyFeedback: feedback,
        actualDurationMinutes: actualDurationMinutes,
        actualSatisfaction: actualSatisfaction,
        outcome: outcome,
        now: DateTime.now(),
      );
      if (learningResult.hasChanges) {
        await _userProfileRepository.saveProfile(learningResult.profile);
        if (!mounted) return;
        setState(() => _userProfile = learningResult.profile);
        // Opcional: mostrar mensaje de ajustes
        // _showMessage('Perfil actualizado con ${learningResult.adjustments.length} ajustes.');
      }
    }

    // If postponed, trigger replanning (Phase 6)
    if (outcome == TaskAttemptOutcome.postponed && updated && mounted) {
      _triggerReplanning(task);
    }
  }

  Future<void> _reopenTask(Task task) async {
    await _updateTask(
      task.copyWith(
        isCompleted: false,
        clearCompletedAt: true,
        clearEnergyFeedback: true,
      ),
      message: 'La tarea volvió a pendientes.',
    );
  }

  void _triggerReplanning(Task postponedTask) async {
    final proposal = _agendaReplanner.replan(
      triggerTask: postponedTask,
      trigger: ReplanningTrigger.postponed,
      agenda: _tasks,
      profile: _userProfile,
      now: DateTime.now(),
      energyState: _energyState,
    );

    if (!mounted) return;

    if (!proposal.isValid) {
      // Mostrar error y permitir acción manual
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('No se puede replanificar automáticamente'),
          content: Text(proposal.validationError ?? 'Error desconocido.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Entendido'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _showMessage('Puedes mover las tareas manualmente desde sus tarjetas.');
              },
              child: const Text('Mover manualmente'),
            ),
          ],
        ),
      );
      return;
    }

    // Mostrar propuesta con diff antes/después
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _ReplanningDialog(proposal: proposal),
    );

    if (confirmed == true && mounted) {
      // Aplicar cambios
      await _applyReplanning(proposal);
    }
  }

  Future<bool> _updateTask(Task updatedTask, {required String message}) async {
    try {
      await _taskRepository.updateTask(updatedTask);
      if (!mounted) return false;
      setState(() {
        _tasks = _tasks
            .map((task) => task.id == updatedTask.id ? updatedTask : task)
            .toList();
      });
      _showMessage(message);
      return true;
    } catch (_) {
      if (mounted) _showMessage('No se pudo actualizar la tarea.');
      return false;
    }
  }

  Future<void> _applyReplanning(ReplanningProposal proposal) async {
    for (final change in proposal.changes) {
      final taskIndex = _tasks.indexWhere((t) => t.id == change.taskId);
      if (taskIndex == -1) continue;

      final newStart = change.newSlot.start;
      final updatedTask = _tasks[taskIndex].copyWith(
        scheduledDate: DateTime(newStart.year, newStart.month, newStart.day),
        scheduledHour: newStart.hour,
        scheduledMinute: newStart.minute,
        generatedByAlgorithm: true,
        aiReason: change.reason,
      );

      await _taskRepository.updateTask(updatedTask);
      _tasks[taskIndex] = updatedTask;
    }

    if (!mounted) return;
    setState(() {});
    _showMessage('Agenda replanificada: ${proposal.changes.length} tarea(s) movida(s).');
  }

  Future<void> _reportEnergyLevel() async {
    var selectedEnergy = _energyState?.currentEnergy ?? 50.0;
    final reportedEnergy = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('¿Cómo está tu energía ahora?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${selectedEnergy.round()}%'),
              Slider(
                value: selectedEnergy,
                min: EnergyState.minimum,
                max: EnergyState.maximum,
                divisions: 20,
                label: '${selectedEnergy.round()}%',
                onChanged: (value) => setDialogState(() {
                  selectedEnergy = value;
                }),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, selectedEnergy),
              child: const Text('Guardar nivel'),
            ),
          ],
        ),
      ),
    );
    if (reportedEnergy == null || !mounted) return;
    setState(() => _energyState = EnergyState(currentEnergy: reportedEnergy));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _encouragementTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    bool isToday(DateTime? date) =>
        date == null ||
        (date.year == today.year &&
            date.month == today.month &&
            date.day == today.day);
    final todayTasks = _tasks
        .where((task) => isToday(task.scheduledDate))
        .toList();
    final pendingToday = todayTasks.where((task) => !task.isCompleted).toList();
    final now =
        nowSelectorCurrentOrNext(pendingToday) ??
        (pendingToday.isNotEmpty ? pendingToday.first : null);
    final upcoming = _tasks
        .where(
          (task) =>
              !task.isCompleted &&
              task.id != now?.id &&
              isToday(task.scheduledDate),
        )
        .toList();
    final completedToday =
        _tasks
            .where(
              (task) =>
                  task.isCompleted &&
                  (task.completedAt == null || isToday(task.completedAt)),
            )
            .toList()
          ..sort(
            (a, b) => (b.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                .compareTo(
                  a.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
                ),
          );

    return PopScope<void>(
      canPop: _pageIndex == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _pageIndex != 1) _goTo(1);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Theme.of(context).colorScheme.surface,
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: InputBar(
              onSave: _addTask,
              onRecommend: _requestRecommendations,
            ),
          ),
        ),
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (i) {
                    if (_pageIndex != i) setState(() => _pageIndex = i);
                  },
                  children: [
                    const _PlaceholderScreen(
                      icon: Icons.star_rounded,
                      title: 'Favoritos',
                    ),
                    _buildHome(
                      now,
                      upcoming,
                      completedToday,
                      todayTasks.length,
                    ),
                    const _PlaceholderScreen(
                      icon: Icons.calendar_month_rounded,
                      title: 'Calendario',
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 8,
                left: 16,
                right: 16,
                child: TopNavMenu(
                  selectedIndex: _pageIndex,
                  onSelect: _goTo,
                  onProfileTap: _editAvailability,
                  onBack: () => _goTo(1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHome(
    Task? now,
    List<Task> upcoming,
    List<Task> completedToday,
    int todayTaskCount,
  ) {
    final doneToday = todayTaskCount - upcoming.length - (now == null ? 0 : 1);
    return ListView(
      key: const ValueKey('home-scroll-view'),
      padding: const EdgeInsets.fromLTRB(16, 112, 16, 28),
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MoodyOrb(size: 74),
            const SizedBox(height: 4),
            GreetingHeader(
              userName: 'Santiago',
              context_: DayContext(pendingToday: todayTaskCount, streakDays: 7),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _MoodyDashboardRow(
          todayCount: todayTaskCount,
          doneToday: doneToday.clamp(0, todayTaskCount).toInt(),
          energyLevel: _energyState?.currentEnergy,
          onEnergyTap: _reportEnergyLevel,
        ),
        const SizedBox(height: 14),
        now == null
            ? FreeNowCard(
                message:
                    'Por ahora tienes un momento libre. Puedes descansar o elegir algo que te gustaría avanzar.',
                encouragement: _featuredEncouragement,
              )
            : TaskTimelineCard(
                key: ValueKey('pending-${now.id}'),
                task: now,
                onComplete: (feedback, {actualDurationMinutes, actualSatisfaction, outcome}) =>
                    _completeTask(now, feedback,
                        actualDurationMinutes: actualDurationMinutes,
                        actualSatisfaction: actualSatisfaction,
                        outcome: outcome ?? TaskAttemptOutcome.completed),
                featured: true,
                featuredEncouragement: _featuredEncouragement,
              ),
        const SizedBox(height: 13),
        _EnergyMeter(
          value: todayTaskCount == 0 ? 0 : doneToday / todayTaskCount,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: Text('Tareas de hoy', style: AppText.cardTitle)),
            TextButton.icon(
              onPressed: () {},
              iconAlignment: IconAlignment.end,
              label: const Text('Ver todas'),
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.blueDeep,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        for (var i = 0; i < upcoming.length; i++) ...[
          TaskTimelineCard(
            key: ValueKey('pending-${upcoming[i].id}'),
            task: upcoming[i],
            onComplete: (feedback, {actualDurationMinutes, actualSatisfaction, outcome}) =>
                _completeTask(upcoming[i], feedback,
                    actualDurationMinutes: actualDurationMinutes,
                    actualSatisfaction: actualSatisfaction,
                    outcome: outcome ?? TaskAttemptOutcome.completed),
            compact: true,
          ),
          if (i != upcoming.length - 1) const SizedBox(height: 8),
        ],
        if (upcoming.isEmpty && completedToday.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'No tienes más tareas pendientes para hoy.',
              style: AppText.body,
            ),
          ),
        if (completedToday.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Completadas',
            style: AppText.caption.copyWith(
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < completedToday.length; i++) ...[
            TaskTimelineCard(
              key: ValueKey('completed-${completedToday[i].id}'),
              task: completedToday[i],
              onUndoCompletion: () => _reopenTask(completedToday[i]),
              compact: true,
            ),
            if (i != completedToday.length - 1) const SizedBox(height: 8),
          ],
        ],
        if (kDebugMode)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const ValueKey('open-slot-scoring-debug'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const SlotScoringDebugPanel(),
              ),
              icon: const Icon(Icons.science_outlined, size: 17),
              label: const Text('Scoring temporal · debug'),
            ),
          ),
      ],
    );
  }

  String get _featuredEncouragement {
    const encouragements = [
      'Avanza a tu ritmo',
      'Un paso a la vez',
      'Confía en tu ritmo',
    ];
    return encouragements[_encouragementIndex % encouragements.length];
  }
}

Task? nowSelectorCurrentOrNext(List<Task> tasks) =>
    NowSelector.currentOrNext(tasks);

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LeafLogo(size: 46),
          const SizedBox(height: 14),
          Icon(icon, size: 30, color: AppColors.blue),
          const SizedBox(height: 8),
          Text(
            title,
            key: ValueKey('page-title-$title'),
            style: AppText.headline.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 6),
          const Text('Próximamente en este sprint', style: AppText.body),
        ],
      ),
    );
  }
}

class _MoodyDashboardRow extends StatelessWidget {
  const _MoodyDashboardRow({
    required this.todayCount,
    required this.doneToday,
    required this.energyLevel,
    required this.onEnergyTap,
  });

  final int todayCount;
  final int doneToday;
  final double? energyLevel;
  final VoidCallback onEnergyTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _DashboardMetric(
            icon: const Text('🔥', style: TextStyle(fontSize: 21, height: 1)),
            value: '7',
            label: 'Días de racha',
            color: const Color(0xFFFFF1E5),
            accent: const Color(0xFFCE7437),
            border: const Color(0xFFF1D5C0),
            valueColor: const Color(0xFFB96B32),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _DashboardMetric(
            icon: const Icon(Icons.check_circle_rounded),
            value: '$doneToday / $todayCount',
            label: 'Tareas hoy',
            color: const Color(0xFFEAF4FB),
            accent: const Color(0xFF4C91C2),
            border: const Color(0xFFCFE4F2),
            valueColor: const Color(0xFF4C91C2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _DashboardMetric(
            key: const ValueKey('energy-input'),
            icon: const Icon(Icons.bolt_rounded, color: Color(0xFF329B61)),
            value: energyLevel == null ? 'Indicar' : '${energyLevel!.round()}%',
            label: 'Energía',
            color: const Color(0xFFE7F5EF),
            accent: const Color(0xFF46A98C),
            border: const Color(0xFFCDE8DC),
            valueColor: const Color(0xFF329B61),
            onTap: onEnergyTap,
          ),
        ),
      ],
    );
  }
}

class _DashboardMetric extends StatelessWidget {
  const _DashboardMetric({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.accent,
    required this.border,
    required this.valueColor,
    this.onTap,
  });

  final Widget icon;
  final String label;
  final String value;
  final Color color;
  final Color accent;
  final Color border;
  final Color valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      height: 104,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
      decoration: AppSurfaces.raised(
        context,
        color: color,
        radius: 15,
        depth: 3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 24,
            child: Center(
              child: IconTheme(
                data: IconThemeData(size: 21, color: accent),
                child: icon,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.headline.copyWith(
              fontSize: 23,
              height: 1,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(fontSize: 10.5, color: accent),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: content,
      ),
    );
  }
}

class _EnergyMeter extends StatelessWidget {
  const _EnergyMeter({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final progress = value.clamp(0.0, 1.0).toDouble();
    final progressColor = progress < 0.5
        ? Color.lerp(
            const Color(0xFFE57866),
            const Color(0xFFE1B84D),
            progress * 2,
          )!
        : Color.lerp(
            const Color(0xFFE1B84D),
            const Color(0xFF55BFA0),
            (progress - 0.5) * 2,
          )!;
    return Container(
      decoration: AppSurfaces.raised(context, radius: 15, depth: 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(
            Icons.track_changes_rounded,
            size: 20,
            color: AppColors.greenDeep,
          ),
          const SizedBox(width: 8),
          Text(
            'Tu progreso de hoy',
            style: AppText.caption.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: constraints.maxWidth,
                  height: 6,
                  color: const Color(0xFFE5ECEF),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedProgress, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: constraints.maxWidth * animatedProgress,
                        height: 6,
                        color: progressColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${(progress * 100).round()}%',
            style: AppText.caption.copyWith(color: progressColor),
          ),
        ],
      ),
    );
  }
}

// Diálogo de replanificación con diff antes/después
class _ReplanningDialog extends StatelessWidget {
  const _ReplanningDialog({required this.proposal});

  final ReplanningProposal proposal;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 720,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Replanificación propuesta',
                        style: AppText.cardTitle,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  proposal.explanation,
                  style: AppText.body,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              Flexible(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  shrinkWrap: true,
                  itemCount: proposal.changes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _ChangeCard(change: proposal.changes[index]),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(true),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Aplicar cambios'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChangeCard extends StatelessWidget {
  const _ChangeCard({required this.change});

  final ReplanningChange change;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  change.isFixed ? Icons.lock_rounded : Icons.lock_open_rounded,
                  size: 18,
                  color: change.isFixed ? AppColors.priorityRed : AppColors.greenDeep,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    change.taskTitle,
                    style: AppText.cardTitle,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (change.isFixed)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCEBED),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Fija',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.priorityRed,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F5EF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Reprogramable',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.greenDeep,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _TimeBadge(
                    label: 'Antes',
                    time: change.formattedOld,
                    color: AppColors.priorityRed,
                    icon: Icons.arrow_back_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.arrow_forward_rounded, color: AppColors.textMuted, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: _TimeBadge(
                    label: 'Después',
                    time: change.formattedNew,
                    color: AppColors.greenDeep,
                    icon: Icons.arrow_forward_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              change.reason,
              style: AppText.caption.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeBadge extends StatelessWidget {
  const _TimeBadge({
    required this.label,
    required this.time,
    required this.color,
    required this.icon,
  });

  final String label;
  final String time;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Color.lerp(Theme.of(context).colorScheme.surface, color, 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            time,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
