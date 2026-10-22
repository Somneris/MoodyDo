import 'package:flutter/material.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';
import 'leaf_logo.dart';
import 'moody_orb.dart';

/// Pill flotante tipo "Ahora" / "Luego" que separa secciones de la línea
/// de tiempo del día.
class SectionPill extends StatelessWidget {
  const SectionPill({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFEAF5F1),
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Text(label, style: AppText.pill),
      ),
    );
  }
}

/// Estado "libre": cuando no hay ninguna actividad para "Ahora".
class FreeNowCard extends StatelessWidget {
  const FreeNowCard({
    super.key,
    required this.message,
    required this.encouragement,
  });

  final String message;
  final String encouragement;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 240,
      decoration: AppSurfaces.raised(context, radius: 16, depth: 3),
      padding: const EdgeInsets.fromLTRB(18, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FeaturedEyebrow(),
          const SizedBox(height: 12),
          Text('Estás libre por ahora', style: AppText.cardTitle),
          const SizedBox(height: 8),
          Text(
            message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.body.copyWith(fontSize: 13.5),
          ),
          const Spacer(),
          Align(
            alignment: Alignment.centerRight,
            child: _MoodyEncouragement(label: encouragement, compact: true),
          ),
        ],
      ),
    );
  }
}

class _FeaturedEyebrow extends StatelessWidget {
  const _FeaturedEyebrow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.auto_awesome_rounded, size: 19, color: AppColors.blue),
        const SizedBox(width: 8),
        Text(
          'En este momento',
          style: AppText.caption.copyWith(color: AppColors.blueDeep),
        ),
      ],
    );
  }
}

