// Qué hace: Piezas de la planificación: la tarjeta de vista previa (igual a la
//   guardada), la fila de prioridad, categoría y satisfacción, los hechos con
//   iconos, las barras del puntaje, la línea del día animada y el mes compacto para
//   elegir día.
// Usado por: widgets/home_components.dart, widgets/recommendation_panel.dart,
//   widgets/task_sheets.dart
// Depende de: algorithm/plan_explainer.dart, algorithm/slot_scorer.dart,
//   models/task.dart, services/time_format.dart, theme/app_theme.dart,
//   widgets/task_fields.dart, widgets/ui_kit.dart
// Notas: Solo presentan lo que calcularon el asesor y el explicador.
import 'package:flutter/material.dart';

import '../algorithm/plan_explainer.dart';
import '../algorithm/slot_scorer.dart';
import '../models/task.dart';
import '../services/time_format.dart';
import '../theme/app_theme.dart';
import 'task_fields.dart';
import 'ui_kit.dart';

/// Bandera de prioridad, categoría y carita de satisfacción, en ese orden.
/// Es la misma fila en el Home, el panel de planificación y el detalle.
class TaskMetaRow extends StatelessWidget {
  const TaskMetaRow({super.key, required this.task, this.showCategoryName = true, this.size = 15, this.center = false});

  final Task task;
  final bool showCategoryName;
  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final satisfaction = SatisfactionLevel.of(task);
    final category = task.category;
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        if (task.importance != null) ...[
          Tooltip(
            message: 'Prioridad ${TaskLabels.priority(task.importance).toLowerCase()}',
            child: Icon(Icons.flag_rounded, size: size, color: AppColors.priority(task.importance)),
          ),
          const SizedBox(width: 6),
        ],
        if (category != null) ...[
          Icon(TaskLabels.categoryIcon(category), size: size, color: TaskLabels.categoryColor(category)),
          if (showCategoryName) ...[
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: size - 2.5),
              ),
            ),
          ],
          const SizedBox(width: 6),
        ],
        if (satisfaction != null)
          Tooltip(
            message: satisfaction.label,
            child: Icon(satisfaction.icon, size: size + 1, color: satisfaction.color),
          ),
      ],
    );
  }
}

/// Cómo se verá la actividad guardada: tipo, hora, título y su fila de datos.
class TaskPreviewCard extends StatelessWidget {
  const TaskPreviewCard({super.key, required this.task, this.start, this.end, this.highlight = false, this.badge, this.today});

  final Task task;
  final DateTime? start;
  final DateTime? end;

  /// Resaltada (la opción recomendada).
  final bool highlight;
  final String? badge;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = task.isEvent ? AppColors.electricBlue : AppColors.leafDeep;
    final from = start ?? task.scheduledStart;
    final to = end ?? task.scheduledEnd;
    final when = from == null
        ? (task.scheduledDate == null ? 'Sin fecha' : TaskLabels.day(task.scheduledDate!, today: today))
        : '${TaskLabels.day(from, today: today)} · ${TimeFormat.clock(from)}${to != null && task.hasKnownDuration ? '–${TimeFormat.clock(to)}' : ''}';
    return AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: moody.surface,
        borderRadius: BorderRadius.circular(18),
        border: highlight ? Border.all(color: AppColors.leaf, width: 1.6) : null,
        boxShadow: [
          BoxShadow(
            color: (highlight ? AppColors.leaf : Colors.black).withValues(alpha: highlight ? 0.22 : (moody.isDark ? 0.25 : 0.06)),
            blurRadius: highlight ? 18 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(width: 4, height: 40, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(task.isEvent ? Icons.event_rounded : Icons.check_circle_outline_rounded, size: 13, color: color),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        when,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.leaf.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                        child: Text(badge!, style: AppText.caption.copyWith(color: AppColors.leafDeep, fontSize: 10.5, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  task.title.isEmpty ? 'Nueva actividad' : task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                TaskMetaRow(task: task),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lista de hechos con su icono: a favor, en contra o informativo.
class ExplanationFacts extends StatelessWidget {
  const ExplanationFacts({super.key, required this.facts, this.limit});

  final List<ExplanationFact> facts;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final shown = limit == null ? facts : facts.take(limit!).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final fact in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  switch (fact.tone) {
                    FactTone.positive => Icons.check_circle_rounded,
                    FactTone.negative => Icons.error_rounded,
                    FactTone.neutral => Icons.info_rounded,
                  },
                  size: 16,
                  color: switch (fact.tone) {
                    FactTone.positive => AppColors.leafDeep,
                    FactTone.negative => AppColors.flame,
                    FactTone.neutral => moody.textMuted,
                  },
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(fact.text, style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 13))),
              ],
            ),
          ),
      ],
    );
  }
}

/// Barras del puntaje: cada criterio con su peso real y su valor.
class ScoreBars extends StatelessWidget {
  const ScoreBars({super.key, required this.breakdown, this.weights});

