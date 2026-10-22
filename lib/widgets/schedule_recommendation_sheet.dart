import 'package:flutter/material.dart';

import '../algorithm/available_slot_generator.dart';
import '../algorithm/schedule_recommendation_engine.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';

class ScheduleRecommendationSheet extends StatefulWidget {
  const ScheduleRecommendationSheet({
    super.key,
    required this.task,
    required this.profile,
    required this.agenda,
    required this.now,
    required this.engine,
    this.energyState,
  });

  final Task task;
  final UserProfile profile;
  final List<Task> agenda;
  final DateTime now;
  final ScheduleRecommendationEngine engine;
  final EnergyState? energyState;

  @override
  State<ScheduleRecommendationSheet> createState() =>
      _ScheduleRecommendationSheetState();
}

class _ScheduleRecommendationSheetState
    extends State<ScheduleRecommendationSheet> {
  List<ScheduleRecommendation>? _recommendations;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  Future<void> _calculate() async {
    try {
      await Future<void>.delayed(Duration.zero);
      final recommendations = widget.engine.recommend(
        task: widget.task,
        profile: widget.profile,
        agenda: widget.agenda,
        now: widget.now,
        energyState: widget.energyState,
      );
      if (mounted) setState(() => _recommendations = recommendations);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 16, 18, 16 + bottomInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Horarios recomendados',
                      style: AppText.cardTitle,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(widget.task.title, style: AppText.caption),
              const SizedBox(height: 12),
              Expanded(child: _buildBody()),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 32),
            const SizedBox(height: 8),
            const Text('No se pudieron calcular los horarios.'),
            TextButton.icon(
              onPressed: () => setState(() {
                _error = null;
                _recommendations = null;
                _calculate();
              }),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }
    final recommendations = _recommendations;
    if (recommendations == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (recommendations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.event_busy_rounded,
                size: 34,
                color: AppColors.blueDeep,
              ),
              SizedBox(height: 10),
              Text(
                'No encontramos horarios que cumplan tus criterios.',
                textAlign: TextAlign.center,
                style: AppText.cardTitle,
              ),
              SizedBox(height: 6),
              Text(
                'Revisa la duración, el deadline y tu disponibilidad en Perfil.',
                textAlign: TextAlign.center,
                style: AppText.body,
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: recommendations.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _RecommendationCard(
        recommendation: recommendations[index],
        onSelect: () => Navigator.of(context).pop(recommendations[index]),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.onSelect,
  });

  final ScheduleRecommendation recommendation;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final score = recommendation.breakdown;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _formatRange(recommendation.slot),
                    style: AppText.cardTitle,
                  ),
                ),
                Text(
                  '${score.score.round()}',
                  key: ValueKey('recommendation-score-${score.score}'),
                  style: AppText.headline.copyWith(
                    fontSize: 24,
                    color: AppColors.greenDeep,
                  ),
                ),
                const Text('/100', style: AppText.caption),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              '${recommendation.slot.availableMinutes} min · '
              '${recommendation.explanation}',
              style: AppText.body,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                _Factor(label: 'Prioridad', score: score.priority),
                _Factor(label: 'Energía', score: score.energyCompatibility),
                _Factor(label: 'Urgencia', score: score.urgency),
                _Factor(label: 'Satisfacción', score: score.satisfaction),
                _Factor(label: 'Preferencias', score: score.preferences),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onSelect,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Elegir este horario'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatRange(AvailableSlot slot) {
    const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final date = slot.start;
    String time(DateTime value) =>
        '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
    return '${weekdays[date.weekday - 1]} ${date.day}/${date.month} · '
        '${time(slot.start)}–${time(slot.end)}';
  }
}

class _Factor extends StatelessWidget {
  const _Factor({required this.label, required this.score});

  final String label;
  final double score;

  @override
  Widget build(BuildContext context) => Chip(
    visualDensity: VisualDensity.compact,
    label: Text('$label ${score.round()}'),
  );
}
