import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_background.dart';
import '../widgets/moody_orb.dart';
import '../widgets/ui_kit.dart';

/// Cuestionario inicial. Cada pregunta alimenta una variable concreta del
/// perfil que usa el algoritmo (ver [OnboardingAnswers.toProfile]).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.editing = false});

  /// Repetir el cuestionario desde Perfil (se cierra al terminar).
  final bool editing;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

/// Franjas del día usadas por las preguntas de energía.
enum DayPeriod {
  morning('Mañana', '6:00–12:00', 6, 12, Icons.wb_twilight_rounded),
  afternoon('Tarde', '12:00–18:00', 12, 18, Icons.wb_sunny_rounded),
  evening('Noche', '18:00–23:00', 18, 23, Icons.nightlight_round);

  const DayPeriod(this.label, this.hours, this.startHour, this.endHour, this.icon);

  final String label;
  final String hours;
  final int startHour;
  final int endHour;
  final IconData icon;
}

/// Respuestas del cuestionario y su conversión al perfil.
class OnboardingAnswers {
  UserContext? context;
  Set<Weekday> days = {
    Weekday.monday,
    Weekday.tuesday,
    Weekday.wednesday,
    Weekday.thursday,
    Weekday.friday,
  };
  RangeValues hours = const RangeValues(8, 20);
  Set<DayPeriod> highEnergy = {};
  Set<DayPeriod> lowEnergy = {};
  int? focusMinutes;
  bool? spreadTasks;
  int? breakMinutes;
  bool lunch = false;
  bool fixedBlock = false;
  RangeValues fixedBlockHours = const RangeValues(8, 12);

  OnboardingAnswers();

  /// Precarga desde un perfil existente (repetir el cuestionario).
  factory OnboardingAnswers.fromProfile(UserProfile profile) {
    final answers = OnboardingAnswers()..context = profile.context;
    if (profile.usualAvailability.isNotEmpty) {
      final first = profile.usualAvailability.first;
      answers
        ..days = {...first.weekdays}
        ..hours = RangeValues(first.startMinuteOfDay / 60, first.endMinuteOfDay / 60);
    }
    Set<DayPeriod> periods(List<WeeklyTimeRange> ranges) => {
      for (final period in DayPeriod.values)
        if (ranges.any((r) => r.startMinuteOfDay == period.startHour * 60)) period,
    };
    answers
      ..highEnergy = periods(profile.perceivedHighEnergyPeriods)
      ..lowEnergy = periods(profile.perceivedLowEnergyPeriods)
      ..focusMinutes = profile.preferredFocusMinutes
      ..spreadTasks = profile.taskDistributionPreferences.spreadTasksAcrossDay
      ..breakMinutes = profile.taskDistributionPreferences.preferredBreakMinutes
      ..lunch = profile.fixedRoutines.any((r) => r.name == 'Almuerzo');
    for (final routine in profile.fixedRoutines) {
      if (routine.name == 'Clases / trabajo') {
        answers
          ..fixedBlock = true
          ..fixedBlockHours = RangeValues(
            routine.timeRange.startMinuteOfDay / 60,
            routine.timeRange.endMinuteOfDay / 60,
          );
      }
    }
    return answers;
  }

  static String hourLabel(double value) {
    final hour = value.round();
    return '${hour.toString().padLeft(2, '0')}:00';
  }

