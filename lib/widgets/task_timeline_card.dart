import 'package:flutter/material.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';
import 'leaf_logo.dart';

/// Pill flotante tipo "Ahora" / "Luego" que separa secciones de la línea
/// de tiempo del día.
class SectionPill extends StatelessWidget {
  const SectionPill({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      child: GlassCard(
        borderRadius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Text(label, style: AppText.pill),
      ),
    );
  }
}

/// Estado "libre": cuando no hay ninguna actividad para "Ahora".
class FreeNowCard extends StatelessWidget {
  const FreeNowCard({super.key});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Row(
        children: const [
          LeafLogo(size: 30),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Estás libre por ahora',
              style: AppText.cardTitle,
            ),
          ),
        ],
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
  });

  final Task task;
  final Color accentTop;
  final Color accentBottom;
  final VoidCallback? onTap;

  @override
  State<TaskTimelineCard> createState() => _TaskTimelineCardState();
}

class _TaskTimelineCardState extends State<TaskTimelineCard> {
  bool _expanded = false;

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
    final start = TimeOfDay(hour: t.scheduledHour!, minute: t.scheduledMinute ?? 0);
    final end = TimeOfDay.fromDateTime(
      DateTime(0, 0, 0, start.hour, start.minute)
          .add(Duration(minutes: t.durationMinutes ?? 30)),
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
        return 'Fácil';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            GlassCard(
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
                            color: widget.accentTop.withValues(alpha: 0.14),
                          ),
                          child: Icon(_leadingIcon, color: widget.accentTop, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(t.title,
                                        style: AppText.cardTitle,
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                  if (t.generatedByAlgorithm) ...[
                                    const SizedBox(width: 6),
                                    _AiBadge(),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 6,
                                children: [
                                  if (_timeLabel.isNotEmpty)
                                    Row(mainAxisSize: MainAxisSize.min, children: [
                                      const Icon(Icons.access_time_rounded,
                                          size: 15, color: AppColors.textMuted),
                                      const SizedBox(width: 4),
                                      Text(_timeLabel, style: AppText.caption),
                                    ]),
                                  _Chip(
                                    icon: Icons.flag_rounded,
                                    color: AppColors.priorityHigh,
                                    label: _priorityLabel,
                                  ),
                                  _Chip(
                                    icon: _moodIcon,
                                    color: _moodColor,
                                    label: _moodLabel,
                                    outlined: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (t.aiReason != null)
                          GestureDetector(
                            onTap: () => setState(() => _expanded = !_expanded),
                            child: Icon(
                              _expanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.chevron_right_rounded,
                              color: AppColors.textMuted,
                            ),
                          )
                        else
                          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOut,
                      child: (_expanded && t.aiReason != null)
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12, left: 4),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.blue.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.lightbulb_rounded,
                                        color: AppColors.amber, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(t.aiReason!, style: AppText.body),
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
            // Barra de acento a la izquierda, degradado azul -> verde.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [widget.accentTop, widget.accentBottom],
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
        color: outlined ? Colors.transparent : color.withValues(alpha: 0.12),
        border: outlined ? Border.all(color: color.withValues(alpha: 0.5)) : null,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              )),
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
        color: AppColors.aiBadge.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LeafLogo(size: 12),
          SizedBox(width: 4),
          Text('Generada por IA',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.aiBadge,
              )),
        ],
      ),
    );
  }
}
