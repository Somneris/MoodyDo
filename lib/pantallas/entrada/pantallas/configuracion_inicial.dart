// Qué hace: 13 · Configuración inicial (Q1–Q5): Moody pregunta el nombre, las
//   prioridades, el sueño, las franjas y las rutinas.
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart
// Depende de: algoritmo/reglas_de_categorias.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/medir_alto.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   modelos/categoria.dart, modelos/perfil.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/componentes/editor_de_rutina.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/entrada/pantallas/tutorial.dart, servicios/formato_de_hora.dart,
//   servicios/vibracion.dart, paquete provider
import '../../../comun/componentes/medir_alto.dart';
import '../../../comun/diseno/superficies.dart';
import '../../cuenta/componentes/editor_de_rutina.dart';
import 'package:flutter/material.dart';

import '../../../comun/diseno/luz_de_fondo.dart';

import '../../../comun/componentes/esfera_moody.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../algoritmo/reglas_de_categorias.dart';
import '../../../modelos/categoria.dart';
import '../../../modelos/perfil.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../cuenta/componentes/editor_de_categorias.dart';
import '../../cuenta/componentes/lista_de_rutinas.dart';
import '../../cuenta/componentes/editor_de_sueno_y_franjas.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import 'tutorial.dart';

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

  /// Márgenes de sueño (acostarse y levantarse).
  SleepWindow sleep = sleepAt(bedMinute: 23 * 60, wakeMinute: 7 * 60);

  /// Horas habituales (mitad de cada margen), en minutos del día.
  int get bedMinute => sleep.bedMinute;
  int get wakeMinute => sleep.wakeMinute;
  Set<ProductivePeriod> productive = {};

  /// Actividades fijas. Sin horas impuestas: las escribe el usuario, o las omite.
  List<EditableRange> routines = [];

  OnboardingAnswers();

  /// Precarga desde un perfil existente (repetir la configuración).
  factory OnboardingAnswers.fromProfile(UserProfile profile) {
    final answers = OnboardingAnswers();
    if (profile.categories.isNotEmpty) answers.categories = profile.categories;
    final sleep = profile.sleepWindow;
    if (sleep != null) answers.sleep = sleep;
    answers.productive = {...profile.productivePeriods};
    answers.routines = [
      for (final routine in profile.fixedRoutines) EditableRange.from(routine.timeRange, name: routine.name, icon: routine.icon),
    ];
    return answers;
  }

  /// Horas de sueño (con las horas habituales).
  double get sleepHours => sleep.midHours;


  /// Construye el perfil. Conserva lo que no se pregunta (historial, etc.).
  UserProfile toProfile(UserProfile base) => base.copyWith(
    categories: categories,
    sleepWindow: sleep,
    productivePeriods: productive,
    fixedRoutines: [
      for (final routine in routines)
        FixedRoutine(name: routine.name.trim().isEmpty ? 'Rutina' : routine.name.trim(), timeRange: routine.toRange(), icon: routine.icon),
    ],
    questionnaire: {
      'categorias': CategoryRules.active(categories).map((c) => '${c.name} ${c.sharePercent} %').join(', '),
      'acuesta': '${TimeFormat.clockMinutes(sleep.bedtimeEarliest)}–${TimeFormat.clockMinutes(sleep.bedtimeLatest)}',
      'levanta': '${TimeFormat.clockMinutes(sleep.wakeEarliest)}–${TimeFormat.clockMinutes(sleep.wakeLatest)}',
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

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _questions = 5;
  late final OnboardingAnswers _answers = OnboardingAnswers.fromProfile(context.read<AppController>().profile);
  late final _nameField = TextEditingController(text: context.read<AppController>().displayName ?? '');

  int _step = 0;
  bool _forward = true;

  /// Lo que miden la esfera con «1 de 5» y la pregunta.
  double _top = 0;
  double _head = 0;

  void _measure(double height) {
    if (mounted && height != _head) setState(() => _head = height);
  }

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
    });
  }

  /// Si una franja de rendimiento cae en el sueño, se pregunta qué corregir.
  Future<void> _checkPeriods() async {
    final choice = await askPeriodConflict(context, _answers.productive, _answers.sleep);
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
      });
    }
    await wait(500);
    if (!mounted) return;
    Haptics.success();
    setState(() {
      _configured = true;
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
    return Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: _configured ? StageTone.green : StageTone.blue,
        band: _preparing ? 1 : DesignSizes.sessionBand,
        // La luz llega hasta el último texto blanco.
        cover: _preparing || _head == 0 ? null : MediaQuery.paddingOf(context).top + _top + _head,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  MeasureHeight(
                    onChanged: (height) {
                      if (mounted && height != _top) setState(() => _top = height);
                    },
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
                            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 28),
                          )
                        else if (widget.editing && !_preparing)
                          IconButton(
                            tooltip: 'Cerrar',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.close_rounded, color: Colors.white),
                          )
                        else
                          const SizedBox(width: 48),
                        // Q1–Q5: «1 de 5» y la esfera preguntando, como las sesiones.
                        Expanded(
                          child: Center(
                            child: MoodyOrb(
                              mood: _configured ? OrbMood.done : (_preparing ? OrbMood.think : OrbMood.ask),
                              size: context.px(_preparing ? 90 : 58),
                              onBand: !moody.isDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                  if (!_preparing)
                    Padding(
                      padding: EdgeInsets.only(top: context.px(8)),
                      child: Text(
                        '${_step + 1} de $_questions',
                        key: const ValueKey('onboarding-step'),
                        style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .82), fontWeight: FontWeight.w800, letterSpacing: context.px(.76), fontSize: context.px(DesignSizes.questionEyebrow)),
                      ),
                    ),
                      ],
                    ),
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
    });
    return switch (_step) {
      0 => _Question(
        onHead: _measure,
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
        onHead: _measure,
        title: '¿Qué es lo más importante para ti?',
        why: 'Arrastra para ordenar tus categorías por prioridad. Compararé ese orden con lo que realmente haces.',
        onPrimary: CategoryRules.validate(a.categories) == null ? () => _go(2) : null,
        hint: CategoryRules.active(a.categories).length < CategoryRules.minActive
            ? 'Necesito al menos ${CategoryRules.minActive} categorías para continuar: con menos no puedo comparar a qué le dedicas tu tiempo.'
            : null,
        children: [
          CategoryOrderEditor(
            allowBelow: true,
            categories: a.categories,
            onChanged: (next) => update(() => a.categories = next),
          ),
        ],
      ),
      2 => _Question(
        onHead: _measure,
        title: '¿Cómo es tu descanso?',
        why: 'Planifico solo cuando estás despierto.',
        onPrimary: a.sleepHours < 3 || a.sleepHours > 14 ? null : () => _go(3),
        children: [
          SleepTimesEditor(
            sleep: a.sleep,
            onChanged: (sleep) => update(() => a.sleep = sleep),
          ),
        ],
      ),
      3 => _Question(
        onHead: _measure,
        title: '¿Cuándo rindes más?',
        why: 'Dejo ahí lo más exigente. Elige hasta ${UserProfile.maxProductivePeriods}.',
        onPrimary: _checkPeriods,
        children: [
          PeriodPicker(
            selected: a.productive,
            onChanged: (next) => update(() => a.productive = next),
          ),
        ],
      ),
      _ => _Question(
        onHead: _measure,
        title: '¿Tienes actividades fijas?',
        why: 'Clases, trabajo, almuerzo… Nunca recomendaré nada encima de ellas.',
        primaryLabel: a.routines.isEmpty ? 'Omitir y preparar' : 'Preparar mi perfil',
        onPrimary: _prepare,
        secondary: MoodyButton.secondary(
          key: const ValueKey('range-add'),
          label: a.routines.isEmpty ? 'Añadir una actividad' : 'Añadir otra',
          onPressed: () async {
            final result = await showRangeEditor(context);
            if (result?.range case final range?) update(() => a.routines.add(range));
          },
        ),
        footer: _prepError,
        children: [
          RangeListEditor(
            ranges: a.routines,
            withName: true,
            showAdd: false,
            emptyLabel: 'Aún no hay ninguna.',
            onChanged: () => update(() {}),
          ),
          SizedBox(height: context.px(10)),
          Container(
            key: const ValueKey('routines-note'),
            padding: context.pad(12, 10, 12, 10),
            decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
            child: Text(
              'Por ejemplo: almuerzo, clases, trabajo, gimnasio o el tiempo en el bus. Puedes cambiarlas cuando quieras en Tu cuenta › Rutinas.',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11), height: 1.4),
            ),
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
              style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), fontWeight: FontWeight.w800),
            ),
          ),
          SizedBox(height: context.px(16)),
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
                  Icon(Icons.check_circle_rounded, color: Colors.white),
                  SizedBox(width: 6),
                  Text('Todo configurado', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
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
    this.hint,
    this.secondary,
    this.onHead,
  });

  /// Por qué no se puede seguir, o qué hace falta.
  final String? hint;

  /// Otro botón, encima del principal.
  final Widget? secondary;

  /// Lo que mide la pregunta, para la luz.
  final ValueChanged<double>? onHead;
  final String title;

  /// Para qué se usa el dato, en una línea.
  final String? why;
  final List<Widget> children;
  final VoidCallback? onPrimary;
  final String primaryLabel;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        MeasureHeight(
          onChanged: (height) => onHead?.call(height),
          child: Padding(
            padding: context.pad(16, 4, 16, 0),
            child: Column(
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppText.headline.copyWith(fontSize: context.px(DesignSizes.question), color: Colors.white, fontWeight: FontWeight.w700, height: 1.24),
                ),
                if (why != null) ...[
                  SizedBox(height: context.px(5)),
                  Text(
                    why!,
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .92), fontSize: context.px(DesignSizes.questionDetail)),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: context.pad(16, 12, 16, 12),
            child: Column(
              children: [
                ...children,
                for (final (text, color) in [(hint, AppColors.amber), (footer, AppColors.red)])
                  if (text != null)
                    Container(
                      margin: EdgeInsets.only(top: context.px(10)),
                      padding: context.pad(10, 8, 10, 8),
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(color.withValues(alpha: .14), MoodySurface.card(context)),
                        borderRadius: BorderRadius.circular(context.px(13)),
                      ),
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: context.moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(10)),
                      ),
                    ),
              ],
            ),
          ),
        ),
        Padding(
          padding: context.pad(13, 0, 13, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (secondary != null) ...[secondary!, SizedBox(height: context.px(7))],
              MoodyButton(key: const ValueKey('onboarding-primary'), label: primaryLabel, onPressed: onPrimary),
            ],
          ),
        ),
      ],
    );
  }
}
