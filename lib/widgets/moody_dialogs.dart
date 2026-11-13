// Qué hace: Diálogos breves: finalización (sentimiento, ¿te gustó?, tiempo real),
//   qué pasó con una atrasada, energía baja, descansos y el panel pequeño de
//   energía con «¿Cómo te sientes?».
// Usado por: screens/flows.dart, screens/home_screen.dart,
//   widgets/home_components.dart
// Depende de: algorithm/algorithm_topics.dart, models/category.dart,
//   models/daily_log.dart, models/task.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/moody_badge.dart, widgets/moody_leaf.dart,
//   widgets/sheets.dart, widgets/task_fields.dart
// Notas: Solo preguntan; flows.dart aplica el resultado. La X de la finalización la
//   deshace.
import 'package:flutter/material.dart';

import '../algorithm/algorithm_topics.dart';
import '../models/daily_log.dart';

import '../models/category.dart';
import '../models/task.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_leaf.dart';
import 'moody_badge.dart';
import 'sheets.dart';
import 'task_fields.dart';

/// Marco común: esfera, mensaje breve y contenido.
class _OrbDialog extends StatelessWidget {
  const _OrbDialog({required this.message, required this.children, this.subtitle});

  final String message;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: MoodyLeaf(size: 64)),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 18),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: moody.textSecondary),
            ),
          ],
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({super.key, required this.icon, required this.color, required this.label, required this.onTap});

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: AppText.body.copyWith(color: context.moody.textPrimary))),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Respuesta a "¿Cómo te sientes para continuar?".
class FeelingResult {
  const FeelingResult(this.feedback, {this.actualMinutes, this.actualSatisfaction}) : cancelled = false;

  /// La X: no se quería completar, así que vuelve a quedar pendiente.
  const FeelingResult.cancel()
      : feedback = TaskEnergyFeedback.normal,
        actualMinutes = null,
        actualSatisfaction = null,
        cancelled = true;

  final bool cancelled;

  /// Si le gustó hacerla (escala 1–5); es opcional.
  final int? actualSatisfaction;

  final TaskEnergyFeedback feedback;

  /// Tiempo real indicado por el usuario; es opcional («No lo sé» lo deja vacío).
  final int? actualMinutes;
}

class _FeelingDialog extends StatefulWidget {
  const _FeelingDialog({required this.task});

  final Task task;

  @override
  State<_FeelingDialog> createState() => _FeelingDialogState();
}

class _FeelingDialogState extends State<_FeelingDialog> {
  int? _minutes;
  int? _liked;

  void _answer(TaskEnergyFeedback feedback) =>
      Navigator.pop(context, FeelingResult(feedback, actualMinutes: _minutes, actualSatisfaction: _liked));

