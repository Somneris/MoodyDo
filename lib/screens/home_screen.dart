import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/greeting_header.dart';
import '../widgets/home_components.dart';
import '../widgets/input_bar.dart' show kFloatingBarClearance;
import '../widgets/moody_orb.dart';
import '../widgets/sheets.dart';
import '../widgets/daily_check_in.dart';
import '../widgets/slot_scoring_debug_panel.dart';
import '../widgets/sync_section.dart';
import '../widgets/ui_kit.dart';
import 'flows.dart';

/// Inicio y resumen diario.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.wide = false,
    this.onSeeAll,
    this.todayListKey,
    this.pendingListKey,
  });

  final bool wide;
  final VoidCallback? onSeeAll;

  /// Destinos de la animación de "tarea programada".
  final GlobalKey? todayListKey;
  final GlobalKey? pendingListKey;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  int _phraseSeed = 0;
  int _orbTaps = 0;

  /// Entrada al inicio: las secciones aparecen escalonadas una sola vez.
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      MediaQuery.disableAnimationsOf(context) ? _entrance.value = 1 : _entrance.forward();
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Widget _enter(int index, Widget child) {
    final start = (index * 0.12).clamp(0.0, 0.7);
    final animation = CurvedAnimation(
      parent: _entrance,
      curve: Interval(start, (start + 0.45).clamp(0.0, 1.0), curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(animation),
        child: child,
      ),
    );
  }

  void _onOrbTap() {
    Haptics.selection();
    setState(() {
      _phraseSeed++;
      _orbTaps++;
    });
  }

  void _cheer(AppController controller) {
    Haptics.light();
    setState(() => _orbTaps++);
    AppFlows.showResult(
      context,
      ActionResult(
        controller.currentTask == null
            ? 'Disfruta tu pausa. Volver con energía también es avanzar.'
            : '¡Tú puedes! Empieza por los primeros cinco minutos.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final today = controller.todayTasks;
    final current = controller.currentTask;
    final list = today.where((task) => task.id != current?.id).toList()
      ..sort((a, b) => (a.isCompleted ? 1 : 0).compareTo(b.isCompleted ? 1 : 0));
    final now = controller.now;
    final isCurrent = current?.scheduledStart != null &&
        !now.isBefore(current!.scheduledStart!) &&
        now.isBefore(current.scheduledEnd!);
    final energy = controller.displayedEnergy;
    final unscheduled = controller.unscheduledTasks;

    final summary = <Widget>[
      _enter(
        0,
        Stack(
          alignment: Alignment.topCenter,
          children: [
            Center(
              child: MoodyOrb(
                size: widget.wide ? 180 : 118,
                energy: energy == null ? null : energy / 100,
                progress: controller.todayProgress,
                pulseToken: controller.celebration + _orbTaps,
                onTap: _onOrbTap,
              ),
            ),
            const Positioned(right: 0, top: 4, child: SyncBadge()),
          ],
        ),
      ),
      _enter(
        1,
        GreetingHeader(
          context_: controller.dayContext,
          seed: _phraseSeed,
          name: controller.displayName,
        ),
      ),
      const SizedBox(height: 12),
      _enter(
        2,
        MetricStrip(
          streakDays: controller.streak.currentStreak,
          doneToday: controller.completedToday.length,
          totalToday: today.length,
          energy: energy,
          onEnergyTap: () => showDailyCheckIn(context, editing: true),
        ),
      ),
      const SizedBox(height: 10),
      _enter(
        3,
        NowCard(
          task: current,
          isCurrent: isCurrent,
          onOpen: current == null ? null : () => AppFlows.openTask(context, current),
          onCheer: () => _cheer(controller),
        ),
      ),
      const SizedBox(height: 10),
      _enter(4, ProgressStrip(progress: controller.todayProgress)),
    ];

    final tasks = <Widget>[
      SectionHeader(
        key: widget.todayListKey,
        title: 'Tareas de hoy',
        actionLabel: 'Ver todas',
        onAction: widget.onSeeAll,
      ),
      const SizedBox(height: 6),
      if (controller.loadError != null)
        EmptyState(
          icon: Icons.cloud_off_rounded,
          color: AppColors.red,
          title: controller.loadError!,
          actionLabel: 'Reintentar',
          onAction: controller.load,
        )
      else if (!controller.isLoaded)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (list.isEmpty)
        EmptyState(
          icon: Icons.spa_rounded,
          color: AppColors.leaf,
          title: current == null ? 'Tu día está libre' : 'No hay más tareas para hoy',
          message: 'Escribe abajo una tarea o un evento. MoodyDo puede sugerirte el mejor momento.',
        )
      else
        for (final task in list) ...[
          TaskTile(
            task: task,
            onOpen: () => AppFlows.openTask(context, task),
            onToggleComplete: () => AppFlows.toggleComplete(context, task),
          ),
          const SizedBox(height: 8),
        ],
      if (controller.isLoaded && unscheduled.isNotEmpty) ...[
        const SizedBox(height: 12),
        SectionHeader(
          key: widget.pendingListKey,
          title: 'Sin fecha',
          actionLabel: unscheduled.length > 3 ? 'Ver ${unscheduled.length}' : null,
          onAction: widget.onSeeAll,
        ),
        const SizedBox(height: 8),
        for (final task in unscheduled.take(3)) ...[
          TaskTile(
            task: task,
            onOpen: () => AppFlows.openTask(context, task),
            onToggleComplete: () => AppFlows.toggleComplete(context, task),
          ),
          const SizedBox(height: 8),
        ],
      ],
      if (kDebugMode)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const ValueKey('open-slot-scoring-debug'),
            onPressed: () => showMoodySheet<void>(
              context,
              builder: (_) => const SlotScoringDebugPanel(),
            ),
            icon: const Icon(Icons.science_outlined, size: 17),
            label: const Text('Scoring temporal · debug'),
          ),
        ),
    ];

    if (widget.wide) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 440,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 12, 24),
                  children: summary,
                ),
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('home-scroll-view'),
                  padding: const EdgeInsets.fromLTRB(12, 12, 18, kFloatingBarClearance),
                  children: tasks,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      key: const ValueKey('home-scroll-view'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, kFloatingBarClearance),
      children: [...summary, const SizedBox(height: 14), ...tasks],
    );
  }
}

/// Exposición para pruebas del selector de "tarea actual".
Task? nowSelectorCurrentOrNext(AppController controller) => controller.currentTask;
