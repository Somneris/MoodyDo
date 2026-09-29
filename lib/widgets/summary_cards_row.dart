import 'package:flutter/material.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';

class SummaryCardsRow extends StatelessWidget {
  const SummaryCardsRow({
    super.key,
    required this.pendingCount,
    required this.mostImportant,
    required this.streakDays,
    required this.doneToday,
    required this.totalToday,
    required this.onMostImportantTap,
    required this.onTodayTap,
  });

  final int pendingCount;
  final Task? mostImportant;
  final int streakDays;
  final int doneToday;
  final int totalToday;
  final VoidCallback onMostImportantTap;
  final VoidCallback onTodayTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 6,
          child: GestureDetector(
            onTap: onMostImportantTap,
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _SparkleBadge(),
                      const SizedBox(width: 10),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: AppText.body,
                            children: [
                              const TextSpan(text: 'Tienes '),
                              TextSpan(
                                text: '$pendingCount actividades',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const TextSpan(text: ' para antes de las '),
                              const TextSpan(
                                text: '12 pm.',
                                style: TextStyle(
                                  color: AppColors.green,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('La más importante es:', style: AppText.caption),
                            const SizedBox(height: 2),
                            Text(
                              mostImportant?.title ?? 'Sin tareas',
                              style: AppText.cardTitle.copyWith(color: AppColors.blueDeep),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 5,
          child: Column(
            children: [
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department_rounded,
                        color: AppColors.flame, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$streakDays Días',
                              style: AppText.cardTitle.copyWith(fontSize: 15)),
                          const Text('Racha de enfoque', style: AppText.caption),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: onTodayTap,
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: Row(
                    children: [
                      const Icon(Icons.event_available_rounded,
                          color: AppColors.blue, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('$doneToday de $totalToday', style: AppText.cardTitle.copyWith(fontSize: 15)),
                      ),
                      const Text('Hoy', style: AppText.caption),
                      const SizedBox(width: 2),
                      const Icon(Icons.chevron_right_rounded,
                          size: 18, color: AppColors.textMuted),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SparkleBadge extends StatelessWidget {
  const _SparkleBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.blueGreen,
      ),
      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
    );
  }
}
