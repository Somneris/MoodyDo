// Qué hace: 9 · La página de la racha (PI2) y sus logros.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s09_progreso/progreso.dart
// Depende de: algorithm/profile_indicators.dart, algorithm/streak_calculator.dart,
//   pantallas/flujos.dart, pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s00_lenguaje_visual/ventanas.dart,
//   pantallas/s08_listas/hoja_lista.dart, services/time_format.dart,
//   state/app_controller.dart, paquete provider
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../algorithm/profile_indicators.dart';
import '../../algorithm/streak_calculator.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s08_listas/hoja_lista.dart';
import '../s00_lenguaje_visual/ventanas.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../flujos.dart';

/// Racha y logros. Solo lo esencial: el número de días seguidos, el mejor día
/// (que se puede abrir) y los logros como hitos con el día en que se
/// consiguieron. Todo sale de las actividades y del historial real.
class StreakScreen extends StatelessWidget {
  const StreakScreen({super.key, this.wide = false});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final summary = controller.streak;
    final today = controller.now;
    final indicators = ProfileIndicators.compute(tasks: controller.tasks, profile: controller.profile, now: today);
    final bestDay = indicators.bestDay;

    final hero = Column(
      key: const ValueKey('streak-hero'),
      children: [
        const Icon(Icons.local_fire_department_rounded, size: 56, color: AppColors.flame),
        Text(
          '${summary.currentStreak}',
          key: const ValueKey('streak-number'),
          style: AppText.metric.copyWith(fontSize: context.px(47.3), height: 1.0, color: moody.textPrimary),
        ),
        Text(
          summary.currentStreak == 1 ? 'día seguido' : 'días seguidos',
          style: AppText.body.copyWith(color: moody.textSecondary),
        ),
        const SizedBox(height: 6),
        Text(
          summary.activeToday
              ? '¡Hoy ya sumaste a tu racha!'
              : summary.currentStreak > 0
              ? 'Completa una actividad hoy para mantenerla.'
              : 'Completa una actividad para empezar tu racha.',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(
            color: summary.activeToday ? AppColors.leafDeep : moody.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Un día cuenta si completaste al menos una actividad. Mide constancia, no cantidad ni horas; '
            'descansar un día solo reinicia el contador.',
            key: const ValueKey('streak-rule'),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(7.9)),
          ),
        ),
      ],
    );

    final best = MoodyCard(
      key: const ValueKey('streak-best-day'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: bestDay == null
          ? null
          : () => showActivityList(
              context,
              title: 'Tu mejor día',
              explanation: 'El día de los últimos 30 en que completaste más actividades.',
              onOpen: (task) => AppFlows.openTask(context, task),
              sections: [
                (TaskLabels.day(bestDay, today: today), [
                  for (final task in indicators.bestDayTasks)
                    ActivityEntry.task(task, detail: 'A las ${TimeFormat.clock(task.completedAt!)}'),
                ]),
              ],
            ),
      child: Row(
        children: [
          const IconBubble(icon: Icons.emoji_events_rounded, color: AppColors.amber, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bestDay == null ? 'Aún no hay un mejor día' : 'Mejor día: ${TaskLabels.day(bestDay, today: today)}',
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary),
                ),
                Text(
                  [
                    if (bestDay != null)
                      '${indicators.bestDayTasks.length} ${indicators.bestDayTasks.length == 1 ? 'actividad' : 'actividades'}',
                    'mejor racha: ${summary.bestStreak} ${summary.bestStreak == 1 ? 'día' : 'días'}',
                  ].join(' · '),
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ],
            ),
          ),
          if (bestDay != null) Icon(Icons.chevron_right_rounded, color: moody.textMuted),
        ],
      ),
    );

    final achievements = controller.achievements;
    final unlocked = achievements.where((a) => a.unlocked).length;
    final milestones = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Logros', style: AppText.sectionTitle.copyWith(color: moody.textPrimary))),
            Text('$unlocked de ${achievements.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          key: const ValueKey('achievement-milestones'),
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < achievements.length; i++)
                _Milestone(
                  achievement: achievements[i],
                  date: controller.achievementDate(achievements[i].id),
                  today: today,
                  first: i == 0,
                  last: i == achievements.length - 1,
                ),
            ],
          ),
        ),
      ],
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 720 : 640),
        child: ListView(
          key: const ValueKey('page-title-Racha'),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            hero,
            const SizedBox(height: 18),
            best,
            const SizedBox(height: 22),
            milestones,
          ],
        ),
      ),
    );
  }
}

/// Un hito de la fila de logros: medalla, nombre, y la fecha en que se
/// consiguió o el avance que falta.
class _Milestone extends StatelessWidget {
  const _Milestone({required this.achievement, required this.date, required this.today, required this.first, required this.last});

  final Achievement achievement;
  final DateTime? date;
  final DateTime today;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final unlocked = achievement.unlocked;
    final color = unlocked ? AppColors.amber : moody.textMuted;
    final line = moody.textMuted.withValues(alpha: 0.3);
    return SizedBox(
      key: ValueKey('milestone-${achievement.id}'),
      width: 116,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showAchievement(context, achievement, date, today),
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: Row(
                children: [
                  Expanded(child: Container(height: 3, color: first ? Colors.transparent : line)),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: unlocked ? AppColors.amber.withValues(alpha: 0.18) : moody.surfaceSunken,
                      border: Border.all(color: color, width: 2),
                    ),
                    child: Icon(unlocked ? Icons.workspace_premium_rounded : Icons.lock_outline_rounded, color: color, size: 24),
                  ),
                  Expanded(child: Container(height: 3, color: last ? Colors.transparent : line)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                achievement.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              unlocked
                  ? (date == null ? 'Conseguido' : TaskLabels.day(date!, today: today))
                  : '${achievement.progress.clamp(0, achievement.goal)} de ${achievement.goal}',
              key: ValueKey('milestone-state-${achievement.id}'),
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: unlocked ? AppColors.amber : moody.textSecondary, fontSize: context.px(7.6)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cómo se consigue un logro, cuánto falta y, si ya se consiguió, cuándo.
Future<void> _showAchievement(BuildContext context, Achievement achievement, DateTime? date, DateTime today) => showMoodySheet<void>(
  context,
  builder: (sheetContext) {
    final moody = sheetContext.moody;
    final unlocked = achievement.unlocked;
    final progress = achievement.progress.clamp(0, achievement.goal);
    return SheetScaffold(
      title: achievement.title,
      children: [
        Column(
          key: const ValueKey('achievement-detail'),
          children: [
            Icon(
              unlocked ? Icons.workspace_premium_rounded : Icons.lock_outline_rounded,
              size: 48,
              color: unlocked ? AppColors.amber : moody.textMuted,
            ),
            const SizedBox(height: 8),
            Text('Cómo conseguirlo', style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(achievement.description, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textPrimary)),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: achievement.ratio,
                minHeight: 8,
                color: unlocked ? AppColors.amber : AppColors.leaf,
                backgroundColor: moody.surfaceSunken,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              unlocked
                  ? (date == null ? 'Conseguido' : 'Conseguido ${TaskLabels.day(date, today: today).toLowerCase()}')
                  : 'Llevas $progress de ${achievement.goal}',
              style: AppText.caption.copyWith(color: unlocked ? AppColors.amber : moody.textSecondary, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ],
    );
  },
);
