// Qué hace: Configuración inicial: nombre, categorías con porcentajes exactos,
//   sueño, rendimiento y rutinas; luego la preparación del perfil y el tutorial.
// Usado por: screens/profile_screen.dart, screens/session_gate.dart
// Depende de: algorithm/category_rules.dart, models/category.dart,
//   models/user_profile.dart, screens/tutorial_screen.dart, services/haptics.dart,
//   services/time_format.dart, state/app_controller.dart, theme/app_theme.dart,
//   widgets/ambient_background.dart, widgets/category_share_editor.dart,
//   widgets/moody_leaf.dart, widgets/routine_editor.dart, widgets/task_fields.dart,
//   widgets/ui_kit.dart, paquete provider
// Notas: Al repetirla se conservan el historial y la memoria. Avisa si una franja
//   de rendimiento cae en el sueño.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/category_rules.dart';
import '../models/category.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_background.dart';
import '../widgets/category_share_editor.dart';
import '../widgets/moody_leaf.dart';
import '../widgets/routine_editor.dart';
import '../widgets/task_fields.dart' show showTimeDialog;
import '../widgets/ui_kit.dart';
import 'tutorial_screen.dart';

/// Configuración inicial: solo lo que el algoritmo usa, una pregunta por
/// pantalla y con su para qué en una línea. Al terminar se guarda, se muestra
/// lo guardado paso a paso y empieza el tutorial.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.editing = false});

  /// Repetir la configuración desde Perfil (se cierra al terminar, sin tutorial).
  final bool editing;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

/// Respuestas de la configuración y su conversión al perfil.
class OnboardingAnswers {
  List<CategoryPreference> categories = CategoryRules.defaults();

  /// Horas habituales de acostarse y levantarse, en minutos del día.
  int bedMinute = 23 * 60;
  int wakeMinute = 7 * 60;
  Set<ProductivePeriod> productive = {};

  /// Actividades fijas. Sin horas impuestas: las escribe el usuario, o las omite.
  List<EditableRange> routines = [];

  OnboardingAnswers();

  /// Precarga desde un perfil existente (repetir la configuración).
  factory OnboardingAnswers.fromProfile(UserProfile profile) {
    final answers = OnboardingAnswers();
    if (profile.categories.isNotEmpty) answers.categories = profile.categories;
    final sleep = profile.sleepWindow;
    if (sleep != null) {
      answers
        ..bedMinute = sleep.bedMinute
        ..wakeMinute = sleep.wakeMinute;
    }
    answers.productive = {...profile.productivePeriods};
    answers.routines = [
      for (final routine in profile.fixedRoutines) EditableRange.from(routine.timeRange, name: routine.name),
    ];
    return answers;
  }

  SleepWindow get sleep => SleepWindow(
    bedtimeEarliest: bedMinute,
    bedtimeLatest: bedMinute,
    wakeEarliest: wakeMinute,
    wakeLatest: wakeMinute,
  );

  /// Horas de sueño.
  double get sleepHours => ((wakeMinute - bedMinute) % (24 * 60)) / 60;

  /// Franjas elegidas que caen sobre todo (más de la mitad) en el sueño.
  List<ProductivePeriod> get periodsInSleep => [
    for (final period in ProductivePeriod.values)
      if (productive.contains(period) &&
          [for (var hour = period.startHour; hour < period.endHour; hour++) hour * 60 + 30].where(sleep.sleepsAt).length * 2 >
              period.endHour - period.startHour)
        period,
  ];

