// Qué hace: 13 · Configuración inicial (Q1–Q5): Moody pregunta el nombre, las
//   prioridades, el sueño, las franjas y las rutinas.
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/entrada/pantallas/puerta_de_entrada.dart
// Depende de: algoritmo/choques_de_rutinas.dart,
//   algoritmo/reglas_de_categorias.dart, comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/medir_alto.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujo_de_rutinas.dart,
//   estado/controlador_de_la_app.dart, modelos/categoria.dart, modelos/perfil.dart,
//   modelos/rutina.dart, pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/entrada/pantallas/tutorial.dart, servicios/formato_de_hora.dart,
//   servicios/vibracion.dart, paquete provider
import '../../../algoritmo/choques_de_rutinas.dart';
import '../../../comun/navegacion/flujo_de_rutinas.dart';
import '../../../modelos/rutina.dart';
import '../../crear/componentes/barra_de_crear.dart';
import '../../../comun/componentes/cambio_rodante.dart';
import '../../../comun/componentes/medir_alto.dart';
import '../../../comun/diseno/superficies.dart';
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
  List<Routine> routines = [];

  OnboardingAnswers();

  /// Precarga desde un perfil existente (repetir la configuración).
  factory OnboardingAnswers.fromProfile(UserProfile profile) {
    final answers = OnboardingAnswers();
    if (profile.categories.isNotEmpty) answers.categories = profile.categories;
    final sleep = profile.sleepWindow;
    if (sleep != null) answers.sleep = sleep;
    answers.productive = {...profile.productivePeriods};
    answers.routines = [...profile.routines];
    return answers;
  }

  /// Horas de sueño (con las horas habituales).
  double get sleepHours => sleep.midHours;


  /// Construye el perfil. Conserva lo que no se pregunta (historial, etc.).
  UserProfile toProfile(UserProfile base) => base.copyWith(
    categories: categories,
    sleepWindow: sleep,
    productivePeriods: productive,
    routines: [
      // Si su categoría ya no está, pasa a la primera.
      for (final routine in routines)
        CategoryRules.active(categories).any((c) => c.name == routine.template.category) ? routine : routine.copyWith(template: routine.template.copyWith(category: CategoryRules.active(categories).first.name)),
    ],
    questionnaire: {
      'categorias': CategoryRules.active(categories).map((c) => c.name).join(', '),
      'acuesta': '${TimeFormat.clockMinutes(sleep.bedtimeEarliest)}–${TimeFormat.clockMinutes(sleep.bedtimeLatest)}',
      'levanta': '${TimeFormat.clockMinutes(sleep.wakeEarliest)}–${TimeFormat.clockMinutes(sleep.wakeLatest)}',
      'franjas': productive.isEmpty ? 'Sin responder' : productive.map((p) => p.label).join(', '),
      'rutinas': routines.isEmpty
          ? 'Ninguna'
          : routines.map((r) => '${r.template.title} (${RoutineList.when(r)})').join('; '),
    },
  );

  String? get validationError {
    final categoryError = CategoryRules.validate(categories);
    if (categoryError != null) return categoryError;
    return SleepTimesEditor.problemOf(sleep);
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
  /// La primera vez, primero se aprende cómo funciona.
  late bool _tutorial = !widget.editing;
  String? _prepError;

  @override
  void dispose() {
    _nameField.dispose();
    _writing.dispose();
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
      (Icons.donut_large_rounded, 'Tus categorías', CategoryRules.active(a.categories).map((c) => c.name).join(' · ')),
      (
        Icons.bedtime_rounded,
        'Tu descanso y tu energía',
        'Duermes unas ${a.sleepHours.toStringAsFixed(a.sleepHours % 1 == 0 ? 0 : 1)} h. Planificaré de ${TimeFormat.clockMinutes(a.wakeMinute)} a ${TimeFormat.clockMinutes(a.bedMinute)}.',
      ),
      (Icons.insights_rounded, 'Cuándo rindes más', a.productive.isEmpty ? 'Lo iré viendo contigo' : a.productive.map((p) => p.label).join(' · ')),
      (Icons.repeat_rounded, 'Tus rutinas', a.routines.isEmpty ? 'Ninguna por ahora' : a.routines.map((r) => r.template.title).join(' · ')),
    ];
  }

  /// Añade o cambia una rutina, después de resolver si choca con otra.
  Future<bool> _addRoutine(Routine wanted) async {
    final a = _answers;
    final now = context.read<AppController>().now;
    void put(Routine routine) => setState(() {
      final at = a.routines.indexWhere((r) => r.id == routine.id);
      at < 0 ? a.routines.add(routine) : a.routines[at] = routine;
    });
    final wake = a.wakeMinute;
    final bed = a.bedMinute <= wake ? 24 * 60 : a.bedMinute;
    final routine = await RoutineFlows.settle(context, wanted, clashes: () => RoutineClashes(routines: a.routines, tasks: const [], now: now), wake: wake, bed: bed, onOther: (other) async => put(other));
    if (routine == null || !mounted) return false;
    put(routine);
    return true;
  }

  /// Mientras se escribe una rutina, solo se ven la lista y la barra.
  final _writing = ValueNotifier<bool>(false);

  /// Los cambios de nombre, que se aplican al guardar.
  final _renamed = <(String, String)>[];

  Future<ActionResult> _rename(String from, String to) async {
    if (_answers.categories.any((c) => c.name != from && c.name.trim().toLowerCase() == to.trim().toLowerCase())) return const ActionResult.error('Ya tienes una categoría con ese nombre.');
    _renamed.add((from, to));
    _answers.routines = [for (final r in _answers.routines) r.template.category == from ? r.copyWith(template: r.template.copyWith(category: to)) : r];
    return const ActionResult('');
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
    if (!widget.editing) controller.beginOnboardingFinish();
    final name = _nameField.text.trim();
    if (name.isNotEmpty && name != controller.displayName) await controller.setDisplayName(name);
    if (widget.editing) {
      for (final (from, to) in _renamed) {
        await controller.renameCategory(from, to);
      }
    }
    _renamed.clear();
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
      await wait(i == 1 ? 900 : 1500);
      if (!mounted) return;
      Haptics.selection();
      setState(() {
        _revealed = i;
      });
    }
    await wait(1500);
    if (!mounted) return;
    Haptics.success();
    setState(() {
      _configured = true;
    });
    await wait(1700);
    if (!mounted) return;
    if (widget.editing) {
      controller.endOnboardingFinish();
      if (navigator.canPop()) navigator.pop();
      return;
    }
    controller.endOnboardingFinish();
  }

  @override
  Widget build(BuildContext context) {
    if (_tutorial) return TutorialScreen(beforeSetup: true, onDone: () => setState(() => _tutorial = false));
    return ValueListenableBuilder<bool>(valueListenable: _writing, builder: (context, writing, _) => _screen(context, writing: writing && _step == 4 && !_preparing));
  }

  Widget _screen(BuildContext context, {required bool writing}) {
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
                    child: writing
                        ? const SizedBox(width: double.infinity)
                        : Column(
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
                          child: _preparing ? const SizedBox.shrink() : Center(child: MoodyOrb(mood: OrbMood.ask, size: context.px(58), onBand: !moody.isDark)),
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
                        child: _preparing ? _preparation(context, moody) : _page(context, writing: writing),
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

  Widget _page(BuildContext context, {bool writing = false}) {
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
            // Al repetir la configuración, el nombre cambia también en lo ya creado.
            onRename: _rename,
            categories: a.categories,
            onChanged: (next) => update(() => a.categories = next),
          ),
        ],
      ),
      2 => _Question(
        onHead: _measure,
        title: '¿Cómo es tu descanso?',
        why: 'Planifico solo cuando estás despierto.',
        onPrimary: SleepTimesEditor.problemOf(a.sleep) == null ? () => _go(3) : null,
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
        compact: writing,
        title: '¿Tienes actividades fijas?',
        why: 'Clases, trabajo, oficios… Nunca recomendaré nada encima de ellas, y puedes modificarlas cuando quieras.',
        primaryLabel: a.routines.isEmpty ? 'Omitir y preparar' : 'Preparar mi perfil',
        onPrimary: _prepare,
        // Las rutinas se escriben como todo lo demás, con la misma barra.
        secondary: InputBar(
          key: const ValueKey('routine-bar'),
          categories: [for (final c in CategoryRules.active(a.categories)) c.name],
          now: () => context.read<AppController>().now,
          onlyRoutines: true,
          active: _writing,
          onPlan: (_) async => false,
          onSaveNote: (_, _) async => false,
          onRoutine: (draft, rule) => _addRoutine(RoutineFlows.build(draft, rule, context.read<AppController>().now)),
        ),
        footer: _prepError,
        children: [
          RoutineList(
            routines: a.routines,
            categories: [for (final c in CategoryRules.active(a.categories)) c.name],
            onChanged: (routine, edited, rule) => _addRoutine(routine.copyWith(template: RoutineFlows.templateOf(edited, routine.from), rule: rule)),
            onDelete: (routine) => update(() => a.routines.remove(routine)),
          ),
        ],
      ),
    };
  }

  /// La esfera y el texto en el centro; debajo, una tarjeta a la vez: cada parte
  /// guardada llega, se confirma y deja pasar a la siguiente.
  Widget _preparation(BuildContext context, MoodyColors moody) {
    final items = _savedItems();
    final at = _revealed.clamp(0, items.length - 1);
    final shown = _revealed >= items.length ? items.length - 1 : at;
    final title = _configured ? 'Listo, comencemos' : 'Preparando tu perfil…';
    return Center(
      child: SingleChildScrollView(
        padding: context.pad(22, 0, 22, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoodyOrb(mood: _configured ? OrbMood.done : OrbMood.think, size: context.px(112), onBand: !moody.isDark),
            SizedBox(height: context.px(16)),
            RollingSwitcher(
              child: Text(
                title,
                key: ValueKey(_configured ? 'onboarding-configured' : 'onboarding-preparing'),
                textAlign: TextAlign.center,
                style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(24), fontWeight: FontWeight.w800),
              ),
            ),
            SizedBox(height: context.px(20)),
            AnimatedOpacity(
              duration: AppMotion.duration(context, const Duration(milliseconds: 320)),
              opacity: _saved && !_configured ? 1 : 0,
              child: SizedBox(
                height: context.px(134),
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: AppMotion.duration(context, const Duration(milliseconds: 520)),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final incoming = child.key == ValueKey('saved-$shown');
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(position: Tween(begin: Offset(incoming ? 1 : -1, 0), end: Offset.zero).animate(animation), child: child),
                      );
                    },
                    child: _saved ? _SavedCard(key: ValueKey('saved-$shown'), item: items[shown]) : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            SizedBox(height: context.px(12)),
            AnimatedOpacity(
              duration: AppMotion.duration(context, const Duration(milliseconds: 320)),
              opacity: _saved && !_configured ? 1 : 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < items.length; i++)
                    AnimatedContainer(
                      duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
                      margin: EdgeInsets.symmetric(horizontal: context.px(2.5)),
                      width: context.px(i == shown ? 16 : 5),
                      height: context.px(5),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: i <= shown ? .95 : .35), borderRadius: BorderRadius.circular(9)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Una parte del perfil ya guardada.
class _SavedCard extends StatelessWidget {
  const _SavedCard({super.key, required this.item});

  final (IconData, String, String) item;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: double.infinity,
      padding: context.pad(16, 13, 16, 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(context.px(20)),
        border: Border.all(color: Colors.white.withValues(alpha: .24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(item.$1, size: context.px(22), color: Colors.white),
          SizedBox(height: context.px(6)),
          Text(item.$2, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(14))),
          SizedBox(height: context.px(3)),
          Flexible(
            child: Text(
              item.$3,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .9), fontSize: context.px(10.5)),
            ),
          ),
        ],
      ),
    ),
  );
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
    this.compact = false,
  });

  /// Sin la pregunta ni el botón: se está escribiendo.
  final bool compact;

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
          child: compact ? const SizedBox(width: double.infinity) : Padding(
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
              // Mientras se escribe, solo la barra.
              if (!compact) MoodyButton(key: const ValueKey('onboarding-primary'), label: primaryLabel, onPressed: onPrimary),
            ],
          ),
        ),
      ],
    );
  }
}