  Future<void> _pickMinutes() async {
    final picked = await showDurationDialog(context, minutes: _minutes ?? widget.task.durationMinutes);
    if (picked == null || !mounted) return;
    setState(() => _minutes = picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = widget.task;
    final estimated = task.durationMinutes;
    final label = AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w700);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 12, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 40),
              const Spacer(),
              const MoodyLeaf(size: 56, mood: LeafMood.good),
              const Spacer(),
              IconButton(
                key: const ValueKey('feeling-cancel'),
                tooltip: task.isEvent ? 'No asistí' : 'No la completé',
                onPressed: () => Navigator.pop(context, const FeelingResult.cancel()),
                icon: Icon(Icons.close_rounded, color: moody.textMuted),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  task.isEvent ? 'Asististe a «${task.title}»' : '¡Bien hecho! «${task.title}» está lista',
                  key: const ValueKey('feeling-message'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: AppColors.leafDeep, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  '¿Cómo te sientes para continuar?',
                  textAlign: TextAlign.center,
                  style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 18),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final (key, feedback, icon, color, text) in const [
                      ('feeling-good', TaskEnergyFeedback.good, Icons.sentiment_very_satisfied_rounded, AppColors.leafDeep, 'Con energía'),
                      ('feeling-same', TaskEnergyFeedback.normal, Icons.sentiment_neutral_rounded, AppColors.electricBlue, 'Igual'),
                      ('feeling-tired', TaskEnergyFeedback.tired, Icons.sentiment_dissatisfied_rounded, AppColors.flame, 'Cansado'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Material(
                            color: color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              key: ValueKey(key),
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _answer(feedback),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                                child: Column(
                                  children: [
                                    Icon(icon, color: color, size: 30),
                                    const SizedBox(height: 4),
                                    Text(
                                      text,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Elegir cómo te sientes guarda la respuesta. Lo de abajo es opcional y se elige antes.',
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5),
                ),
                const SizedBox(height: 12),
                Text(task.isEvent ? '¿Te gustó?' : '¿Te gustó hacerla?', textAlign: TextAlign.center, style: label),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    for (final (score, text) in const [(5, 'Sí'), (3, 'Más o menos'), (1, 'No')])
                      ChoiceChip(
                        key: ValueKey('liked-$score'),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        label: Text(text),
                        selected: _liked == score,
                        onSelected: (selected) => setState(() => _liked = selected ? score : null),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('¿Cuánto te tomó?', textAlign: TextAlign.center, style: label),
                const SizedBox(height: 6),
                Center(
                  child: ActionChip(
                    key: const ValueKey('actual-duration'),
                    avatar: const Icon(Icons.timer_outlined, size: 18),
                    label: Text(
                      _minutes == null
                          ? 'No lo sé'
                          : '${formatDuration(_minutes!)}${_minutes == estimated ? ' (lo previsto)' : ''}',
                    ),
                    onPressed: _pickMinutes,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<FeelingResult?> showFeelingDialog(BuildContext context, Task task) =>
    showMoodyDialog<FeelingResult>(context, maxWidth: 420, builder: (_) => _FeelingDialog(task: task));

/// "¿Llegaste a realizarla?". Si ya se había reagendado, lo recuerda sin culpar.
Future<OverdueAnswer?> showOverdueDialog(BuildContext context, Task task) =>
    showMoodyDialog<OverdueAnswer>(
      context,
      maxWidth: 420,
      builder: (dialogContext) => _OrbDialog(
        message: '¿Llegaste a realizarla?',
        subtitle: task.reagendaCount > 0
            ? 'Ya la habías movido antes. Decide lo que hoy te sirva.'
            : task.title,
        children: [
          _ChoiceButton(
            key: const ValueKey('overdue-done'),
            icon: Icons.check_circle_rounded,
            color: AppColors.leafDeep,
            label: 'Sí, la hice, pero olvidé marcarla',
            onTap: () => Navigator.pop(dialogContext, OverdueAnswer.done),
          ),
          _ChoiceButton(
            key: const ValueKey('overdue-not-done'),
            icon: Icons.event_repeat_rounded,
            color: AppColors.electricBlue,
            label: 'No la hice, quiero reagendarla',
            onTap: () => Navigator.pop(dialogContext, OverdueAnswer.notDone),
          ),
          _ChoiceButton(
            key: const ValueKey('overdue-cancel'),
            icon: Icons.cancel_rounded,
            color: AppColors.moodNeutral,
            label: 'Ya no necesito hacerla, quiero cancelarla',
            onTap: () => Navigator.pop(dialogContext, OverdueAnswer.cancelled),
          ),
          const Center(child: MoodyBadge(topic: AlgorithmTopic.overdue)),
        ],
      ),
    );

/// Qué hacer si está muy cansado y quedan tareas exigentes.
enum SlowDownChoice { rest, reorganize }

Future<SlowDownChoice?> showSlowDownDialog(BuildContext context, Task next) =>
    showMoodyDialog<SlowDownChoice>(
      context,
      maxWidth: 420,
      builder: (dialogContext) => _OrbDialog(
        message: '¿Bajamos el ritmo?',
        subtitle: 'Aún tienes «${next.title}», que pide bastante energía.',
        children: [
          _ChoiceButton(
            key: const ValueKey('slow-rest'),
            icon: Icons.self_improvement_rounded,
            color: AppColors.leafDeep,
            label: 'Tomar un descanso',
            onTap: () => Navigator.pop(dialogContext, SlowDownChoice.rest),
          ),
          _ChoiceButton(
            key: const ValueKey('slow-reorganize'),
            icon: Icons.event_repeat_rounded,
            color: AppColors.electricBlue,
            label: 'Buscarle otro momento',
            onTap: () => Navigator.pop(dialogContext, SlowDownChoice.reorganize),
          ),
          TextButton(
            key: const ValueKey('slow-continue'),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Sigo como voy'),
          ),
        ],
      ),
    );

/// "Tu energía estimada parece baja". Se pregunta una sola vez por día.
Future<TaskEnergyFeedback?> showLowEnergyDialog(BuildContext context) =>
    showMoodyDialog<TaskEnergyFeedback>(
      context,
      maxWidth: 420,
      builder: (dialogContext) => _OrbDialog(
        message: 'Tu energía estimada parece baja. ¿Cómo te sientes ahora?',
        children: [
          _ChoiceButton(
            key: const ValueKey('low-good'),
            icon: Icons.sentiment_satisfied_rounded,
            color: AppColors.leafDeep,
            label: 'Estoy bien',
            onTap: () => Navigator.pop(dialogContext, TaskEnergyFeedback.good),
          ),
          _ChoiceButton(
            key: const ValueKey('low-some'),
            icon: Icons.sentiment_neutral_rounded,
            color: AppColors.amber,
            label: 'Estoy algo cansado',
            onTap: () => Navigator.pop(dialogContext, TaskEnergyFeedback.normal),
          ),
          _ChoiceButton(
            key: const ValueKey('low-very'),
            icon: Icons.sentiment_dissatisfied_rounded,
            color: AppColors.flame,
            label: 'Estoy muy cansado',
            onTap: () => Navigator.pop(dialogContext, TaskEnergyFeedback.tired),
          ),
        ],
      ),
    );

/// Qué eligió el usuario en el panel de energía.
enum EnergyPanelAction { report }

class RestChoice {
  const RestChoice(this.kind, this.minutes);

  final RestKind kind;
  final int minutes;
}

/// "¿Cómo te sientes?": el ánimo y el pequeño ajuste de energía que implica.
class FeelChoice {
  const FeelChoice(this.mood, this.delta);

  final DailyMood mood;
  final double delta;
}

/// Opciones de ánimo con su ajuste de energía, de mejor a peor.
const kFeelings = [
  (DailyMood.great, 'Genial', Icons.sentiment_very_satisfied_rounded, 10.0),
  (DailyMood.good, 'Bien', Icons.sentiment_satisfied_alt_rounded, 5.0),
  (DailyMood.neutral, 'Normal', Icons.sentiment_neutral_rounded, 0.0),
  (DailyMood.low, 'Bajo', Icons.sentiment_dissatisfied_rounded, -5.0),
  (DailyMood.stressed, 'Estresado', Icons.sentiment_very_dissatisfied_rounded, -5.0),
  (DailyMood.tired, 'Cansado', Icons.bedtime_rounded, -10.0),
];

/// Color de un nivel de energía: verde, amarillo o rojo.
Color energyColor(double? energy) {
  if (energy == null) return AppColors.moodNeutral;
  if (energy >= 60) return AppColors.leaf;
  if (energy >= 35) return AppColors.amber;
  return AppColors.red;
}

/// Panel pequeño de energía, bajo la barra del Home.
class _EnergyPanel extends StatefulWidget {
  const _EnergyPanel({required this.energy});

  final double? energy;

  @override
  State<_EnergyPanel> createState() => _EnergyPanelState();
}

class _EnergyPanelState extends State<_EnergyPanel> {
  RestKind? _kind;
  bool _resting = false;
  bool _info = false;

  static const _labels = {
    RestKind.sleep: 'Dormí',
    RestKind.nap: 'Siesta',
    RestKind.pause: 'Pausa',
  };

  static const _minutes = {
    RestKind.sleep: [240, 360, 420, 480, 540],
    RestKind.nap: [15, 20, 30, 45, 60, 90],
    RestKind.pause: [5, 10, 15, 20, 30],
  };

  String _duration(int minutes) => minutes >= 60
      ? '${minutes ~/ 60} h${minutes % 60 == 0 ? '' : ' ${minutes % 60} min'}'
      : '$minutes min';

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final energy = widget.energy;
    final color = energyColor(energy);
    final kind = _kind;
    return Material(
      key: const ValueKey('energy-panel'),
      color: moody.surface,
      elevation: 10,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: color),
                const SizedBox(width: 4),
                Text(
                  energy == null ? 'Sin datos' : '${energy.round()} %',
                  key: const ValueKey('energy-panel-value'),
                  style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: 24),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('de energía estimada', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textSecondary)),
                ),
                const MoodyBadge(topic: AlgorithmTopic.energy, compact: true),
                IconButton(
                  key: const ValueKey('energy-info'),
                  tooltip: 'Cómo se estima',
                  onPressed: () => setState(() => _info = !_info),
                  icon: Icon(Icons.info_outline_rounded, color: moody.textMuted, size: 20),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(value: (energy ?? 0) / 100, minHeight: 8, color: color, backgroundColor: moody.surfaceSunken),
              ),
            ),
            if (_info)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 8, 0),
                child: Text(
                  'Parte de tus horas de sueño, baja con el paso del día y con el esfuerzo de lo que completas, y sube con tus descansos. '
                  'Lo que me digas aquí la corrige.',
                  key: const ValueKey('energy-explanation'),
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
                ),
              ),
            const SizedBox(height: 12),
            Text('¿Cómo te sientes?', style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (mood, label, icon, delta) in kFeelings)
                  ActionChip(
                    key: ValueKey('feel-${mood.name}'),
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(icon, size: 16),
                    label: Text(label),
                    onPressed: () => Navigator.pop(context, FeelChoice(mood, delta)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.start,
              children: [
                TextButton.icon(
                  key: const ValueKey('energy-rest'),
                  onPressed: () => setState(() => _resting = !_resting),
                  icon: const Icon(Icons.self_improvement_rounded, size: 18),
                  label: const Text('Tomar un descanso'),
                ),
                TextButton(
                  key: const ValueKey('energy-report'),
                  onPressed: () => Navigator.pop(context, EnergyPanelAction.report),
                  child: const Text('Ajustar exacto'),
                ),
              ],
            ),
            if (_resting) ...[
              Wrap(
                spacing: 6,
                children: [
                  for (final entry in _labels.entries)
                    ChoiceChip(
                      key: ValueKey('rest-${entry.key.name}'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      label: Text(entry.value),
                      selected: kind == entry.key,
                      onSelected: (_) => setState(() => _kind = entry.key),
                    ),
                ],
              ),
              if (kind != null) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final minutes in _minutes[kind]!)
                      ActionChip(
                        key: ValueKey('rest-minutes-$minutes'),
                        visualDensity: VisualDensity.compact,
                        label: Text(_duration(minutes)),
                        onPressed: () => Navigator.pop(context, RestChoice(kind, minutes)),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Abre el panel de energía bajo el encabezado, sin oscurecer la pantalla.
/// Devuelve [EnergyPanelAction.report], un [RestChoice], un [FeelChoice] o
/// `null`.
Future<Object?> showEnergyPanel(BuildContext context, double? energy) => showGeneralDialog<Object>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Cerrar',
  barrierColor: Colors.black.withValues(alpha: 0.08),
  transitionDuration: AppMotion.duration(context, const Duration(milliseconds: 220)),
  pageBuilder: (dialogContext, _, _) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 64, 16, 0),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 380), child: _EnergyPanel(energy: energy)),
      ),
    ),
  ),
  transitionBuilder: (context, animation, _, child) => FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween(begin: const Offset(0, -0.04), end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  ),
);
