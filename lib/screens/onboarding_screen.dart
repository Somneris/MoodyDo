// Qué hace: Cuestionario inicial con solo lo que el algoritmo usa: categorías y
//   porcentajes, sueño, franjas productivas, disponibilidad y bloques fijos.
// Usado por: screens/profile_screen.dart, screens/session_gate.dart
// Depende de: algorithm/category_rules.dart, models/category.dart,
//   models/user_profile.dart, services/haptics.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/ambient_background.dart,
//   widgets/category_share_editor.dart, widgets/moody_orb.dart,
//   widgets/ui_kit.dart, paquete provider
// Notas: Al repetirlo se conservan el historial y la memoria.
import 'dart:async';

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
import '../widgets/moody_orb.dart';
import '../widgets/routine_editor.dart';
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

/// Respuestas del cuestionario y su conversión al perfil.
class OnboardingAnswers {
  List<CategoryPreference> categories = CategoryRules.defaults();

  /// Franja en que se acuesta; pasar de 24 significa después de medianoche.
  RangeValues bedtime = const RangeValues(22, 25);
  RangeValues wake = const RangeValues(6, 9);
  Set<ProductivePeriod> productive = {};
  Set<Weekday> days = {
    Weekday.monday,
    Weekday.tuesday,
    Weekday.wednesday,
    Weekday.thursday,
    Weekday.friday,
  };
  RangeValues hours = const RangeValues(8, 20);

  /// Actividades fijas. Sin horas impuestas: las escribe el usuario, o las omite.
  List<EditableRange> routines = [];

  OnboardingAnswers();

  /// Precarga desde un perfil existente (repetir el cuestionario).
  factory OnboardingAnswers.fromProfile(UserProfile profile) {
    final answers = OnboardingAnswers();
    if (profile.categories.isNotEmpty) answers.categories = profile.categories;
    final sleep = profile.sleepWindow;
    if (sleep != null) {
      double bedHour(int minutes) => minutes / 60 < 12 ? minutes / 60 + 24 : minutes / 60;
      answers
        ..bedtime = RangeValues(bedHour(sleep.bedtimeEarliest), bedHour(sleep.bedtimeLatest))
        ..wake = RangeValues(sleep.wakeEarliest / 60, sleep.wakeLatest / 60);
    }
    answers.productive = {...profile.productivePeriods};
    if (profile.usualAvailability.isNotEmpty) {
      final first = profile.usualAvailability.first;
      answers
        ..days = {...first.weekdays}
        ..hours = RangeValues(first.startMinuteOfDay / 60, first.endMinuteOfDay / 60);
    }
    answers.routines = [
      for (final routine in profile.fixedRoutines) EditableRange.from(routine.timeRange, name: routine.name),
    ];
    return answers;
  }

  static String hourLabel(double value) {
    return TimeFormat.hour(value.round());
  }

  /// Construye el perfil. Conserva lo que el cuestionario no pregunta
  /// (historial, horas evitadas, otras rutinas, etc.).
  UserProfile toProfile(UserProfile base) {
    WeeklyTimeRange range(int startHour, int endHour) => WeeklyTimeRange(
      weekdays: days,
      startMinuteOfDay: startHour * 60,
      endMinuteOfDay: endHour * 60,
    );
    int minutes(double hour) => (hour.round() % 24) * 60;
    return base.copyWith(
      categories: categories,
      sleepWindow: SleepWindow(
        bedtimeEarliest: minutes(bedtime.start),
        bedtimeLatest: minutes(bedtime.end),
        wakeEarliest: minutes(wake.start),
        wakeLatest: minutes(wake.end),
      ),
      productivePeriods: productive,
      usualAvailability: [range(hours.start.round(), hours.end.round())],
      fixedRoutines: [
        for (final routine in routines) FixedRoutine(name: routine.name, timeRange: routine.toRange()),
      ],
      questionnaire: {
        'categorias': CategoryRules.active(categories).map((c) => '${c.name} ${c.sharePercent} %').join(', '),
        'acuesta': '${hourLabel(bedtime.start)}–${hourLabel(bedtime.end)}',
        'levanta': '${hourLabel(wake.start)}–${hourLabel(wake.end)}',
        'franjas': productive.isEmpty ? 'Sin responder' : productive.map((p) => p.label).join(', '),
        'dias': Weekday.values.where(days.contains).map((d) => TaskLabels.weekdaysShort[d.index]).join(', '),
        'horario': '${hourLabel(hours.start)}–${hourLabel(hours.end)}',
        'rutinas': routines.isEmpty
            ? 'Ninguna'
            : routines.map((r) => '${r.name} (${r.daysLabel}, ${r.hoursLabel})').join('; '),
      },
    );
  }

  String? get validationError {
    final categoryError = CategoryRules.validate(categories);
    if (categoryError != null) return categoryError;
    if (days.isEmpty) return 'Elige al menos un día disponible.';
    if (hours.end - hours.start < 1) return 'Tu horario debe durar al menos una hora.';
    return null;
  }
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _questions = 5;
  late final OnboardingAnswers _answers = OnboardingAnswers.fromProfile(
    context.read<AppController>().profile,
  );
  int _step = 0; // 0 = intro, 1.._questions = preguntas, _questions+1 = cierre
  final _nameField = TextEditingController();

