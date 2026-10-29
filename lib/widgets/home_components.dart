import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import 'leaf_logo.dart';
import 'ui_kit.dart';

/// Franja de tres métricas: racha, tareas de hoy y energía.
class MetricStrip extends StatelessWidget {
  const MetricStrip({
    super.key,
    required this.streakDays,
    required this.doneToday,
    required this.totalToday,
    required this.energy,
    required this.onEnergyTap,
    this.onStreakTap,
  });

  final int streakDays;
  final int doneToday;
  final int totalToday;
  final double? energy;
  final VoidCallback onEnergyTap;
  final VoidCallback? onStreakTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget divider() => Container(
      width: 1,
      height: 40,
      color: moody.stroke,
    );
    return MoodyCard(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _Metric(
                icon: const Icon(Icons.local_fire_department_rounded, color: AppColors.flame),
                label: 'Racha',
                value: '$streakDays',
                unit: streakDays == 1 ? 'día' : 'días',
                onTap: onStreakTap,
              ),
            ),
            divider(),
            Expanded(
              child: _Metric(
                icon: const Icon(Icons.check_circle_rounded, color: AppColors.blue),
                label: 'Tareas hoy',
                value: '$doneToday',
                unit: '/ $totalToday',
              ),
            ),
            divider(),
            Expanded(
              child: _Metric(
                key: const ValueKey('energy-input'),
                icon: const Icon(Icons.bolt_rounded, color: AppColors.leaf),
                label: 'Energía',
                value: energy == null ? 'Indicar' : '${energy!.round()}',
                unit: energy == null ? null : '%',
                onTap: onEnergyTap,
                semanticHint: 'Indicar tu nivel de energía',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.unit,
    this.onTap,
    this.semanticHint,
  });

  final Widget icon;
  final String label;
  final String value;
  final String? unit;
  final VoidCallback? onTap;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final isText = int.tryParse(value) == null;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconTheme.merge(data: const IconThemeData(size: 22), child: icon),
                const SizedBox(width: 6),
                Text(
                  label,
                  maxLines: 1,
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (isText)
                  Text(
                    value,
                    style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: 17),
                  )
                else
                  // Las estadísticas cuentan hasta su nuevo valor al cambiar.
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: double.parse(value)),
                    duration: AppMotion.duration(context, const Duration(milliseconds: 650)),
                    curve: Curves.easeOutCubic,
                    builder: (context, animated, _) => Text(
                      '${animated.round()}',
                      style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: 25),
                    ),
                  ),
                if (unit != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    unit!,
                    style: AppText.body.copyWith(color: moody.textSecondary, fontSize: 15),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      hint: semanticHint,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: content,
      ),
    );
  }
}

/// Tarjeta principal "En este momento".
class NowCard extends StatelessWidget {
  const NowCard({
    super.key,
    required this.task,
    required this.onOpen,
    required this.onCheer,
    this.isCurrent = false,
  });

  final Task? task;
  final VoidCallback? onOpen;
  final VoidCallback onCheer;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = this.task;
    final cardColor = moody.isDark ? const Color(0xFF15304F) : moody.surface;
    return MoodyCard(
      key: const ValueKey('now-card'),
      color: cardColor,
      depth: 5,
      padding: const EdgeInsets.fromLTRB(18, 13, 14, 13),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 20, color: AppColors.cyan),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  task == null
                      ? 'En este momento'
                      : isCurrent
                      ? 'En este momento'
                      : 'En este momento · a continuación',
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  task?.title ?? 'Estás libre por ahora',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: 19),
                ),
              ),
              if (task != null) ...[
                const SizedBox(width: 10),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: moody.surfaceSunken.withValues(alpha: 0.7),
                    border: Border.all(color: moody.stroke),
                  ),
                  child: Icon(Icons.chevron_right_rounded, color: moody.textPrimary),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          if (task != null)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Icon(Icons.schedule_rounded, size: 20, color: moody.textSecondary),
                        ),
                      ),
                      TextSpan(text: TaskLabels.range(task)),
                    ],
                  ),
                  style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 16),
                ),
                if (task.importance != null)
                  TonalChip(
                    icon: Icons.flag_rounded,
                    label: TaskLabels.priority(task.importance),
                    color: AppColors.priority(task.importance),
                  ),
              ],
            ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final subtitle = Text(
                _subtitle(task),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(color: moody.textSecondary, fontSize: 13.5),
              );
              final cheer = _CheerButton(onTap: onCheer);
              if (constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [subtitle, const SizedBox(height: 10), Align(alignment: Alignment.centerRight, child: cheer)],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [Expanded(child: subtitle), const SizedBox(width: 10), cheer],
              );
            },
          ),
        ],
      ),
    );
  }

  static String _subtitle(Task? task) {
    if (task == null) {
      return 'Puedes descansar o escribir abajo algo que te gustaría avanzar.';
    }
    final reason = task.aiReason?.trim();
    if (reason != null && reason.isNotEmpty) return reason;
    final description = task.description?.trim();
    if (description != null && description.isNotEmpty) return description;
    return 'Un paso a la vez: concéntrate solo en esto.';
  }
}