  /// Construye el perfil. Conserva lo que no se pregunta (historial, etc.).
  UserProfile toProfile(UserProfile base) => base.copyWith(
    categories: categories,
    sleepWindow: sleep,
    productivePeriods: productive,
    fixedRoutines: [
      for (final routine in routines)
        FixedRoutine(name: routine.name.trim().isEmpty ? 'Rutina' : routine.name.trim(), timeRange: routine.toRange()),
    ],
    questionnaire: {
      'categorias': CategoryRules.active(categories).map((c) => '${c.name} ${c.sharePercent} %').join(', '),
      'acuesta': TimeFormat.clockMinutes(bedMinute),
      'levanta': TimeFormat.clockMinutes(wakeMinute),
      'franjas': productive.isEmpty ? 'Sin responder' : productive.map((p) => p.label).join(', '),
      'rutinas': routines.isEmpty
          ? 'Ninguna'
          : routines.map((r) => '${r.name} (${r.daysLabel}, ${r.hoursLabel})').join('; '),
    },
  );

  String? get validationError {
    final categoryError = CategoryRules.validate(categories);
    if (categoryError != null) return categoryError;
    if (sleepHours < 3 || sleepHours > 14) return 'Revisa tus horas de sueño: deben dejar entre 3 y 14 horas de descanso.';
    return null;
  }
}