  /// Construye el perfil. Conserva lo que el cuestionario no pregunta
  /// (historial, horas evitadas, otras rutinas, etc.).
  UserProfile toProfile(UserProfile base) {
    WeeklyTimeRange range(int startHour, int endHour) => WeeklyTimeRange(
      weekdays: days,
      startMinuteOfDay: startHour * 60,
      endMinuteOfDay: endHour * 60,
    );
    final routines = [
      ...base.fixedRoutines.where((r) => r.name != 'Almuerzo' && r.name != 'Clases / trabajo'),
      if (lunch) FixedRoutine(name: 'Almuerzo', timeRange: range(12, 13)),
      if (fixedBlock)
        FixedRoutine(
          name: 'Clases / trabajo',
          timeRange: range(fixedBlockHours.start.round(), fixedBlockHours.end.round()),
        ),
    ];
    final distribution = base.taskDistributionPreferences;
    return base.copyWith(
      context: context,
      usualAvailability: [range(hours.start.round(), hours.end.round())],
      perceivedHighEnergyPeriods: [for (final p in highEnergy) range(p.startHour, p.endHour)],
      perceivedLowEnergyPeriods: [for (final p in lowEnergy) range(p.startHour, p.endHour)],
      fixedRoutines: routines,
      preferredFocusMinutes: focusMinutes,
      taskDistributionPreferences: TaskDistributionPreferences(
        spreadTasksAcrossDay: spreadTasks,
        groupSimilarTasks: spreadTasks == null ? distribution.groupSimilarTasks : !spreadTasks!,
        alternateHighAndLowEffort: distribution.alternateHighAndLowEffort,
        preferredBreakMinutes: breakMinutes,
        maximumConsecutiveHighEffortTasks: distribution.maximumConsecutiveHighEffortTasks,
      ),
      questionnaire: {
        'contexto': switch (context) {
          UserContext.student => 'Estudio',
          UserContext.worker => 'Trabajo',
          UserContext.studentAndWorker => 'Estudio y trabajo',
          UserContext.other => 'Otro',
          null => 'Sin responder',
        },
        'dias': Weekday.values.where(days.contains).map((d) => TaskLabels.weekdaysShort[d.index]).join(', '),
        'horario': '${hourLabel(hours.start)}–${hourLabel(hours.end)}',
        'energia_alta': highEnergy.isEmpty ? 'Sin responder' : highEnergy.map((p) => p.label).join(', '),
        'energia_baja': lowEnergy.isEmpty ? 'Sin responder' : lowEnergy.map((p) => p.label).join(', '),
        'concentracion': focusMinutes == null ? 'Sin responder' : '$focusMinutes min',
        'organizacion': switch (spreadTasks) {
          true => 'Repartir en el día',
          false => 'Agrupar en bloques',
          null => 'Sin preferencia',
        },
        'pausa': breakMinutes == null ? 'Sin preferencia' : '$breakMinutes min',
        'rutinas': [
          if (lunch) 'Almuerzo 12:00–13:00',
          if (fixedBlock) 'Clases / trabajo ${hourLabel(fixedBlockHours.start)}–${hourLabel(fixedBlockHours.end)}',
        ].join(', ').ifEmpty('Ninguna'),
      },
    );
  }