  final SlotScoreBreakdown breakdown;
  final SlotScoringWeights? weights;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final weights = this.weights ?? SlotScoringWeights();
    final rows = [
      ('Prioridad', weights.priority, breakdown.priority),
      ('Energía', weights.energyCompatibility, breakdown.energyCompatibility),
      ('Urgencia', weights.urgency, breakdown.urgency),
      ('Hora deseada', weights.temporalIntent, breakdown.temporalIntent),
      ('Satisfacción', weights.satisfaction, breakdown.satisfaction),
      ('Preferencias', weights.preferences, breakdown.preferences),
      ('Equilibrio', weights.categoryBalance, breakdown.categoryBalance),
    ];
    return Column(
      key: const ValueKey('score-bars'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Puntaje ${breakdown.score.round()} de 100',
          textAlign: TextAlign.center,
          style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 14),
        ),
        const SizedBox(height: 6),
        for (final (label, weight, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2.5),
            child: Row(
              children: [
                SizedBox(
                  width: 112,
                  child: Text(
                    '$label · ${(weight * 100).round()} %',
                    style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (value / 100).clamp(0.0, 1.0),
                      minHeight: 7,
                      color: value >= 65
                          ? AppColors.leaf
                          : value >= 40
                          ? AppColors.amber
                          : AppColors.flame,
                      backgroundColor: moody.surfaceSunken,
                    ),
                  ),
                ),
                SizedBox(
                  width: 30,
                  child: Text('${value.round()}', textAlign: TextAlign.right, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Línea del día animada, como en el tutorial: las actividades reales de
/// antes y después, la nueva entrando a su lugar y, si cuenta, cuánto hay al
/// día siguiente. Solo usa lo que está en la explicación.
class PlanStoryCard extends StatelessWidget {
  const PlanStoryCard({super.key, required this.task, required this.start, required this.end, required this.explanation});

  final Task task;
  final DateTime start;
  final DateTime end;
  final SlotExplanation explanation;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget row(String time, String title, Color color, {bool demanding = false, bool fresh = false}) => Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: fresh ? AppColors.leaf.withValues(alpha: 0.16) : moody.surfaceSunken,
        borderRadius: BorderRadius.circular(10),
        border: fresh ? Border.all(color: AppColors.leaf) : null,
      ),
      child: Row(
        children: [
          SizedBox(width: 44, child: Text(time, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700))),
          Container(width: 3, height: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
          ),
          if (demanding)
            const Tooltip(message: 'Exigente', child: Icon(Icons.fitness_center_rounded, size: 14, color: AppColors.flame)),
          if (fresh) const Icon(Icons.auto_awesome_rounded, size: 14, color: AppColors.leafDeep),
        ],
      ),
    );
    final before = explanation.before;
    final after = explanation.after;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 700));
    return Container(
      key: const ValueKey('plan-story'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: moody.surface, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(TaskLabels.day(start), style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          if (before != null)
            row(TimeFormat.clock(before.scheduledStart!), before.title, before.isEvent ? AppColors.electricBlue : AppColors.leafDeep, demanding: PlanExplainer.isDemanding(before)),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: duration,
            curve: Curves.easeOutBack,
            builder: (context, value, child) => Opacity(
              opacity: value.clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(40 * (1 - value), 0), child: child),
            ),
            child: row(TimeFormat.clock(start), task.title.isEmpty ? 'Nueva actividad' : task.title, AppColors.leaf, fresh: true),
          ),
          if (after != null)
            row(TimeFormat.clock(after.scheduledStart!), after.title, after.isEvent ? AppColors.electricBlue : AppColors.leafDeep, demanding: PlanExplainer.isDemanding(after)),
          if (explanation.tomorrowCount > 0) ...[
            const SizedBox(height: 6),
            Text('Al día siguiente', style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Row(
              children: [
                for (var i = 0; i < explanation.tomorrowCount.clamp(0, 8); i++)
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(color: AppColors.flame.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(4)),
                  ),
                const SizedBox(width: 4),
                Text('${explanation.tomorrowCount} actividades', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Mes compacto para elegir solo un día. Los puntos dicen cuánto hay ese día.
class PlanDayPicker extends StatelessWidget {
  const PlanDayPicker({super.key, required this.today, required this.loadOf, required this.onPick, this.weeks = 5});

  final DateTime today;
  final int Function(DateTime day) loadOf;
  final ValueChanged<DateTime> onPick;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final start = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Column(
      key: const ValueKey('plan-day-picker'),
      children: [
        Row(
          children: [
            for (final letter in letters)
              Expanded(child: Text(letter, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800))),
          ],
        ),
        const SizedBox(height: 4),
        for (var week = 0; week < weeks; week++)
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final day = DateTime(start.year, start.month, start.day + week * 7 + d);
                      final past = day.isBefore(DateTime(today.year, today.month, today.day));
                      final load = past ? 0 : loadOf(day);
                      final isToday = day.year == today.year && day.month == today.month && day.day == today.day;
                      final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
                      return InkWell(
                        key: ValueKey('plan-day-$key'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: past ? null : () => onPick(day),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                alignment: Alignment.center,
                                decoration: isToday ? const BoxDecoration(shape: BoxShape.circle, color: AppColors.electricBlue) : null,
                                child: Text(
                                  '${day.day}',
                                  style: AppText.body.copyWith(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: isToday ? Colors.white : (past ? moody.textMuted.withValues(alpha: 0.5) : moody.textPrimary),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (var i = 0; i < load.clamp(0, 4); i++)
                                    Container(
                                      width: 4,
                                      height: 4,
                                      margin: const EdgeInsets.symmetric(horizontal: 1),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: load >= 5 ? AppColors.flame : AppColors.electricBlue.withValues(alpha: 0.7),
                                      ),
                                    ),
                                  if (load == 0) const SizedBox(height: 4),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        const SizedBox(height: 4),
        Text(
          'Cada punto es una actividad; en naranja, los días cargados.',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5),
        ),
      ],
    );
  }
}