/// Horario de una franja, para mostrarlo junto a su nombre.
String periodHours(ProductivePeriod period) =>
    '${TimeFormat.clockMinutes(period.startHour * 60)} – ${TimeFormat.clockMinutes((period.endHour % 24) * 60)}';

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _questions = 5;
  late final OnboardingAnswers _answers = OnboardingAnswers.fromProfile(context.read<AppController>().profile);
  late final _nameField = TextEditingController(text: context.read<AppController>().displayName ?? '');

  int _step = 0;
  int _pulse = 0;
  bool _forward = true;

  // Preparación: muestra lo que realmente se acaba de guardar.
  bool _preparing = false;
  bool _saved = false;
  int _revealed = 0;
  bool _configured = false;
  bool _tutorial = false;
  String? _prepError;

  @override
  void dispose() {
    _nameField.dispose();
    super.dispose();
  }

  void _go(int step) {
    Haptics.selection();
    setState(() {
      _forward = step > _step;
      _step = step;
      _pulse++;
    });
  }

  /// Si una franja de rendimiento cae en el sueño, se pregunta qué corregir.
  Future<void> _checkPeriods() async {
    final clash = _answers.periodsInSleep;
    if (clash.isEmpty) {
      _go(4);
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('period-conflict'),
        title: const Text('Esto no coincide'),
        content: Text(
          '${clash.map((p) => '${p.label} (${periodHours(p)})').join(' y ')} cae en tu horario de sueño '
          '(${TimeFormat.clockMinutes(_answers.bedMinute)} a ${TimeFormat.clockMinutes(_answers.wakeMinute)}). ¿Quieres corregirlo?',
        ),
        actions: [
          TextButton(key: const ValueKey('conflict-keep'), onPressed: () => Navigator.pop(context, 'keep'), child: const Text('Así está bien')),
          TextButton(key: const ValueKey('conflict-fix-sleep'), onPressed: () => Navigator.pop(context, 'sleep'), child: const Text('Ajustar sueño')),
          FilledButton(key: const ValueKey('conflict-fix-periods'), onPressed: () => Navigator.pop(context, 'periods'), child: const Text('Cambiar franjas')),
        ],
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'keep':
        _go(4);
      case 'sleep':
        _go(2);
      default:
        break;
    }
  }

  /// Lo guardado, en orden, para mostrar cómo se carga cada parte.
  List<(IconData, String, String)> _savedItems() {
    final a = _answers;
    return [
      (Icons.donut_large_rounded, 'Tus categorías', CategoryRules.active(a.categories).map((c) => '${c.name} ${c.sharePercent} %').join(' · ')),
      (
        Icons.bedtime_rounded,
        'Tu descanso y tu energía',
        'Duermes unas ${a.sleepHours.toStringAsFixed(a.sleepHours % 1 == 0 ? 0 : 1)} h. Planificaré de ${TimeFormat.clockMinutes(a.wakeMinute)} a ${TimeFormat.clockMinutes(a.bedMinute)}.',
      ),
      (Icons.insights_rounded, 'Cuándo rindes más', a.productive.isEmpty ? 'Lo iré viendo contigo' : a.productive.map((p) => p.label).join(' · ')),
      (Icons.repeat_rounded, 'Tus rutinas', a.routines.isEmpty ? 'Ninguna por ahora' : a.routines.map((r) => r.name).join(' · ')),
    ];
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
      _saved = false;
      _revealed = 0;
      _prepError = null;
      _pulse++;
    });
    // Se guarda primero: lo que aparece después ya está guardado de verdad.
    controller.beginOnboardingFinish();
    final name = _nameField.text.trim();
    if (name.isNotEmpty && name != controller.displayName) await controller.setDisplayName(name);
    final result = await controller.completeOnboarding(_answers.toProfile(controller.profile));
    if (!mounted) return;
    if (!result.ok) {
      controller.endOnboardingFinish();
      setState(() {
        _preparing = false;
        _prepError = '${result.message} Revisa el almacenamiento del dispositivo e inténtalo de nuevo.';
      });
      return;
    }
    final animate = !MediaQuery.disableAnimationsOf(context);
    Future<void> wait(int milliseconds) => animate ? Future<void>.delayed(Duration(milliseconds: milliseconds)) : Future<void>.value();
    setState(() => _saved = true);
    for (var i = 1; i <= _savedItems().length; i++) {
      await wait(520);
      if (!mounted) return;
      Haptics.selection();
      setState(() {
        _revealed = i;
        _pulse++;
      });
    }
    await wait(500);
    if (!mounted) return;
    Haptics.success();
    setState(() {
      _configured = true;
      _pulse++;
    });
    await wait(900);
    if (!mounted) return;
    if (widget.editing) {
      controller.endOnboardingFinish();
      if (navigator.canPop()) navigator.pop();
      return;
    }
    setState(() => _tutorial = true);
  }

  void _finishTutorial() => context.read<AppController>().endOnboardingFinish();

  @override
  Widget build(BuildContext context) {
    if (_tutorial) return TutorialScreen(onDone: _finishTutorial);
    final moody = context.moody;
    final progress = (_step / _questions).clamp(0.0, 1.0);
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
                        else if (widget.editing && !_preparing)
                          IconButton(
                            tooltip: 'Cerrar',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: Icon(Icons.close_rounded, color: moody.textSecondary),
                          )
                        else
                          const SizedBox(width: 48),
                        Expanded(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: _preparing ? 1 : progress),
                            duration: AppMotion.duration(context, const Duration(milliseconds: 400)),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) => ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: value,
                                minHeight: 5,
                                backgroundColor: moody.surfaceSunken,
                                color: AppColors.leaf,
                                semanticsLabel: 'Progreso de la configuración',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                  MoodyLeaf(
                    size: _preparing ? 130 : (_step == 0 ? 140 : 84),
                    mood: _configured ? LeafMood.good : LeafMood.calm,
                    thinking: _preparing && !_configured,
                    pulseToken: _pulse,
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: AppMotion.duration(context, const Duration(milliseconds: 360)),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, ?current],
                      ),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        final incoming = child.key == ValueKey(_preparing ? -1 : _step);
                        final dx = (incoming == _forward) ? 0.12 : -0.12;
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey(_preparing ? -1 : _step),
                        child: _preparing ? _preparation(context, moody) : _page(context),
                      ),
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
    final moody = context.moody;
    void update(VoidCallback change) => setState(() {
      change();
      _pulse++;
    });
    return switch (_step) {
      0 => _Question(
        title: '¿Cómo quieres que te llame?',
        why: 'Para hablarte por tu nombre.',
        primaryLabel: 'Empezar',
        onPrimary: () => _go(1),
        children: [
          TextField(
            key: const ValueKey('onboarding-name'),
            controller: _nameField,
            textCapitalization: TextCapitalization.words,
            textAlign: TextAlign.center,
            style: AppText.sectionTitle.copyWith(color: moody.textPrimary),
            decoration: const InputDecoration(hintText: 'Tu nombre (opcional)'),
          ),
        ],
      ),
      1 => _Question(
        title: '¿Cómo quieres repartir tu tiempo?',
        why: 'Compararé lo que quieres con lo que realmente haces.',
        onPrimary: CategoryRules.validate(a.categories) == null ? () => _go(2) : null,
        children: [
          CategoryShareEditor(
            categories: a.categories,
            onChanged: (next) => update(() => a.categories = next),
          ),
        ],
      ),
      2 => _Question(
        title: '¿Cómo es tu descanso?',
        why: 'Estimo tu energía con él y planifico solo cuando estás despierto.',
        onPrimary: () => _go(3),
        children: [
          Row(
            children: [
              Expanded(
                child: _TimeTile(
                  key: const ValueKey('sleep-bed'),
                  icon: Icons.bedtime_rounded,
                  label: 'Me acuesto',
                  minute: a.bedMinute,
                  onPick: (minute) => update(() => a.bedMinute = minute),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TimeTile(
                  key: const ValueKey('sleep-wake'),
                  icon: Icons.wb_sunny_rounded,
                  label: 'Me levanto',
                  minute: a.wakeMinute,
                  onPick: (minute) => update(() => a.wakeMinute = minute),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Duermes unas ${a.sleepHours.toStringAsFixed(a.sleepHours % 1 == 0 ? 0 : 1)} h.',
            key: const ValueKey('sleep-hours'),
            style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'Te propondré actividades de ${TimeFormat.clockMinutes(a.wakeMinute)} a ${TimeFormat.clockMinutes(a.bedMinute)}.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
          if (a.validationError != null && CategoryRules.validate(a.categories) == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(a.validationError!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
            ),
        ],
      ),
      3 => _Question(
        title: '¿Cuándo rindes más?',
        why: 'Dejo ahí lo más exigente. Elige hasta ${UserProfile.maxProductivePeriods}.',
        onPrimary: _checkPeriods,
        children: [
          for (final period in ProductivePeriod.values)
            _Option(
              key: ValueKey('period-${period.name}'),
              label: period.label,
              detail: periodHours(period),
              icon: switch (period) {
                ProductivePeriod.earlyMorning => Icons.wb_twilight_rounded,
                ProductivePeriod.morning => Icons.light_mode_rounded,
                ProductivePeriod.afterNoon => Icons.wb_sunny_rounded,
                ProductivePeriod.afternoon => Icons.sunny_snowing,
                ProductivePeriod.night => Icons.nightlight_round,
                ProductivePeriod.lateNight => Icons.bedtime_rounded,
              },
              selected: a.productive.contains(period),
              onTap: () => update(() {
                if (a.productive.contains(period)) {
                  a.productive.remove(period);
                } else if (a.productive.length < UserProfile.maxProductivePeriods) {
                  a.productive.add(period);
                }
              }),
            ),
        ],
      ),
      _ => _Question(
        title: '¿Tienes actividades fijas?',
        why: 'Clases, trabajo, almuerzo… Nunca recomendaré nada encima de ellas.',
        primaryLabel: a.routines.isEmpty ? 'Omitir y preparar' : 'Preparar mi perfil',
        onPrimary: _prepare,
        footer: _prepError,
        children: [
          RangeListEditor(
            ranges: a.routines,
            withName: true,
            addLabel: a.routines.isEmpty ? 'Añadir una actividad' : 'Añadir otra',
            emptyLabel: 'Aún no hay ninguna.',
            onChanged: () => update(() {}),
          ),
        ],
      ),
    };
  }

  /// Cada parte guardada aparece cargando y luego confirmada.
  Widget _preparation(BuildContext context, MoodyColors moody) {
    final items = _savedItems();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 300)),
            child: Text(
              _configured ? 'Tu perfil está listo' : 'Preparando tu perfil…',
              key: ValueKey(_configured),
              textAlign: TextAlign.center,
              style: AppText.sectionTitle.copyWith(color: moody.textPrimary),
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < items.length; i++)
            _LoadingItem(
              key: ValueKey('saved-$i'),
              icon: items[i].$1,
              title: items[i].$2,
              detail: items[i].$3,
              done: _saved && i < _revealed,
              visible: _saved && i <= _revealed,
            ),
          if (_configured)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Row(
                key: ValueKey('onboarding-configured'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded, color: AppColors.leaf),
                  SizedBox(width: 6),
                  Text('Todo configurado'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Hora elegida con una ventana pequeña.
class _TimeTile extends StatelessWidget {
  const _TimeTile({super.key, required this.icon, required this.label, required this.minute, required this.onPick});

  final IconData icon;
  final String label;
  final int minute;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return MoodyCard(
      depth: 2,
      padding: const EdgeInsets.symmetric(vertical: 14),
      onTap: () async {
        final picked = await showTimeDialog(context, title: label, hour: minute ~/ 60, minute: minute % 60);
        final time = picked?.time;
        if (time != null) onPick(time.hour * 60 + time.minute);
      },
      child: Column(
        children: [
          Icon(icon, color: AppColors.electricBlue),
          const SizedBox(height: 4),
          Text(label, style: AppText.caption.copyWith(color: moody.textSecondary)),
          Text(TimeFormat.clockMinutes(minute), style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: 24)),
        ],
      ),
    );
  }
}

/// Parte del perfil que aparece, se carga y queda confirmada.
class _LoadingItem extends StatelessWidget {
  const _LoadingItem({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.done,
    required this.visible,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool done;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 320));
    return AnimatedOpacity(
      duration: duration,
      opacity: visible ? 1 : 0,
      child: AnimatedSlide(
        duration: duration,
        curve: Curves.easeOutCubic,
        offset: visible ? Offset.zero : const Offset(0, 0.2),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: AppSurfaces.raised(context, radius: 16, depth: 2),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.electricBlue),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
                    Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: duration,
                child: done
                    ? const Icon(Icons.check_circle_rounded, key: ValueKey('done'), size: 20, color: AppColors.leaf)
                    : const SizedBox.square(
                        key: ValueKey('loading'),
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, value: null),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.title,
    required this.children,
    this.why,
    this.onPrimary,
    this.primaryLabel = 'Continuar',
    this.footer,
  });

  final String title;

  /// Para qué se usa el dato, en una línea.
  final String? why;
  final List<Widget> children;
  final VoidCallback? onPrimary;
  final String primaryLabel;
  final String? footer;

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
                Text(title, textAlign: TextAlign.center, style: AppText.headline.copyWith(fontSize: 22, color: moody.textPrimary)),
                if (why != null) ...[
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(
                      children: [
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(right: 5),
                            child: Icon(Icons.info_outline_rounded, size: 15, color: AppColors.electricBlue),
                          ),
                        ),
                        TextSpan(text: why),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: moody.textSecondary),
                  ),
                ],
                const SizedBox(height: 18),
                ...children,
                if (footer != null) ...[
                  const SizedBox(height: 10),
                  Text(footer!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
          child: SizedBox(width: double.infinity, child: PrimaryButton(label: primaryLabel, onPressed: onPrimary)),
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({super.key, required this.label, required this.detail, required this.icon, required this.selected, required this.onTap});

  final String label;
  final String detail;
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: selected ? AppColors.leaf.withValues(alpha: 0.14) : moody.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? AppColors.leaf : moody.stroke, width: selected ? 1.5 : 1),
            ),
            child: Row(
              children: [
                Icon(icon, color: selected ? AppColors.leaf : moody.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: AppText.body.copyWith(color: moody.textPrimary)),
                      Text(detail, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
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