  String? get validationError {
    if (days.isEmpty) return 'Elige al menos un día disponible.';
    if (hours.end - hours.start < 1) return 'Tu horario debe durar al menos una hora.';
    if (fixedBlock && fixedBlockHours.end - fixedBlockHours.start < 1) {
      return 'El bloque fijo debe durar al menos una hora.';
    }
    return null;
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _questions = 7;
  late final OnboardingAnswers _answers = widget.editing
      ? OnboardingAnswers.fromProfile(context.read<AppController>().profile)
      : OnboardingAnswers();
  int _step = 0; // 0 = intro, 1.._questions = preguntas, _questions+1 = cierre
  int _pulse = 0;
  bool _forward = true;

  // Secuencia final ligada al guardado real.
  bool _preparing = false;
  int _prepStage = 0;
  String? _prepError;

  void _go(int step) {
    Haptics.selection();
    setState(() {
      _forward = step > _step;
      _step = step;
      _pulse++;
    });
  }

  Future<void> _prepare() async {
    final invalid = _answers.validationError;
    if (invalid != null) {
      setState(() => _prepError = invalid);
      return;
    }
    final controller = context.read<AppController>();
    final navigator = Navigator.of(context);
    setState(() {
      _preparing = true;
      _prepStage = 0;
      _prepError = null;
    });
    final animate = !MediaQuery.disableAnimationsOf(context);
    final stages = animate
        ? () async {
            for (var i = 1; i <= 2; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 650));
              if (!mounted) return;
              setState(() => _prepStage = i);
            }
          }()
        : Future<void>.value();
    final save = controller.completeOnboarding(_answers.toProfile(controller.profile));
    final results = await Future.wait([save, stages]);
    if (!mounted) return;
    final result = results.first as ActionResult;
    if (!result.ok) {
      setState(() {
        _preparing = false;
        _prepError = '${result.message} Revisa el almacenamiento del dispositivo e inténtalo de nuevo.';
      });
      return;
    }
    Haptics.success();
    setState(() {
      _prepStage = 3;
      _pulse++;
    });
    if (animate) await Future<void>.delayed(const Duration(milliseconds: 700));
    if (widget.editing && mounted && navigator.canPop()) navigator.pop();
    // Si no se está editando, la compuerta muestra el inicio al detectar el
    // perfil completo.
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final progress = (_step / (_questions + 1)).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: moody.background,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Row(
                      children: [
                        if (_step > 0 && !_preparing)
                          IconButton(
                            tooltip: 'Atrás',
                            onPressed: () => _go(_step - 1),
                            icon: Icon(Icons.arrow_back_rounded, color: moody.textSecondary),
                          )
                        else if (widget.editing)
                          IconButton(
                            tooltip: 'Cerrar',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: Icon(Icons.close_rounded, color: moody.textSecondary),
                          )
                        else
                          const SizedBox(width: 48),
                        Expanded(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: progress),
                            duration: AppMotion.duration(context, const Duration(milliseconds: 400)),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) => ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: value,
                                minHeight: 5,
                                backgroundColor: moody.surfaceSunken,
                                color: AppColors.leaf,
                                semanticsLabel: 'Progreso del cuestionario',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                  MoodyOrb(
                    size: _step == 0 || _step > _questions ? 170 : 110,
                    thinking: _preparing && _prepStage < 3,
                    pulseToken: _pulse,
                    energy: _answers.highEnergy.isEmpty ? null : 0.8,
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: AppMotion.duration(context, const Duration(milliseconds: 380)),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        final incoming = child.key == ValueKey(_step);
                        final dx = (incoming == _forward) ? 0.12 : -0.12;
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: KeyedSubtree(key: ValueKey(_step), child: _page(context)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final a = _answers;
    void update(VoidCallback change) => setState(() {
      change();
      _pulse++;
    });
    return switch (_step) {
      0 => _Question(
        title: widget.editing ? 'Actualicemos tu perfil' : 'Preparemos tu perfil',
        subtitle:
            'Siete preguntas rápidas para que MoodyDo sepa cuándo puedes trabajar y cómo te gusta organizarte. Podrás cambiarlas en Perfil.',
        primaryLabel: 'Empezar',
        onPrimary: () => _go(1),
        children: const [],
      ),
      1 => _Question(
        title: '¿Qué ocupa la mayor parte de tu semana?',
        subtitle: 'Contextualiza tu perfil.',
        onPrimary: () => _go(2),
        children: [
          for (final (value, label, icon) in [
            (UserContext.student, 'Estudio', Icons.school_rounded),
            (UserContext.worker, 'Trabajo', Icons.work_rounded),
            (UserContext.studentAndWorker, 'Estudio y trabajo', Icons.balance_rounded),
            (UserContext.other, 'Otro', Icons.more_horiz_rounded),
          ])
            _Option(label: label, icon: icon, selected: a.context == value, onTap: () => update(() => a.context = value)),
        ],
      ),
      2 => _Question(
        title: '¿Qué días sueles tener tiempo para tus tareas?',
        subtitle: 'Las recomendaciones solo usarán estos días.',
        onPrimary: a.days.isEmpty ? null : () => _go(3),
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final day in Weekday.values)
                FilterChip(
                  label: Text(TaskLabels.weekdaysShort[day.index]),
                  selected: a.days.contains(day),
                  showCheckmark: false,
                  onSelected: (selected) => update(() => selected ? a.days.add(day) : a.days.remove(day)),
                ),
            ],
          ),
        ],
      ),
      3 => _Question(
        title: '¿En qué horario puedes dedicarte a ellas?',
        subtitle: 'Tu disponibilidad habitual en esos días.',
        onPrimary: () => _go(4),
        children: [
          _RangeCard(
            label: '${OnboardingAnswers.hourLabel(a.hours.start)} – ${OnboardingAnswers.hourLabel(a.hours.end)}',
            values: a.hours,
            onChanged: (values) => update(() => a.hours = values),
          ),
        ],
      ),
      4 => _Question(
        title: '¿Cuándo sueles tener más energía?',
        subtitle: 'Las tareas exigentes se recomendarán en esas franjas. Puedes elegir varias.',
        onPrimary: () => _go(5),
        children: [
          for (final period in DayPeriod.values)
            _Option(
              label: '${period.label} · ${period.hours}',
              icon: period.icon,
              selected: a.highEnergy.contains(period),
              onTap: () => update(() {
                a.highEnergy.contains(period) ? a.highEnergy.remove(period) : a.highEnergy.add(period);
                a.lowEnergy.remove(period);
              }),
            ),
          const SizedBox(height: 10),
          Text('¿Y cuándo menos?', style: AppText.cardTitle.copyWith(color: context.moody.textPrimary)),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final period in DayPeriod.values)
                FilterChip(
                  label: Text(period.label),
                  selected: a.lowEnergy.contains(period),
                  showCheckmark: false,
                  onSelected: (selected) => update(() {
                    selected ? a.lowEnergy.add(period) : a.lowEnergy.remove(period);
                    if (selected) a.highEnergy.remove(period);
                  }),
                ),
            ],
          ),
        ],
      ),
      5 => _Question(
        title: '¿Cuánto tiempo seguido te concentras bien?',
        subtitle: 'Se sugerirá como duración cuando una tarea no tenga una estimada.',
        onPrimary: () => _go(6),
        children: [
          for (final minutes in [25, 45, 60, 90])
            _Option(
              label: '$minutes minutos',
              icon: Icons.timer_rounded,
              selected: a.focusMinutes == minutes,
              onTap: () => update(() => a.focusMinutes = minutes),
            ),
        ],
      ),
      6 => _Question(
        title: '¿Cómo prefieres organizar tu día?',
        subtitle: 'Ajusta cómo se distribuyen las recomendaciones.',
        onPrimary: () => _go(7),
        children: [
          _Option(label: 'Repartir las tareas a lo largo del día', icon: Icons.scatter_plot_rounded, selected: a.spreadTasks == true, onTap: () => update(() => a.spreadTasks = true)),
          _Option(label: 'Agruparlas en bloques', icon: Icons.view_agenda_rounded, selected: a.spreadTasks == false, onTap: () => update(() => a.spreadTasks = false)),
          const SizedBox(height: 10),
          Text('Pausa entre tareas', style: AppText.cardTitle.copyWith(color: context.moody.textPrimary)),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final minutes in [0, 10, 15, 30])
                ChoiceChip(
                  label: Text(minutes == 0 ? 'Sin pausa' : '$minutes min'),
                  selected: a.breakMinutes == minutes,
                  onSelected: (_) => update(() => a.breakMinutes = minutes),
                ),
            ],
          ),
        ],
      ),
      7 => _Question(
        title: '¿Tienes bloques fijos que no deban usarse?',
        subtitle: 'Nunca se recomendarán tareas en ellos. Es opcional.',
        onPrimary: () => _go(8),
        children: [
          SwitchListTile(
            value: a.lunch,
            title: const Text('Almuerzo de 12:00 a 13:00'),
            onChanged: (value) => update(() => a.lunch = value),
          ),
          SwitchListTile(
            value: a.fixedBlock,
            title: const Text('Clases o trabajo en un horario fijo'),
            onChanged: (value) => update(() => a.fixedBlock = value),
          ),
          if (a.fixedBlock)
            _RangeCard(
              label: '${OnboardingAnswers.hourLabel(a.fixedBlockHours.start)} – ${OnboardingAnswers.hourLabel(a.fixedBlockHours.end)}',
              values: a.fixedBlockHours,
              onChanged: (values) => update(() => a.fixedBlockHours = values),
            ),
        ],
      ),
      _ => _summary(context),
    };
  }

  Widget _summary(BuildContext context) {
    final moody = context.moody;
    final answers = _answers.toProfile(UserProfile()).questionnaire;
    const labels = {
      'contexto': 'Contexto',
      'dias': 'Días',
      'horario': 'Horario',
      'energia_alta': 'Más energía',
      'energia_baja': 'Menos energía',
      'concentracion': 'Concentración',
      'organizacion': 'Organización',
      'pausa': 'Pausa',
      'rutinas': 'Bloques fijos',
    };
    const stages = ['Guardando tu disponibilidad', 'Calibrando tu energía', 'Preparando tus recomendaciones'];
    return _Question(
      title: _preparing || _prepStage == 3 ? 'Preparando tu perfil' : 'Así quedó tu perfil',
      subtitle: _preparing || _prepStage == 3 ? null : 'Revisa tus respuestas antes de continuar.',
      primaryLabel: _preparing ? null : 'Preparar mi perfil',
      onPrimary: _preparing || _prepStage == 3 ? null : _prepare,
      children: [
        if (_preparing || _prepStage == 3)
          for (var i = 0; i < stages.length; i++)
            AnimatedOpacity(
              duration: AppMotion.duration(context, const Duration(milliseconds: 300)),
              opacity: i <= _prepStage ? 1 : 0.35,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      i < _prepStage || _prepStage == 3 ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: i < _prepStage || _prepStage == 3 ? AppColors.leaf : moody.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(stages[i], style: AppText.body.copyWith(color: moody.textPrimary))),
                  ],
                ),
              ),
            )
        else
          MoodyCard(
            child: Column(
              children: [
                for (final entry in labels.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 112,
                          child: Text(entry.value, style: AppText.caption.copyWith(color: moody.textSecondary)),
                        ),
                        Expanded(
                          child: Text(answers[entry.key] ?? '—', style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 13.5)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (_prepError != null) ...[
          const SizedBox(height: 10),
          Text(_prepError!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
          if (!_preparing)
            TextButton(onPressed: _prepare, child: const Text('Reintentar')),
        ],
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.title,
    required this.children,
    this.subtitle,
    this.onPrimary,
    this.primaryLabel = 'Continuar',
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final VoidCallback? onPrimary;
  final String? primaryLabel;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Column(
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppText.headline.copyWith(fontSize: 22, color: moody.textPrimary),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(subtitle!, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary)),
                ],
                const SizedBox(height: 18),
                ...children,
              ],
            ),
          ),
        ),
        if (primaryLabel != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: onPrimary, child: Text(primaryLabel!)),
            ),
          ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.icon, required this.selected, required this.onTap});

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: selected ? AppColors.leaf.withValues(alpha: 0.14) : moody.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? AppColors.leaf : moody.stroke, width: selected ? 1.5 : 1),
            ),
            child: Row(
              children: [
                Icon(icon, color: selected ? AppColors.leaf : moody.textSecondary),
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: AppText.body.copyWith(color: moody.textPrimary))),
                AnimatedScale(
                  scale: selected ? 1 : 0,
                  duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                  child: const Icon(Icons.check_circle_rounded, color: AppColors.leaf, size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RangeCard extends StatelessWidget {
  const _RangeCard({required this.label, required this.values, required this.onChanged});

  final String label;
  final RangeValues values;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return MoodyCard(
      child: Column(
        children: [
          Text(label, style: AppText.metric.copyWith(fontSize: 24, color: moody.textPrimary)),
          RangeSlider(
            values: values,
            min: 5,
            max: 24,
            divisions: 19,
            labels: RangeLabels(
              OnboardingAnswers.hourLabel(values.start),
              OnboardingAnswers.hourLabel(values.end),
            ),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
