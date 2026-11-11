// Qué hace: Diálogos breves de la esfera: cómo te sientes tras una tarea, qué pasó
//   con una vencida, energía baja y descansos.
// Usado por: screens/flows.dart
// Depende de: models/category.dart, models/task.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/moody_leaf.dart, widgets/sheets.dart,
//   widgets/ui_kit.dart
// Notas: Solo preguntan; flows.dart aplica el resultado.
import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/task.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_leaf.dart';
import 'sheets.dart';
import 'ui_kit.dart';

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
  const FeelingResult(this.feedback, {this.actualMinutes, this.actualSatisfaction});

  /// Si le gustó hacerla (escala 1–5); es opcional.
  final int? actualSatisfaction;

  final TaskEnergyFeedback feedback;

  /// Tiempo real indicado por el usuario; es opcional.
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

  List<int> get _choices {
    final estimated = widget.task.durationMinutes;
    if (estimated == null || estimated <= 0) return const [15, 30, 45, 60, 90, 120];
    return [
      if (estimated > 15) estimated - 15,
      estimated,
      estimated + 15,
      estimated + 30,
      estimated + 60,
    ];
  }

  void _answer(TaskEnergyFeedback feedback) =>
      Navigator.pop(context, FeelingResult(feedback, actualMinutes: _minutes, actualSatisfaction: _liked));

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final estimated = widget.task.durationMinutes;
    return _OrbDialog(
      message: '¿Cómo te sientes para continuar?',
      children: [
        _ChoiceButton(
          key: const ValueKey('feeling-good'),
          icon: Icons.sentiment_very_satisfied_rounded,
          color: AppColors.leafDeep,
          label: 'Bien, tengo energía para seguir',
          onTap: () => _answer(TaskEnergyFeedback.good),
        ),
        _ChoiceButton(
          key: const ValueKey('feeling-same'),
          icon: Icons.sentiment_neutral_rounded,
          color: AppColors.electricBlue,
          label: 'Más o menos, estoy igual',
          onTap: () => _answer(TaskEnergyFeedback.normal),
        ),
        _ChoiceButton(
          key: const ValueKey('feeling-tired'),
          icon: Icons.sentiment_dissatisfied_rounded,
          color: AppColors.flame,
          label: 'Muy cansado, necesito bajar el ritmo',
          onTap: () => _answer(TaskEnergyFeedback.tired),
        ),
        const SizedBox(height: 6),
        Text(
          'Si quieres, ¿te gustó hacerla?',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: moody.textSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            for (final (score, label) in const [(5, 'Sí'), (3, 'Más o menos'), (1, 'No')])
              ChoiceChip(
                key: ValueKey('liked-$score'),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                label: Text(label),
                selected: _liked == score,
                onSelected: (selected) => setState(() => _liked = selected ? score : null),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Si quieres, ¿cuánto te tomó?',
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: moody.textSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final minutes in _choices)
              ChoiceChip(
                key: ValueKey('actual-$minutes'),
                showCheckmark: false,
                label: Text(minutes == estimated ? '$minutes min (previsto)' : '$minutes min'),
                selected: _minutes == minutes,
                onSelected: (selected) => setState(() => _minutes = selected ? minutes : null),
              ),
          ],
        ),
      ],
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

/// Panel que se abre desde el indicador de energía.
class _EnergyPanel extends StatefulWidget {
  const _EnergyPanel({required this.energy});

  final double? energy;

  @override
  State<_EnergyPanel> createState() => _EnergyPanelState();
}

class _EnergyPanelState extends State<_EnergyPanel> {
  RestKind? _kind;

  static const _labels = {
    RestKind.sleep: 'Dormí',
    RestKind.nap: 'Tomé una siesta',
    RestKind.pause: 'Hice una pausa',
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
    final kind = _kind;
    return _OrbDialog(
      message: energy == null ? 'Aún no tengo cómo estimarla' : 'Energía estimada: ${energy.round()} %',
      subtitle: 'Es una estimación para planificar; tú la corriges.',
      children: [
        PrimaryButton(
          key: const ValueKey('energy-report'),
          label: 'Decir cómo me siento',
          onPressed: () => Navigator.pop(context, EnergyPanelAction.report),
        ),
        const SizedBox(height: 14),
        Text('Registrar un descanso', textAlign: TextAlign.center, style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in _labels.entries)
              ChoiceChip(
                key: ValueKey('rest-${entry.key.name}'),
                showCheckmark: false,
                label: Text(entry.value),
                selected: kind == entry.key,
                onSelected: (_) => setState(() => _kind = entry.key),
              ),
          ],
        ),
        if (kind != null) ...[
          const SizedBox(height: 10),
          Text('¿Cuánto duró?', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final minutes in _minutes[kind]!)
                ActionChip(
                  key: ValueKey('rest-minutes-$minutes'),
                  label: Text(_duration(minutes)),
                  onPressed: () => Navigator.pop(context, RestChoice(kind, minutes)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Devuelve [EnergyPanelAction.report], un [RestChoice] o `null`.
Future<Object?> showEnergyPanel(BuildContext context, double? energy) =>
    showMoodyDialog<Object>(context, maxWidth: 420, builder: (_) => _EnergyPanel(energy: energy));