class _MoodyEncouragement extends StatelessWidget {
  const _MoodyEncouragement({required this.label, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compact ? 88 : 132,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F6F0),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFD1EBDF)),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 520),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.93, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: Column(
          key: ValueKey(label),
          mainAxisSize: MainAxisSize.min,
          children: [
            MoodyOrb(key: ValueKey('orb-$label'), size: compact ? 36 : 48),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(
                fontSize: compact ? 11 : 13.5,
                color: AppColors.greenDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TaskTimelineCard extends StatefulWidget {
  const TaskTimelineCard({
    super.key,
    required this.task,
    this.accentTop = AppColors.blue,
    this.accentBottom = AppColors.green,
    this.onTap,
    this.onComplete,
    this.onUndoCompletion,
    this.compact = false,
    this.featured = false,
    this.featuredEncouragement = '¡Tú puedes!',
  });

  final Task task;
  final Color accentTop;
  final Color accentBottom;
  final VoidCallback? onTap;
  final Future<void> Function(
    TaskEnergyFeedback feedback, {
    int? actualDurationMinutes,
    int? actualSatisfaction,
    TaskAttemptOutcome? outcome,
  })? onComplete;
  final VoidCallback? onUndoCompletion;
  final bool compact;
  final bool featured;
  final String featuredEncouragement;

  @override
  State<TaskTimelineCard> createState() => _TaskTimelineCardState();
}

class _TaskTimelineCardState extends State<TaskTimelineCard> {
  bool _expanded = false;
  bool _showFeedback = false;

  Future<void> _submitFeedback({
    required TaskEnergyFeedback energyFeedback,
    int? actualDurationMinutes,
    int? actualSatisfaction,
    TaskAttemptOutcome outcome = TaskAttemptOutcome.completed,
  }) async {
    await widget.onComplete?.call(
      energyFeedback,
      actualDurationMinutes: actualDurationMinutes,
      actualSatisfaction: actualSatisfaction,
      outcome: outcome,
    );
    if (mounted) setState(() => _showFeedback = false);
  }

  Widget _buildFeedbackPrompt() {
    TaskEnergyFeedback? selectedEnergy;
    int? selectedDuration;
    int? selectedSatisfaction;
    TaskAttemptOutcome selectedOutcome = TaskAttemptOutcome.completed;

    return StatefulBuilder(
      builder: (context, setDialogState) {
        return Container(
          key: ValueKey('feedback-${widget.task.id}'),
          decoration: AppSurfaces.raised(context, radius: 16, depth: 3),
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '¿Cómo te sentiste haciendo esta tarea?',
                style: AppText.cardTitle.copyWith(fontSize: 15),
              ),
              const SizedBox(height: 12),
              Text(
                'Energía:',
                style: AppText.caption.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in [
                    (TaskEnergyFeedback.good, '😊 Bien'),
                    (TaskEnergyFeedback.normal, '😐 Normal'),
                    (TaskEnergyFeedback.tired, '😓 Cansado'),
                    (TaskEnergyFeedback.bad, '😣 Mal'),
                  ])
                    OutlinedButton(
                      onPressed: () => setDialogState(() => selectedEnergy = option.$1),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.onSurface,
                        side: BorderSide(
                          color: selectedEnergy == option.$1
                              ? AppColors.greenDeep
                              : AppColors.glassBorder,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        backgroundColor: selectedEnergy == option.$1
                            ? const Color(0xFFE6F5EF)
                            : null,
                      ),
                      child: Text(option.$2),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Duración real (opcional):',
                style: AppText.caption.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final minutes in [15, 30, 45, 60, 90, 120])
                    _FeedbackChip(
                      label: '$minutes min',
                      selected: selectedDuration == minutes,
                      onTap: () => setDialogState(
                          () => selectedDuration = selectedDuration == minutes ? null : minutes),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Satisfacción (1-5, opcional):',
                style: AppText.caption.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final value in [1, 2, 3, 4, 5])
                    _FeedbackChip(
                      label: '$value',
                      selected: selectedSatisfaction == value,
                      onTap: () => setDialogState(
                          () => selectedSatisfaction = selectedSatisfaction == value ? null : value),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Resultado:',
                style: AppText.caption.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _FeedbackChip(
                    label: 'Completada',
                    selected: selectedOutcome == TaskAttemptOutcome.completed,
                    onTap: () => setDialogState(
                        () => selectedOutcome = TaskAttemptOutcome.completed),
                  ),
                  _FeedbackChip(
                    label: 'Posponer',
                    selected: selectedOutcome == TaskAttemptOutcome.postponed,
                    onTap: () => setDialogState(
                        () => selectedOutcome = TaskAttemptOutcome.postponed),
                  ),
                  _FeedbackChip(
                    label: 'Interrumpida',
                    selected: selectedOutcome == TaskAttemptOutcome.interrupted,
                    onTap: () => setDialogState(
                        () => selectedOutcome = TaskAttemptOutcome.interrupted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => setState(() => _showFeedback = false),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: selectedEnergy == null
                        ? null
                        : () => _submitFeedback(
                            energyFeedback: selectedEnergy!,
                            actualDurationMinutes: selectedDuration,
                            actualSatisfaction: selectedSatisfaction,
                            outcome: selectedOutcome,
                          ),
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  IconData get _leadingIcon {
    final t = widget.task;
    if (t.generatedByAlgorithm) return Icons.auto_awesome_rounded;
    switch (t.category) {
      case 'Deporte':
        return Icons.fitness_center_rounded;
      case 'Diseño':
        return Icons.palette_rounded;
      default:
        return t.type == TaskType.event
            ? Icons.calendar_month_rounded
            : Icons.description_rounded;
    }
  }

  String get _timeLabel {
    final t = widget.task;
    if (t.scheduledHour == null) return '';
    final start = TimeOfDay(
      hour: t.scheduledHour!,
      minute: t.scheduledMinute ?? 0,
    );
    final end = TimeOfDay.fromDateTime(
      DateTime(
        0,
        0,
        0,
        start.hour,
        start.minute,
      ).add(Duration(minutes: t.durationMinutes ?? 30)),
    );
    String fmt(TimeOfDay tod) =>
        '${tod.hour.toString().padLeft(2, '0')}:${tod.minute.toString().padLeft(2, '0')}';
    return '${fmt(start)} – ${fmt(end)}';
  }

  Color get _moodColor {
    switch (widget.task.mood) {
      case Mood.happy:
        return AppColors.moodHappy;
      case Mood.fun:
        return AppColors.moodFun;
      case Mood.tired:
      case Mood.stressed:
        return AppColors.textMuted;
      default:
        return AppColors.moodNeutral;
    }
  }

  IconData get _moodIcon {
    switch (widget.task.mood) {
      case Mood.happy:
        return Icons.sentiment_satisfied_rounded;
      case Mood.fun:
        return Icons.celebration_rounded;
      case Mood.tired:
        return Icons.bedtime_rounded;
      case Mood.stressed:
        return Icons.sentiment_dissatisfied_rounded;
      default:
        return Icons.sentiment_neutral_rounded;
    }
  }

  String get _moodLabel {
    switch (widget.task.mood) {
      case Mood.happy:
        return 'Feliz';
      case Mood.fun:
        return 'Divertido';
      case Mood.tired:
        return 'Cansado';
      case Mood.stressed:
        return 'Estresado';
      default:
        return 'Meh';
    }
  }

  String get _priorityLabel {
    switch (widget.task.importance) {
      case 3:
        return 'Alta';
      case 2:
        return 'Media';
      default:
        return 'Baja';
    }
  }

  Color get _priorityColor => switch (widget.task.importance) {
    3 => AppColors.priorityRed,
    2 => AppColors.priorityOrange,
    _ => AppColors.greenDeep,
  };

  Widget _completionControl({double size = 30}) {
    final completed = widget.task.isCompleted;
    return Tooltip(
      message: completed ? 'Marcar como pendiente' : 'Completar tarea',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: completed
              ? widget.onUndoCompletion
              : widget.onComplete == null
              ? null
              : () => setState(() => _showFeedback = true),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: completed ? AppColors.greenDeep : Colors.transparent,
              border: Border.all(
                color: completed
                    ? AppColors.greenDeep
                    : const Color(0xFFB7C6CA),
                width: 1.6,
              ),
            ),
            child: completed
                ? Icon(
                    Icons.check_rounded,
                    size: size * 0.62,
                    color: Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _buildCompactCard(Task task) {
    final category = task.category;
    return Container(
      decoration: AppSurfaces.raised(
        context,
        radius: 14,
        color: task.isCompleted
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Theme.of(context).colorScheme.surface,
        depth: 2,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: task.type == TaskType.event
                  ? const Color(0xFFE5F4EF)
                  : const Color(0xFF56A5DF),
            ),
            child: Icon(
              task.type == TaskType.event
                  ? Icons.calendar_month_rounded
                  : Icons.check_rounded,
              color: task.type == TaskType.event
                  ? AppColors.greenDeep
                  : Colors.white,
              size: 17,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(
                    fontSize: 14,
                    color: task.isCompleted
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    if (_timeLabel.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _timeLabel.split(' – ').first,
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    _Chip(
                      icon: Icons.flag_rounded,
                      color: _priorityColor,
                      label: _priorityLabel,
                    ),
                    _Chip(
                      icon: _moodIcon,
                      color: _moodColor,
                      label: 'Satisfacción: $_moodLabel',
                      outlined: true,
                    ),
                    if (category != null && category.trim().isNotEmpty)
                      _Chip(
                        icon: Icons.folder_outlined,
                        color: AppColors.blueDeep,
                        label: category,
                        outlined: true,
                      ),
                    _FlexibilityIndicator(flexibility: task.schedulingFlexibility),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          _completionControl(size: 28),
        ],
      ),
    );
  }

  Widget _buildFeaturedCard(Task task) {
    return Container(
      key: ValueKey('featured-${task.id}'),
      decoration: AppSurfaces.raised(context, radius: 16, depth: 4),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const _FeaturedEyebrow(),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.cardTitle.copyWith(
                        fontSize: 18,
                        height: 1.15,
                      ),
                    ),
                    if (task.generatedByAlgorithm &&
                        task.aiReason != null &&
                        task.aiReason!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        task.aiReason!.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        if (_timeLabel.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 14,
                                color: AppColors.greenDeep,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                _timeLabel,
                                style: AppText.caption.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        _Chip(
                          icon: Icons.flag_rounded,
                          color: _priorityColor,
                          label: _priorityLabel,
                        ),
                        _Chip(
                          icon: _moodIcon,
                          color: _moodColor,
                          label: 'Satisfacción: $_moodLabel',
                          outlined: true,
                        ),
                        if (task.category != null &&
                            task.category!.trim().isNotEmpty)
                          _Chip(
                            icon: Icons.folder_outlined,
                            color: AppColors.blueDeep,
                            label: task.category!,
                            outlined: true,
                          ),
                        _FlexibilityIndicator(flexibility: task.schedulingFlexibility),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _completionControl(size: 28),
                  const SizedBox(height: 6),
                  _MoodyEncouragement(
                    label: widget.featuredEncouragement,
                    compact: true,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: _showFeedback
                  ? _buildFeedbackPrompt()
                  : widget.featured
                  ? _buildFeaturedCard(t)
                  : widget.compact
                  ? _buildCompactCard(t)
                  : Container(
                      key: ValueKey('task-${widget.task.id}'),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE3EBEE)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0D19343A),
                            blurRadius: 14,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color.lerp(
                                      Colors.white,
                                      widget.accentTop,
                                      0.14,
                                    ),
                                  ),
                                  child: Icon(
                                    _leadingIcon,
                                    color: widget.accentTop,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              t.title,
                                              style: AppText.cardTitle.copyWith(
                                                decoration: t.isCompleted
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (t.generatedByAlgorithm) ...[
                                            const SizedBox(width: 6),
                                            _AiBadge(),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 10,
                                        runSpacing: 6,
                                        children: [
                                          if (_timeLabel.isNotEmpty)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.access_time_rounded,
                                                  size: 15,
                                                  color: AppColors.textMuted,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  _timeLabel,
                                                  style: AppText.caption,
                                                ),
                                              ],
                                            ),
                                          _Chip(
                                            icon: Icons.flag_rounded,
                                            color: _priorityColor,
                                            label: _priorityLabel,
                                          ),
                                          _Chip(
                                            icon: _moodIcon,
                                            color: _moodColor,
                                            label: 'Satisfacción: $_moodLabel',
                                            outlined: true,
                                          ),
                                          if (t.category != null &&
                                              t.category!.trim().isNotEmpty)
                                            _Chip(
                                              icon: Icons.folder_outlined,
                                              color: AppColors.blueDeep,
                                              label: t.category!,
                                              outlined: true,
                                            ),
                                          _FlexibilityIndicator(flexibility: t.schedulingFlexibility),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (t.aiReason != null)
                                  IconButton(
                                    tooltip: _expanded
                                        ? 'Ocultar recomendación'
                                        : 'Ver recomendación',
                                    onPressed: () =>
                                        setState(() => _expanded = !_expanded),
                                    icon: Icon(
                                      _expanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.chevron_right_rounded,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                _completionControl(),
                              ],
                            ),
                            if (t.description != null &&
                                t.description!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  t.description!,
                                  style: AppText.body,
                                ),
                              ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut,
                              child: (_expanded && t.aiReason != null)
                                  ? Padding(
                                      padding: const EdgeInsets.only(
                                        top: 12,
                                        left: 4,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEAF4F8),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Icon(
                                              Icons.lightbulb_rounded,
                                              color: AppColors.amber,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                t.aiReason!,
                                                style: AppText.body,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.color,
    required this.label,
    this.outlined = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: outlined
            ? Theme.of(context).colorScheme.surface
            : switch (color) {
                AppColors.priorityRed => const Color(0xFFFCEBED),
                AppColors.priorityOrange => const Color(0xFFFFF0E3),
                _ => const Color(0xFFE6F5EF),
              },
        border: outlined ? Border.all(color: color) : null,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackChip extends StatelessWidget {
  const _FeedbackChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: selected ? AppColors.greenDeep : AppColors.blueDeep,
      ),
      backgroundColor: selected
          ? const Color(0xFFD7F0E3)
          : const Color(0xFFEAF4F8),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
    );
  }
}

class _FlexibilityIndicator extends StatelessWidget {
  const _FlexibilityIndicator({required this.flexibility});

  final TaskSchedulingFlexibility flexibility;

  @override
  Widget build(BuildContext context) {
    final isFixed = flexibility == TaskSchedulingFlexibility.fixed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isFixed
            ? const Color(0xFFFCEBED)
            : const Color(0xFFE6F5EF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isFixed ? Icons.lock_rounded : Icons.lock_open_rounded,
            size: 11,
            color: isFixed ? AppColors.priorityRed : AppColors.greenDeep,
          ),
          const SizedBox(width: 3),
          Text(
            isFixed ? 'Fija' : 'Reprogramable',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isFixed ? AppColors.priorityRed : AppColors.greenDeep,
            ),
          ),
        ],
      ),
    );
  }
}

class _AiBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF4F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LeafLogo(size: 12),
          SizedBox(width: 4),
          Text(
            'Generada por IA',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.aiBadge,
            ),
          ),
        ],
      ),
    );
  }
}
