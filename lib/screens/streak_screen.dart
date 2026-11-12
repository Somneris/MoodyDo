// Qué hace: Racha de constancia, su regla, actividad reciente y logros.
// Usado por: screens/profile_screen.dart, screens/shell_screen.dart
// Depende de: algorithm/streak_calculator.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/ui_kit.dart, paquete provider
// Notas: Se abre desde Perfil.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/streak_calculator.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Rachas, constancia y logros. Todo se deriva de tareas y del historial
/// real del perfil; no hay valores fijos.
class StreakScreen extends StatelessWidget {
  const StreakScreen({super.key, this.wide = false});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final summary = controller.streak;
    final achievements = controller.achievements;
    final history = controller.profile.history;
    final behavior = history.completionBehavior;
    final attempts = (behavior?.completedTaskCount ?? 0) + (behavior?.incompleteTaskCount ?? 0);
    final completionRate = attempts == 0 ? null : (behavior!.completedTaskCount / attempts * 100).round();
    final durations = history.durationHistory.where((d) => d.sampleCount > 0).toList();

    final rule = Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        'Un día cuenta si completaste al menos una actividad. Mide constancia, no cantidad ni horas; '
        'descansar un día solo reinicia el contador.',
        key: const ValueKey('streak-rule'),
        textAlign: TextAlign.center,
        style: AppText.caption.copyWith(color: moody.textSecondary),
      ),
    );

    final hero = MoodyCard(
      color: moody.isDark ? const Color(0xFF1B2A44) : moody.surface,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.flame.withValues(alpha: 0.16),
            ),
            child: const Icon(Icons.local_fire_department_rounded, size: 44, color: AppColors.flame),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(
                      '${summary.currentStreak}',
                      style: AppText.metric.copyWith(fontSize: 44, color: moody.textPrimary),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      summary.currentStreak == 1 ? 'día seguido' : 'días seguidos',
                      style: AppText.body.copyWith(color: moody.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  summary.activeToday
                      ? '¡Hoy ya sumaste a tu racha!'
                      : summary.currentStreak > 0
                      ? 'Completa una tarea hoy para mantenerla.'
                      : 'Completa una tarea para empezar tu racha.',
                  style: AppText.caption.copyWith(
                    color: summary.activeToday ? AppColors.leaf : moody.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final stats = Row(
      children: [
        Expanded(child: _Stat(label: 'Mejor racha', value: '${summary.bestStreak}', icon: Icons.emoji_events_rounded, color: AppColors.amber)),
        const SizedBox(width: 10),
        Expanded(child: _Stat(label: 'Esta semana', value: '${summary.completedThisWeek}', icon: Icons.check_circle_rounded, color: AppColors.blue)),
        const SizedBox(width: 10),
        Expanded(
          child: _Stat(
            label: 'Completadas',
            value: completionRate == null ? '—' : '$completionRate%',
            icon: Icons.insights_rounded,
            color: AppColors.leaf,
            tooltip: 'Intentos completados frente a pospuestos o interrumpidos',
          ),
        ),
      ],
    );

    final heatmap = MoodyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Últimas 5 semanas', style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
          const SizedBox(height: 12),
          _Heatmap(activeDays: summary.activeDays, today: controller.now),
        ],
      ),
    );

    final durationCard = durations.isEmpty
        ? null
        : MoodyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Duración estimada vs. real', style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
                const SizedBox(height: 4),
                Text(
                  'Promedios de tus registros por categoría.',
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
                const SizedBox(height: 10),
                for (final d in durations)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(child: Text(d.taskCategory, style: AppText.body.copyWith(color: moody.textPrimary))),
                        Text(
                          '${d.averageEstimatedMinutes.round()} → ${d.averageActualMinutes.round()} min',
                          style: AppText.body.copyWith(
                            color: d.averageActualMinutes > d.averageEstimatedMinutes * 1.15
                                ? AppColors.amber
                                : AppColors.leaf,
                          ),
                        ),
                        Text('  (${d.sampleCount})', style: AppText.caption.copyWith(color: moody.textMuted)),
                      ],
                    ),
                  ),
              ],
            ),
          );

    final achievementList = <Widget>[
      Text('Logros', style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
      const SizedBox(height: 10),
      for (final achievement in achievements) ...[
        _AchievementTile(achievement: achievement),
        const SizedBox(height: 10),
      ],
    ];

    final left = <Widget>[
      hero,
      const SizedBox(height: 14),
      stats,
      const SizedBox(height: 14),
      heatmap,
      rule,
      if (durationCard != null) ...[const SizedBox(height: 14), durationCard],
    ];

    if (wide) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 480,
                child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 12, 24), children: left),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 18, 24), children: achievementList),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      key: const ValueKey('page-title-Racha'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [...left, const SizedBox(height: 22), ...achievementList],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.tooltip,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final card = MoodyCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(value, style: AppText.metric.copyWith(fontSize: 22, color: moody.textPrimary)),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
        ],
      ),
    );
    return tooltip == null ? card : Tooltip(message: tooltip!, child: card);
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.activeDays, required this.today});

  final Set<DateTime> activeDays;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final todayDay = DateTime(today.year, today.month, today.day);
    final start = DateTime(todayDay.year, todayDay.month, todayDay.day - (todayDay.weekday - 1) - 28);
    return Column(
      children: [
        Row(
          children: [
            for (final label in TaskLabels.weekdaysShort)
              Expanded(
                child: Text(
                  label.substring(0, 1),
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: moody.textMuted),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var week = 0; week < 5; week++)
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final day = DateTime(start.year, start.month, start.day + week * 7 + d);
                      final active = activeDays.contains(day);
                      final future = day.isAfter(todayDay);
                      return Padding(
                        padding: const EdgeInsets.all(3),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: active
                                  ? AppColors.leaf
                                  : future
                                  ? Colors.transparent
                                  : moody.surfaceSunken,
                              border: day == todayDay ? Border.all(color: AppColors.cyan, width: 1.5) : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final unlocked = achievement.unlocked;
    return MoodyCard(
      radius: 20,
      depth: 3,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBubble(
            icon: unlocked ? Icons.workspace_premium_rounded : Icons.lock_outline_rounded,
            color: unlocked ? AppColors.amber : moody.textMuted,
            solid: unlocked,
            size: 44,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(achievement.title, style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
                const SizedBox(height: 2),
                Text(achievement.description, style: AppText.caption.copyWith(color: moody.textSecondary)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: achievement.ratio,
                    minHeight: 6,
                    backgroundColor: moody.surfaceSunken,
                    color: unlocked ? AppColors.amber : AppColors.cyan,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${achievement.progress.clamp(0, achievement.goal)}/${achievement.goal}',
            style: AppText.pill.copyWith(color: moody.textSecondary),
          ),
        ],
      ),
    );
  }
}
