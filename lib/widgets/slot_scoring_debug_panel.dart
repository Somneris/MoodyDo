import 'package:flutter/material.dart';

import '../algorithm/available_slot_generator.dart';
import '../algorithm/slot_scorer.dart';
import '../models/energy_state.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';

class SlotScoringDebugPanel extends StatefulWidget {
  const SlotScoringDebugPanel({super.key});

  @override
  State<SlotScoringDebugPanel> createState() => _SlotScoringDebugPanelState();
}

class _SlotScoringDebugPanelState extends State<SlotScoringDebugPanel> {
  static const _generator = AvailableSlotGenerator();
  static final _scorer = SlotScorer();
  final DateTime _now = DateTime.now();
  int _importance = 2;
  int _complexity = 5;
  int _satisfaction = 3;
  int _deadlineDays = 0;
  double _energy = 30;
  Mood _mood = Mood.neutral;

  UserProfile get _profile {
    final weekdays = Weekday.values.toSet();
    return UserProfile(
      usualAvailability: [
        WeeklyTimeRange(
          weekdays: weekdays,
          startMinuteOfDay: 8 * 60,
          endMinuteOfDay: 20 * 60,
        ),
      ],
      preferredTimeRanges: [
        WeeklyTimeRange(
          weekdays: {Weekday.monday, Weekday.wednesday, Weekday.friday},
          startMinuteOfDay: 9 * 60,
          endMinuteOfDay: 12 * 60,
        ),
      ],
      avoidedTimeRanges: [
        WeeklyTimeRange(
          weekdays: {Weekday.tuesday, Weekday.thursday},
          startMinuteOfDay: 15 * 60,
          endMinuteOfDay: 18 * 60,
        ),
      ],
      taskDistributionPreferences: const TaskDistributionPreferences(
        spreadTasksAcrossDay: true,
      ),
    );
  }

  Task get _task => Task(
    id: 'scoring-debug-task',
    title: 'Tarea de prueba',
    importance: _importance,
    complexity: _complexity,
    satisfaction: _satisfaction,
    mood: _mood,
    durationMinutes: 60,
    category: 'Estudio',
    deadline: _deadlineDays == 0
        ? null
        : _now.add(Duration(days: _deadlineDays)),
  );

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final task = _task;
    final energy = EnergyState(currentEnergy: _energy, updatedAt: _now);
    final slots = _generator.generate(
      task: task,
      profile: profile,
      agenda: const [],
      now: _now,
    );

    return Material(
      color: const Color(0xFFF4F8FA),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.9,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB9C6C9),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Herramienta temporal de scoring', style: AppText.headline),
              const SizedBox(height: 4),
              const Text(
                'DEBUG · datos de muestra; no modifica ni guarda tareas reales.',
                style: AppText.caption,
              ),
              const SizedBox(height: 18),
              _integerSlider(
                key: const ValueKey('debug-priority-slider'),
                label: 'Prioridad',
                value: _importance,
                min: 1,
                max: 3,
                onChanged: (value) => setState(() => _importance = value),
              ),
              _integerSlider(
                key: const ValueKey('debug-complexity-slider'),
                label: 'Complejidad',
                value: _complexity,
                min: 1,
                max: 10,
                onChanged: (value) => setState(() => _complexity = value),
              ),
              _integerSlider(
                key: const ValueKey('debug-satisfaction-slider'),
                label: 'Satisfacción esperada (escala provisional 1–5)',
                value: _satisfaction,
                min: 1,
                max: 5,
                onChanged: (value) => setState(() => _satisfaction = value),
              ),
              _integerSlider(
                key: const ValueKey('debug-energy-slider'),
                label: 'Energía actual',
                value: _energy.round(),
                min: 0,
                max: 100,
                onChanged: (value) =>
                    setState(() => _energy = value.toDouble()),
                divisions: 20,
              ),
              Row(
                children: [
                  const Expanded(child: Text('Mood asociado a la tarea')),
                  DropdownButton<Mood>(
                    value: _mood,
                    onChanged: (value) {
                      if (value != null) setState(() => _mood = value);
                    },
                    items: Mood.values
                        .map(
                          (mood) => DropdownMenuItem(
                            value: mood,
                            child: Text(_moodLabel(mood)),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Deadline relativo'),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Sin deadline')),
                  ButtonSegment(value: 1, label: Text('1 día')),
                  ButtonSegment(value: 3, label: Text('3 días')),
                  ButtonSegment(value: 7, label: Text('7 días')),
                ],
                selected: {_deadlineDays},
                onSelectionChanged: (selection) =>
                    setState(() => _deadlineDays = selection.single),
              ),
              const SizedBox(height: 20),
              Text(
                'Ventanas factibles: ${slots.length}',
                style: AppText.cardTitle,
              ),
              const SizedBox(height: 8),
              if (slots.isEmpty)
                const Text('No hay ventanas de muestra dentro del horizonte.'),
              for (final slot in slots)
                _buildScoreCard(
                  task: task,
                  slot: slot,
                  profile: profile,
                  energy: energy,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _integerSlider({
    required Key key,
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
    int? divisions,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: $value'),
      Slider(
        key: key,
        value: value.toDouble(),
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: divisions ?? max - min,
        label: '$value',
        onChanged: (next) => onChanged(next.round()),
      ),
    ],
  );

  Widget _buildScoreCard({
    required Task task,
    required AvailableSlot slot,
    required UserProfile profile,
    required EnergyState energy,
  }) {
    final breakdown = _scorer.score(
      task: task,
      slot: slot,
      profile: profile,
      agenda: const [],
      energyState: energy,
      now: _now,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_format(slot.start)} – ${_format(slot.end)}'),
            Text('Puntuación final: ${breakdown.score.toStringAsFixed(1)}'),
            const Divider(),
            _scoreLine(
              'Prioridad',
              breakdown.priority,
              breakdown.priorityContribution,
            ),
            _scoreLine(
              'Compatibilidad energética',
              breakdown.energyCompatibility,
              breakdown.energyContribution,
            ),
            _scoreLine(
              'Urgencia',
              breakdown.urgency,
              breakdown.urgencyContribution,
            ),
            _scoreLine(
              'Satisfacción esperada',
              breakdown.satisfaction,
              breakdown.satisfactionContribution,
            ),
            _scoreLine(
              'Preferencias',
              breakdown.preferences,
              breakdown.preferencesContribution,
            ),
            if (breakdown.neutralizedInputs.isNotEmpty)
              Text(
                'Neutrales por datos no disponibles: '
                '${breakdown.neutralizedInputs.join(', ')}',
                style: AppText.caption,
              ),
          ],
        ),
      ),
    );
  }

  Widget _scoreLine(String label, double value, double contribution) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Text(
      '$label: ${value.toStringAsFixed(1)} / 100 '
      '(aporte ${contribution.toStringAsFixed(1)})',
      style: AppText.caption,
    ),
  );

  String _format(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')} '
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';

  String _moodLabel(Mood mood) => switch (mood) {
    Mood.happy => 'Feliz',
    Mood.neutral => 'Neutral',
    Mood.fun => 'Divertido',
    Mood.tired => 'Cansado',
    Mood.stressed => 'Estresado',
  };
}
