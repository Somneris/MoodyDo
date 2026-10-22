import 'package:flutter/material.dart';

import '../algorithm/agenda_replanner.dart';
import '../algorithm/schedule_recommendation_engine.dart';
import '../models/task.dart';
import '../services/haptics.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Abre una hoja inferior con el estilo de MoodyDo, limitada en ancho en
/// pantallas grandes y desplazable con el teclado abierto.
Future<T?> showMoodySheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: isDismissible,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (sheetContext) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
      ),
      child: builder(sheetContext),
    ),
  ),
);

/// Estructura común de las hojas: título, cuerpo desplazable y acciones.
class SheetScaffold extends StatelessWidget {
  const SheetScaffold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.actions = const [],
    this.icon,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 12, 6),
          child: Row(
            children: [
              if (icon != null) ...[
                IconBubble(icon: icon!, color: AppColors.cyan, size: 38),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.caption.copyWith(color: moody.textSecondary)),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.close_rounded, color: moody.textSecondary),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
        if (actions.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: actions,
              ),
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Energía
// -----------------------------------------------------------------------------

class EnergySheet extends StatefulWidget {
  const EnergySheet({super.key, this.initial});

  final double? initial;

  @override
  State<EnergySheet> createState() => _EnergySheetState();
}

class _EnergySheetState extends State<EnergySheet> {
  late double _value = widget.initial?.roundToDouble() ?? 50;

  String get _label => switch (_value) {
    >= 80 => 'Con mucha energía',
    >= 60 => 'Bien',
    >= 40 => 'Normal',
    >= 20 => 'Algo cansado',
    _ => 'Agotado',
  };

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SheetScaffold(
      title: '¿Cómo está tu energía ahora?',
      subtitle: 'Se usa para estimar qué horarios te convienen.',
      icon: Icons.bolt_rounded,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            Haptics.light();
            Navigator.pop(context, _value);
          },
          child: const Text('Guardar nivel'),
        ),
      ],
      children: [
        const SizedBox(height: 8),
        Center(
          child: Text(
            '${_value.round()}%',
            style: AppText.metric.copyWith(fontSize: 44, color: moody.textPrimary),
          ),
        ),
        Center(
          child: Text(_label, style: AppText.body.copyWith(color: AppColors.leaf)),
        ),
        Slider(
          key: const ValueKey('energy-slider'),
          value: _value,
          min: 0,
          max: 100,
          divisions: 20,
          label: '${_value.round()}%',
          onChanged: (value) => setState(() => _value = value),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Retroalimentación posterior a la tarea
// -----------------------------------------------------------------------------

class FeedbackResult {
  const FeedbackResult({
    required this.outcome,
    required this.feedback,
    this.actualDurationMinutes,
    this.actualSatisfaction,
  });

  final TaskAttemptOutcome outcome;
  final TaskEnergyFeedback feedback;
  final int? actualDurationMinutes;
  final int? actualSatisfaction;
}

/// Retroalimentación breve: resultado y energía obligatorios; duración real
/// y satisfacción, opcionales. Un toque por campo.
class FeedbackSheet extends StatefulWidget {
  const FeedbackSheet({super.key, required this.task});

  final Task task;

  @override
  State<FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<FeedbackSheet> {
  TaskAttemptOutcome _outcome = TaskAttemptOutcome.completed;
  TaskEnergyFeedback? _feedback;
  late int? _duration = widget.task.durationMinutes;
  bool _durationTouched = false;
  int? _satisfaction;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Text label(String text) => Text(
      text,
      style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 13),
    );
    return SheetScaffold(
      title: '¿Cómo te fue?',
      subtitle: widget.task.title,
      icon: Icons.emoji_events_rounded,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('feedback-save'),
          onPressed: _feedback == null
              ? null
              : () => Navigator.pop(
                  context,
                  FeedbackResult(
                    outcome: _outcome,
                    feedback: _feedback!,
                    // Solo se registra si la persona la ajustó: la estimación
                    // no debe guardarse como si fuera la duración real.
                    actualDurationMinutes:
                        _outcome != TaskAttemptOutcome.postponed && _durationTouched
                        ? _duration
                        : null,
                    actualSatisfaction: _satisfaction,
                  ),
                ),
          child: const Text('Guardar'),
        ),
      ],
      children: [
        label('Resultado'),
        const SizedBox(height: 8),
        SegmentedButton<TaskAttemptOutcome>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: TaskAttemptOutcome.completed,
              label: Text('Completada'),
              icon: Icon(Icons.check_rounded),
            ),
            ButtonSegment(
              value: TaskAttemptOutcome.postponed,
              label: Text('Posponer'),
              icon: Icon(Icons.update_rounded),
            ),
            ButtonSegment(
              value: TaskAttemptOutcome.interrupted,
              label: Text('Interrumpida'),
              icon: Icon(Icons.pause_rounded),
            ),
          ],
          selected: {_outcome},
          onSelectionChanged: (value) => setState(() => _outcome = value.first),
        ),
        const SizedBox(height: 18),
        Text(
          '¿Cómo te sentiste haciendo esta tarea?',
          style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final value in TaskEnergyFeedback.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _ChoiceTile(
                    icon: TaskLabels.feedbackIcon(value),
                    label: TaskLabels.feedback(value),
                    selected: _feedback == value,
                    color: switch (value) {
                      TaskEnergyFeedback.good => AppColors.leaf,
                      TaskEnergyFeedback.normal => AppColors.cyan,
                      TaskEnergyFeedback.tired => AppColors.amber,
                      TaskEnergyFeedback.bad => AppColors.red,
                    },
                    onTap: () => setState(() => _feedback = value),
                  ),
                ),
              ),
          ],
        ),
        if (_outcome != TaskAttemptOutcome.postponed) ...[
          const SizedBox(height: 18),
          label('Duración real (opcional)'),
          const SizedBox(height: 6),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Restar 5 minutos',
                onPressed: () => setState(() {
                  _durationTouched = true;
                  _duration = ((_duration ?? 30) - 5).clamp(5, 600);
                }),
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    _duration == null ? '—' : '$_duration min',
                    style: AppText.cardTitle.copyWith(color: moody.textPrimary),
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Sumar 5 minutos',
                onPressed: () => setState(() {
                  _durationTouched = true;
                  _duration = ((_duration ?? 25) + 5).clamp(5, 600);
                }),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          label('Satisfacción (opcional)'),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: 'Satisfacción $i de 5',
                  onPressed: () => setState(() => _satisfaction = _satisfaction == i ? null : i),
                  icon: Icon(
                    (_satisfaction ?? 0) >= i ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: (_satisfaction ?? 0) >= i ? AppColors.amber : moody.textMuted,
                    size: 30,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.2) : moody.surfaceSunken,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? color : Colors.transparent, width: 1.5),
          ),
          child: Column(
            children: [
              Icon(icon, color: selected ? color : moody.textSecondary, size: 26),
              const SizedBox(height: 4),
              Text(
                label,
                style: AppText.caption.copyWith(color: selected ? moody.textPrimary : moody.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Replanificación
// -----------------------------------------------------------------------------

/// Muestra el antes/después de cada cambio. Nada se aplica sin confirmar; si
/// la propuesta mueve una tarea fija, el botón lo dice explícitamente.
class ReplanningSheet extends StatelessWidget {
  const ReplanningSheet({super.key, required this.proposal});

  final ReplanningProposal proposal;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    if (!proposal.isValid) {
      return SheetScaffold(
        title: 'No se puede replanificar automáticamente',
        icon: Icons.event_busy_rounded,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Entendido'),
          ),
        ],
        children: [
          Text(proposal.explanation, style: AppText.body.copyWith(color: moody.textPrimary)),
          if (proposal.validationError != null) ...[
            const SizedBox(height: 8),
            Text(
              proposal.validationError!,
              style: AppText.body.copyWith(color: moody.textSecondary),
            ),
          ],
        ],
      );
    }
    return SheetScaffold(
      title: 'Replanificación propuesta',
      icon: Icons.auto_fix_high_rounded,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: () {
            Haptics.success();
            Navigator.pop(context, true);
          },
          icon: const Icon(Icons.check_rounded),
          label: Text(proposal.movesFixedTask ? 'Autorizar y aplicar' : 'Aplicar cambios'),
        ),
      ],
      children: [
        Text(proposal.explanation, style: AppText.body.copyWith(color: moody.textPrimary)),
        const SizedBox(height: 12),
        for (final change in proposal.changes) ...[
          _ChangeCard(change: change),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ChangeCard extends StatelessWidget {
  const _ChangeCard({required this.change});

  final ReplanningChange change;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppSurfaces.sunken(context, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  change.taskTitle,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TonalChip(
                dense: true,
                icon: change.isFixed ? Icons.lock_rounded : Icons.lock_open_rounded,
                label: change.isFixed ? 'Fija' : 'Reprogramable',
                color: change.isFixed ? AppColors.red : AppColors.leaf,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _TimeBadge(label: 'Antes', time: change.formattedOld, color: moody.textMuted)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded, color: moody.textSecondary, size: 20),
              ),
              Expanded(child: _TimeBadge(label: 'Después', time: change.formattedNew, color: AppColors.leaf)),
            ],
          ),
          const SizedBox(height: 8),
          Text(change.reason, style: AppText.caption.copyWith(color: moody.textSecondary)),
          if (change.isFixed) ...[
            const SizedBox(height: 6),
            Text(
              'Es una actividad fija: solo se moverá con tu autorización.',
              style: AppText.caption.copyWith(color: AppColors.red),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeBadge extends StatelessWidget {
  const _TimeBadge({required this.label, required this.time, required this.color});

  final String label;
  final String time;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: AppSurfaces.tonal(color, radius: 12, alpha: 0.14),
      child: Column(
        children: [
          Text(label, style: AppText.caption.copyWith(color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            time,
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: context.moody.textPrimary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Recomendaciones de horario
// -----------------------------------------------------------------------------

/// Hasta tres alternativas comparables: rol, puntuación, explicación y
/// factores. La propuesta del usuario imposible se muestra sin botón.
class RecommendationSheet extends StatefulWidget {
  const RecommendationSheet({
    super.key,
    required this.task,
    required this.compute,
  });

  final Task task;
  final List<ScheduleRecommendation> Function() compute;

  @override
  State<RecommendationSheet> createState() => _RecommendationSheetState();
}

class _RecommendationSheetState extends State<RecommendationSheet> {
  List<ScheduleRecommendation>? _options;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run() {
    setState(() {
      _options = null;
      _error = null;
    });
    // Se difiere un fotograma para mostrar el estado de carga.
    Future<void>.delayed(Duration.zero, () {
      if (!mounted) return;
      try {
        final options = widget.compute();
        setState(() => _options = options);
      } catch (error) {
        setState(() => _error = error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final options = _options;
    return SheetScaffold(
      title: 'Horarios recomendados',
      subtitle: widget.task.title,
      icon: Icons.auto_awesome_rounded,
      children: [
        if (_error != null)
          EmptyState(
            icon: Icons.error_outline_rounded,
            color: AppColors.red,
            title: 'No se pudieron calcular las opciones.',
            actionLabel: 'Reintentar',
            onAction: _run,
          )
        else if (options == null)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (options.isEmpty)
          const EmptyState(
            icon: Icons.event_busy_rounded,
            title: 'No hay espacios viables',
            message:
                'No encontramos horarios libres dentro de tu disponibilidad en los próximos 14 días. Revisa tu disponibilidad o elige una hora manualmente.',
          )
        else ...[
          Text(
            'Compara y elige. Nada se agenda hasta que confirmes.',
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
          const SizedBox(height: 12),
          for (final option in options) ...[
            _RecommendationCard(option: option),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.option});

  final ScheduleRecommendation option;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final roleColor = switch (option.role) {
      RecommendationRole.best => AppColors.leaf,
      RecommendationRole.alternative => AppColors.blue,
      RecommendationRole.userProposal => AppColors.amber,
    };
    final score = option.breakdown.score;
    final start = option.slot.start;
    final b = option.breakdown;
    final factors = <(String, double)>[
      ('Prioridad', b.priority),
      ('Energía', b.energyCompatibility),
      ('Urgencia', b.urgency),
      ('Satisfacción', b.satisfaction),
      ('Preferencias', b.preferences),
      if (b.temporalIntent != 50 || option.isUserProposal) ('Hora deseada', b.temporalIntent),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppSurfaces.raised(
        context,
        radius: 20,
        depth: 3,
        outlined: true,
        color: option.isBest ? Color.alphaBlend(AppColors.leaf.withValues(alpha: 0.06), moody.surfaceRaised) : moody.surfaceRaised,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TonalChip(
                label: option.roleLabel,
                color: roleColor,
                dense: true,
                icon: option.isBest ? Icons.star_rounded : null,
              ),
              const Spacer(),
              if (option.isSelectable)
                Text(
                  '${score.round()}/100',
                  style: AppText.pill.copyWith(color: roleColor, fontSize: 15),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${TaskLabels.day(start)} · ${TaskLabels.time(start)} – ${TaskLabels.time(option.slot.end)}',
            style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 18),
          ),
          if (option.isSelectable) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: score / 100,
                minHeight: 6,
                backgroundColor: moody.surfaceSunken,
                color: roleColor,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(option.explanation, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: 13.5)),
          if (option.userProposalAdjusted && option.originalUserProposal != null) ...[
            const SizedBox(height: 4),
            Text(
              'Pediste ${TaskLabels.time(option.originalUserProposal!.start)}; esa franja está ocupada.',
              style: AppText.caption.copyWith(color: AppColors.amber),
            ),
          ],
          if (option.isSelectable) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (name, value) in factors)
                  Tooltip(
                    message: '$name: ${value.round()} de 100',
                    child: TonalChip(
                      dense: true,
                      label: '$name ${value.round()}',
                      color: value >= 70
                          ? AppColors.leaf
                          : value >= 45
                          ? AppColors.cyan
                          : AppColors.moodNeutral,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: option.isBest
                    ? FilledButton.styleFrom(
                        backgroundColor: AppColors.leafDeep,
                      )
                    : null,
                onPressed: () {
                  Haptics.light();
                  Navigator.of(context).pop(option);
                },
                child: const Text('Elegir este horario'),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.block_rounded, size: 16, color: AppColors.red),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'No se puede elegir: está fuera de tu disponibilidad, ya pasó o choca con tu agenda.',
                    style: AppText.caption.copyWith(color: AppColors.red),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