class _CheerButton extends StatelessWidget {
  const _CheerButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.leaf.withValues(alpha: 0.12),
      shape: StadiumBorder(side: BorderSide(color: AppColors.leaf.withValues(alpha: 0.6))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LeafLogo(size: 20),
              const SizedBox(width: 6),
              Text(
                '¡Tú puedes!',
                style: AppText.pill.copyWith(
                  color: context.moody.isDark ? const Color(0xFFBDF5D9) : AppColors.leafDeep,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra "Tu progreso de hoy".
class ProgressStrip extends StatelessWidget {
  const ProgressStrip({super.key, required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final value = progress.clamp(0.0, 1.0).toDouble();
    return MoodyCard(
      radius: 20,
      depth: 3,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          const Icon(Icons.track_changes_rounded, size: 22, color: AppColors.leaf),
          const SizedBox(width: 10),
          Flexible(
            flex: 3,
            child: Text(
              'Tu progreso de hoy',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(color: moody.textSecondary, fontSize: 14),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 2,
            child: Semantics(
              value: '${(value * 100).round()}%',
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: value),
                duration: AppMotion.duration(context, const Duration(milliseconds: 900)),
                curve: Curves.easeOutCubic,
                builder: (context, animated, _) => Container(
                  height: 8,
                  decoration: AppSurfaces.sunken(context, radius: 8),
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: animated,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: AppGradients.progress,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Text(
            '${(value * 100).round()}%',
            style: AppText.pill.copyWith(color: AppColors.leaf, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

/// Fila de tarea de las listas.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.onOpen,
    required this.onToggleComplete,
    this.showDay = false,
  });

  final Task task;
  final VoidCallback onOpen;
  final VoidCallback onToggleComplete;
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final start = task.scheduledStart;
    final isEvent = task.type == TaskType.event;
    final done = task.isCompleted;
    return MoodyCard(
      key: ValueKey('task-${task.id}'),
      radius: 20,
      depth: 3,
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      onTap: onOpen,
      child: Row(
        children: [
          _CompleteControl(
            done: done,
            isEvent: isEvent,
            onTap: onToggleComplete,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: task.title,
                    children: [
                      if (task.generatedByAlgorithm)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Tooltip(
                              message: 'Horario recomendado por MoodyDo',
                              child: Icon(Icons.auto_awesome_rounded, size: 14, color: AppColors.cyan),
                            ),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(
                    fontSize: 15,
                    color: done ? moody.textMuted : moody.textPrimary,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: moody.textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 5),
                              child: Icon(Icons.schedule_rounded, size: 17, color: moody.textSecondary),
                            ),
                          ),
                          TextSpan(
                            text: start == null
                                ? (task.scheduledDate != null ? TaskLabels.day(task.scheduledDate!) : 'Sin hora')
                                : showDay
                                ? '${TaskLabels.day(start)} · ${TaskLabels.time(start)}'
                                : TaskLabels.time(start),
                          ),
                        ],
                      ),
                      style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 13.5),
                    ),
                    if (task.deadline != null && !task.isEvent && !_sameDay(task.deadline!, task.scheduledDate))
                      Tooltip(
                        message: 'Fecha límite',
                        child: Text.rich(
                          TextSpan(
                            children: [
                              const WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: EdgeInsets.only(right: 3),
                                  child: Icon(Icons.hourglass_bottom_rounded, size: 15, color: AppColors.amber),
                                ),
                              ),
                              TextSpan(text: TaskLabels.day(task.deadline!)),
                            ],
                          ),
                          style: AppText.caption.copyWith(color: AppColors.amber, fontSize: 12.5),
                        ),
                      ),
                    if (!task.isEvent && !task.hasKnownDuration && !task.isCompleted)
                      Text('Sin duración', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 12)),
                    if (task.importance != null)
                      Tooltip(
                        message: 'Prioridad ${TaskLabels.priority(task.importance).toLowerCase()}',
                        child: Icon(Icons.flag_rounded, size: 19, color: AppColors.priority(task.importance)),
                      ),
                    if (task.mood != null)
                      Tooltip(
                        message: 'Ánimo: ${TaskLabels.mood(task.mood!)}',
                        child: Icon(TaskLabels.moodIcon(task.mood), size: 19, color: moody.textSecondary),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (task.category != null && task.category!.trim().isNotEmpty) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: TonalChip(
                label: task.category!,
                color: TaskLabels.categoryColor(task.category),
              ),
            ),
          ],
          Icon(Icons.chevron_right_rounded, color: moody.textMuted),
        ],
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime? b) =>
    b != null && a.year == b.year && a.month == b.month && a.day == b.day;

class _CompleteControl extends StatelessWidget {
  const _CompleteControl({
    required this.done,
    required this.isEvent,
    required this.onTap,
  });

  final bool done;
  final bool isEvent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, const Duration(milliseconds: 280));
    final color = isEvent ? AppColors.leafDeep : AppColors.electricBlue;
    return Tooltip(
      message: done ? 'Marcar como pendiente' : 'Completar tarea',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutBack,
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: done || isEvent
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isEvent && !done
                        ? [const Color(0xFF2E9C74), const Color(0xFF16664C)]
                        : [const Color(0xFF5AA2FF), const Color(0xFF2E6FE0)],
                  )
                : null,
            color: done || isEvent ? null : color.withValues(alpha: 0.14),
            border: done || isEvent ? null : Border.all(color: color.withValues(alpha: 0.7), width: 2),
            boxShadow: [
              BoxShadow(
                color: Color.lerp(color, Colors.black, 0.55)!.withValues(alpha: done || isEvent ? 1 : 0),
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: AnimatedSwitcher(
            duration: duration,
            transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
            child: done
                ? const Icon(Icons.check_rounded, key: ValueKey('done'), color: Colors.white, size: 26)
                : isEvent
                ? const Icon(Icons.calendar_month_rounded, key: ValueKey('event'), color: Color(0xFFBDF5D9), size: 22)
                : const SizedBox(key: ValueKey('empty')),
          ),
        ),
      ),
    );
  }
}