  /// Una cuenta nueva ya dio su nombre al registrarse.
  late final bool _askName = context.read<AppController>().displayName == null;

  @override
  void dispose() {
    _nameField.dispose();
    super.dispose();
  }
  int _pulse = 0;
  bool _forward = true;

  // Secuencia final: muestra lo que realmente se acaba de guardar.
  bool _preparing = false;
  bool _saved = false;
  int _revealed = 0;
  bool _understood = false;
  bool _configured = false;
  String? _prepError;

  void _go(int step) {
    Haptics.selection();
    setState(() {
      _forward = step > _step;
      _step = step;
      _pulse++;
    });
  }

  /// Lo guardado, en orden, para confirmarlo uno a uno.
  List<(IconData, String, String)> _savedItems() {
    final answers = _answers;
    return [
      (
        Icons.donut_large_rounded,
        'Tu tiempo',
        CategoryRules.active(answers.categories).map((c) => '${c.name} ${c.sharePercent} %').join(' · '),
      ),
      (
        Icons.bedtime_rounded,
        'Tu descanso',
        'Te acuestas ${OnboardingAnswers.hourLabel(answers.bedtime.start)}–${OnboardingAnswers.hourLabel(answers.bedtime.end)}',
      ),
      (
        Icons.insights_rounded,
        'Cuándo rindes más',
        answers.productive.isEmpty ? 'Lo iré viendo contigo' : answers.productive.map((p) => p.label).join(' · '),
      ),
      (
        Icons.event_available_rounded,
        'Tu disponibilidad',
        '${describeDays(answers.days)}, ${OnboardingAnswers.hourLabel(answers.hours.start)}–${OnboardingAnswers.hourLabel(answers.hours.end)}',
      ),
      (
        Icons.repeat_rounded,
        'Tus rutinas',
        answers.routines.isEmpty ? 'Ninguna por ahora' : answers.routines.map((r) => r.name).join(' · '),
      ),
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
    });
    // Se guarda primero: lo que aparece después ya está guardado de verdad.
    controller.beginOnboardingFinish();
    final name = _nameField.text.trim();
    if (name.isNotEmpty) await controller.setDisplayName(name);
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
    final total = _savedItems().length;
    for (var i = 1; i <= total; i++) {
      await wait(380);
      if (!mounted) return;
      Haptics.selection();
      setState(() {
        _revealed = i;
        _pulse++;
      });
    }
    await wait(450);
    if (!mounted) return;
    setState(() {
      _understood = true;
      _pulse++;
    });
    await wait(1100);
    if (!mounted) return;
    Haptics.success();
    setState(() {
      _configured = true;
      _pulse++;
    });
    await wait(750);
    if (!mounted) return;
    controller.endOnboardingFinish();
    // Al repetirlo desde Perfil se cierra; si no, la compuerta pasa a Home.
    if (widget.editing && navigator.canPop()) navigator.pop();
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
                    size: _preparing ? 120 : (_step == 0 || _step > _questions ? 150 : 96),
                    thinking: _preparing && !_saved,
                    pulseToken: _pulse,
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
        title: widget.editing || context.read<AppController>().profile.hasCompletedOnboarding
            ? 'Actualicemos tu perfil'
            : 'Preparemos tu perfil',
        subtitle: 'Cinco preguntas rápidas para planificar a tu medida. Podrás cambiarlas cuando quieras.',
        primaryLabel: 'Empezar',
        onPrimary: () => _go(1),
        children: [
          if (_askName)
            TextField(
              key: const ValueKey('onboarding-name'),
              controller: _nameField,
              textCapitalization: TextCapitalization.words,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(hintText: '¿Cómo quieres que te llame?'),
            ),
        ],
      ),
      1 => _Question(
        title: '¿Cómo quieres repartir tu tiempo?',
        subtitle: 'Es una preferencia, no una obligación.',
        onPrimary: CategoryRules.validate(a.categories) == null ? () => _go(2) : null,
        children: [
          CategoryShareEditor(
            categories: a.categories,
            onChanged: (next) => update(() => a.categories = next),
          ),
        ],
      ),
      2 => _Question(
        title: '¿Cómo es tu descanso habitual?',
        subtitle: 'Solo nos da un punto de partida; tus reportes lo corrigen.',
        onPrimary: () => _go(3),
        children: [
          Text('Me acuesto entre', style: AppText.cardTitle.copyWith(color: context.moody.textPrimary)),
          const SizedBox(height: 6),
          _RangeCard(
            label: '${OnboardingAnswers.hourLabel(a.bedtime.start)} – ${OnboardingAnswers.hourLabel(a.bedtime.end)}',
            values: a.bedtime,
            min: 19,
            max: 30,
            onChanged: (values) => update(() => a.bedtime = values),
          ),
          const SizedBox(height: 12),
          Text('Me levanto entre', style: AppText.cardTitle.copyWith(color: context.moody.textPrimary)),
          const SizedBox(height: 6),
          _RangeCard(
            label: '${OnboardingAnswers.hourLabel(a.wake.start)} – ${OnboardingAnswers.hourLabel(a.wake.end)}',
            values: a.wake,
            min: 3,
            max: 14,
            onChanged: (values) => update(() => a.wake = values),
          ),
        ],
      ),
      3 => _Question(
        title: '¿Cuándo sueles rendir más?',
        subtitle: 'Elige hasta ${UserProfile.maxProductivePeriods} franjas.',
        onPrimary: () => _go(4),
        children: [
          for (final period in ProductivePeriod.values)
            _Option(
              label: period.label,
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
      4 => _Question(
        title: '¿Cuándo puedes dedicarte a tus actividades?',
        subtitle: 'Las recomendaciones usarán estos días y horas.',
        onPrimary: a.days.isEmpty ? null : () => _go(5),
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
          const SizedBox(height: 14),
          _RangeCard(
            label: '${OnboardingAnswers.hourLabel(a.hours.start)} – ${OnboardingAnswers.hourLabel(a.hours.end)}',
            values: a.hours,
            onChanged: (values) => update(() => a.hours = values),
          ),
        ],
      ),
      5 => _Question(
        title: '¿Tienes actividades fijas?',
        subtitle: 'Almuerzo, clases, trabajo… Nunca se usarán para recomendar. Puedes omitirlo.',
        primaryLabel: a.routines.isEmpty ? 'Omitir' : 'Continuar',
        onPrimary: () => _go(6),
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
      _ => _summary(context),
    };
  }

  Widget _summary(BuildContext context) {
    final moody = context.moody;
    final answers = _answers.toProfile(UserProfile()).questionnaire;
    const labels = {
      'categorias': 'Categorías',
      'acuesta': 'Me acuesto',
      'levanta': 'Me levanto',
      'franjas': 'Rindo más',
      'dias': 'Días',
      'horario': 'Horario',
      'rutinas': 'Bloques fijos',
    };
    if (_preparing) return _finishSequence(context, moody);
    return _Question(
      title: 'Así quedó tu perfil',
      subtitle: 'Revisa tus respuestas antes de continuar.',
      primaryLabel: 'Preparar mi perfil',
      onPrimary: _prepare,
      children: [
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
        ],
      ],
    );
  }

  /// Confirma una a una las preferencias ya guardadas y da paso a Home.
  Widget _finishSequence(BuildContext context, MoodyColors moody) {
    final items = _savedItems();
    final duration = AppMotion.duration(context, const Duration(milliseconds: 360));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: duration,
            child: Text(
              !_saved ? 'Guardando tus preferencias…' : (_understood ? '¡Ya te tengo presente!' : 'Tomando nota de lo que me contaste'),
              key: ValueKey('$_saved$_understood'),
              textAlign: TextAlign.center,
              style: AppText.sectionTitle.copyWith(color: moody.textPrimary),
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < items.length; i++)
            if (i < _revealed)
              _RevealedItem(key: ValueKey('saved-$i'), icon: items[i].$1, title: items[i].$2, detail: items[i].$3),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            child: _understood
                ? _PopIn(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Listo, ya estoy conociéndote mejor. Empecemos a planificar.',
                        key: const ValueKey('onboarding-understood'),
                        textAlign: TextAlign.center,
                        style: AppText.cardTitle.copyWith(color: AppColors.electricBlue, fontSize: 17),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            child: _configured
                ? _PopIn(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        key: const ValueKey('onboarding-configured'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_rounded, color: AppColors.leaf),
                          const SizedBox(width: 6),
                          Text('Todo configurado', style: AppText.pill.copyWith(color: AppColors.leafDeep)),
                        ],
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Aparece con un desvanecimiento y un pequeño rebote.
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
    curve: Curves.easeOutBack,
    builder: (context, value, child) => Opacity(
      opacity: value.clamp(0, 1),
      child: Transform.translate(offset: Offset(0, 12 * (1 - value)), child: child),
    ),
    child: child,
  );
}

class _RevealedItem extends StatelessWidget {
  const _RevealedItem({super.key, required this.icon, required this.title, required this.detail});

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return _PopIn(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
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
            const Icon(Icons.check_rounded, size: 18, color: AppColors.leaf),
          ],
        ),
      ),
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
              child: PrimaryButton(label: primaryLabel!, onPressed: onPrimary),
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
  const _RangeCard({
    required this.label,
    required this.values,
    required this.onChanged,
    this.min = 5,
    this.max = 24,
  });

  final String label;
  final RangeValues values;
  final ValueChanged<RangeValues> onChanged;
  final double min;
  final double max;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return MoodyCard(
      child: Column(
        children: [
          Text(label, style: AppText.metric.copyWith(fontSize: 24, color: moody.textPrimary)),
          RangeSlider(
            values: values,
            min: min,
            max: max,
            divisions: (max - min).round(),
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
