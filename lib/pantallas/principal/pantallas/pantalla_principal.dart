// Qué hace: 0 · El marco de la app: encabezado, luz, las tres secciones, la barra y
//   la navegación (VS1).
// Usado por: pantallas/entrada/pantallas/puerta_de_entrada.dart
// Depende de: comun/componentes/emoji.dart, comun/componentes/encabezado.dart,
//   comun/componentes/hojas_y_ventanas.dart, comun/componentes/menu_inferior.dart,
//   comun/componentes/sin_conexion.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/tema.dart,
//   comun/navegacion/abrir_sesion_con_moody.dart,
//   comun/navegacion/dentro_de_agenda.dart,
//   comun/navegacion/destinos_de_animacion.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, estado/controlador_de_sesion.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/progreso/componentes/aviso_de_logro.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart,
//   pantallas/progreso/pantallas/tu_racha.dart, servicios/cerrar_teclado.dart,
//   servicios/notificaciones_del_sistema.dart, servicios/vibracion.dart,
//   sincronizacion/traer_datos_de_invitado.dart, paquete provider
// Notas: Bloquea la barra mientras falta «¿Qué tal dormiste?» (R1).
import '../../../comun/componentes/sin_conexion.dart';
import '../../../comun/navegacion/flujo_de_rutinas.dart';
import '../../../comun/componentes/emoji.dart';
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../comun/navegacion/destinos_de_animacion.dart';
import '../../../servicios/notificaciones_del_sistema.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/cerrar_teclado.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../sincronizacion/traer_datos_de_invitado.dart';
import '../../progreso/componentes/aviso_de_logro.dart';
import '../../notificaciones/pantallas/pantalla_notificaciones.dart';
import '../../../comun/componentes/hojas_y_ventanas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/encabezado.dart';
import '../../../comun/componentes/menu_inferior.dart';
import '../../crear/componentes/barra_de_crear.dart';
import '../../agenda/pantallas/pantalla_agenda.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../moody/pantallas/pantalla_moody.dart';
import '../../progreso/pantallas/pantalla_progreso.dart';
import '../../cuenta/pantallas/pantalla_cuenta.dart';
import '../../progreso/pantallas/tu_racha.dart';
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../../comun/navegacion/dentro_de_agenda.dart';

/// Contenedor principal: fondo ambiental, header, secciones y navegación.
///
/// La sección activa tiene una sola fuente de verdad, [_selected]. Durante
/// un salto programático (p. ej. Calendario → Perfil) el [PageView] atraviesa
/// la página intermedia y emite `onPageChanged` con ella; esos eventos se
/// ignoran mientras dura la animación para que el header y la barra no
/// "reboten" hacia Inicio. Al terminar se sincroniza con la página real.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  static const destinations = navDestinations;
  static const sectionTitles = ['Agenda', 'MoodyDo', 'Progreso'];

  /// Alto de la franja de luz de cada sección.
  static const bands = [DesignSizes.agendaBand, DesignSizes.moodyBand, DesignSizes.progressBand];
  static const tones = [StageTone.blue, StageTone.blue, StageTone.purple];
  static const homeIndex = 1;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with TickerProviderStateMixin implements StageHost {
  /// La luz sigue a la página mientras se desliza.
  late final _light = AnimationController.unbounded(vsync: this, value: MainScreen.homeIndex.toDouble());

  /// De Progreso a Agenda se pasa directo, sin cruzar Moody.
  late final _fade = AnimationController(vsync: this, value: 1);
  bool _jumping = false;

  /// Las listas viven dentro de la Agenda.
  final _agenda = GlobalKey<NavigatorState>(debugLabel: 'agenda-navigator');
  final _agendaLight = ValueNotifier<AgendaLight>(const AgendaLight());
  final _agendaScroll = ValueNotifier<double>(0);
  final _progressScroll = ValueNotifier<double>(0);
  final _progressColor = ValueNotifier<Color?>(null);
  final _stageScroll = ValueNotifier<double>(0);

  void _moveScroll() {
    final at = _light.value;
    _stageScroll.value = at <= 1 ? _agendaScroll.value * (1 - at).clamp(0.0, 1.0) : _progressScroll.value * (at - 1).clamp(0.0, 1.0);
  }

  void _followPage() {
    if (!_jumping && _pageController.hasClients && _pageController.position.hasContentDimensions) _light.value = _pageController.page!;
  }

  /// Las listas, las páginas y las sesiones se abren aquí dentro: el menú de
  /// abajo es uno solo y nunca se mueve con ellas.
  final _inner = GlobalKey<NavigatorState>(debugLabel: 'inner-navigator');
  late final _innerObservers = [MaterialApp.createMaterialHeroController(), KeyboardGuardObserver()];
  late final _agendaObservers = [KeyboardGuardObserver()];
  int _menuTaps = 0;

  BuildContext get _innerContext => _inner.currentContext ?? context;

  @override
  NavigatorState? get inner => _inner.currentState;

  @override
  int get section => _selected.value;

  @override
  int get menuTaps => _menuTaps;

  @override
  bool get atSections => !(_inner.currentState?.canPop() ?? false);

  @override
  Future<void> showSection(int index) => _goTo(index);

  void _onMenu(int index) {
    for (final guard in menuGuards.reversed.toList()) {
      if (!guard()) return;
    }
    _menuTaps++;
    final again = index == 0 && _selected.value == 0 && atSections;
    _inner.currentState?.popUntil((route) => route.isFirst);
    // Tocar Agenda estando en una lista vuelve al calendario.
    if (again) _agenda.currentState?.popUntil((route) => route.isFirst);
    _goTo(index);
  }

  final _pageController = PageController(initialPage: MainScreen.homeIndex);
  final _selected = ValueNotifier<int>(MainScreen.homeIndex);

  /// Hora en la que se está creando una actividad desde un espacio del día.
  final _creatingAt = ValueNotifier<DateTime?>(null);
  final _barActive = ValueNotifier<bool>(false);

  /// En la Agenda la barra no se ve (AG1–AG5): aparece con «+» o al tocar un
  /// espacio del día, y se va al terminar.
  final _agendaWriting = ValueNotifier<bool>(false);

  /// Tono del día en Moody (lo fija la pantalla de reposo).
  final _homeTone = ValueNotifier<StageTone>(StageTone.blue);
  final _homeWide = ValueNotifier<bool>(false);

  /// Día que la Agenda debe abrir.
  final _dayRequest = ValueNotifier<DayRequest?>(null);
  final _energyRingKey = GlobalKey(debugLabel: 'energy-ring');
  int _programmaticJumps = 0;
  final _calendarNavKey = GlobalKey(debugLabel: 'calendar-nav');
  final _homeNavKey = GlobalKey(debugLabel: 'home-nav');
  final _todayListKey = GlobalKey(debugLabel: 'today-list');
  final _pendingListKey = GlobalKey(debugLabel: 'pending-list');
  final _inputBarKey = GlobalKey<InputBarState>(debugLabel: 'input-bar');
  final _scaffoldKey = GlobalKey<ScaffoldState>(debugLabel: 'shell');
  StreamSubscription<String>? _taps;
  bool _startupHandled = false;

  /// Al volver a la app, sincroniza: sube lo pendiente y baja lo nuevo.
  late final _life = AppLifecycleListener(onResume: () {
    if (mounted) unawaited(context.read<AppController>().sync?.syncNow());
  });

  @override
  void initState() {
    super.initState();
    stageHost = this;
    _pageController.addListener(_followPage);
    for (final source in [_light, _agendaScroll, _progressScroll]) {
      source.addListener(_moveScroll);
    }
    openSessions.value = 0;
    holdCelebrations.addListener(_celebrate);
    menuGuards.clear();
    holdCelebrations.value = false;
    _taps = NotificationTaps.stream.listen(_openTaskById);
    _barActive.addListener(() {
      if (!_barActive.value) _agendaWriting.value = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleStartup());
    _life;
  }

  /// Abre la actividad de una notificación (del sistema o del panel).
  void _openTaskById(String id) {
    if (!mounted) return;
    final controller = context.read<AppController>();
    final task = controller.taskById(id);
    if (task == null) {
      AppFlows.showResult(_innerContext, const ActionResult.error('Esa actividad ya no existe.'));
      return;
    }
    AppFlows.openTask(_innerContext, task);
  }

  void _openAchievements() {
    openStreakPage(_innerContext);
  }

  void _openNotifications(AppController controller) {
    dismissKeyboard();
    controller.notifications?.refreshReached();
    Navigator.of(_innerContext).push(MaterialPageRoute<void>(builder: (_) => NotificationsPage(onOpenTask: _openTaskById, onOpenAchievements: _openAchievements)));
  }

  bool _celebrating = false;

  /// Un logro recién conseguido: espera a que termine la racha y se muestra en
  /// su ventana, con su sonido.
  Future<void> _celebrate() async {
    final controller = _celebrated;
    if (controller == null || _celebrating || holdCelebrations.value || !mounted) return;
    final achievement = controller.unlockedAchievement.value;
    if (achievement == null) return;
    _celebrating = true;
    controller.unlockedAchievement.value = null;
    final open = await showAchievement(_innerContext, achievement);
    _celebrating = false;
    if (!mounted) return;
    if (open) {
      _openAchievements();
      return;
    }
    // Si se consiguieron varios, uno después del otro.
    if (controller.unlockedAchievement.value == null) controller.unlockedAchievement.value = controller.takeAchievement();
  }

  AppController? _celebrated;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    warmUpEmojis(context);
    final controller = context.read<AppController>();
    if (_celebrated == controller) return;
    _celebrated?.unlockedAchievement.removeListener(_celebrate);
    _celebrated = controller..unlockedAchievement.addListener(_celebrate);
  }

  /// Al entrar: ofrecer migrar los datos del invitado (si acaba de iniciar
  /// sesión) y pedir el registro del día (una vez por día local).
  Future<void> _handleStartup() async {
    if (_startupHandled || !mounted) return;
    _startupHandled = true;
    final session = context.read<SessionController>();
    final controller = context.read<AppController>();
    if (session.pendingMigration && !controller.isGuest) {
      await _offerMigration(session, controller);
      if (!mounted) return;
    }
    // «¿Qué tal dormiste?» y la poca energía se preguntan en el reposo.
    // Si la app se abrió tocando una notificación, se muestra esa actividad.
    final launch = NotificationTaps.takeLaunch();
    if (launch != null && mounted) _openTaskById(launch);
  }

  Future<void> _offerMigration(
    SessionController session,
    AppController controller,
  ) async {
    final accountHasProfile = await session.accountHasProfile(controller);
    if (!mounted) return;
    final choice = await showMoodyDialog<ProfileMergeChoice>(
      context,
      barrierDismissible: false,
      builder: (dialogContext) => SheetScaffold(
        title: '¿Traer tus datos de invitado?',
        subtitle:
            'Este dispositivo tiene tareas o un perfil creados sin cuenta.',
        icon: Icons.move_down_rounded,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Ahora no'),
          ),
          if (accountHasProfile)
            OutlinedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, ProfileMergeChoice.useGuest),
              child: const Text('Traer y usar mi perfil de invitado'),
            ),
          FilledButton(
            key: const ValueKey('migrate-confirm'),
            onPressed: () =>
                Navigator.pop(dialogContext, ProfileMergeChoice.keepAccount),
            child: Text(
              accountHasProfile
                  ? 'Traer y conservar el perfil de la cuenta'
                  : 'Traer mis datos',
            ),
          ),
        ],
        children: [
          Text(
            'Las tareas y los registros diarios se combinan con los de tu cuenta sin duplicarse '
            '(si una tarea existe en ambos, se conserva la versión más reciente). '
            '${accountHasProfile ? 'Tu cuenta ya tiene un perfil: elige cuál conservar; el historial de aprendizaje no se pierde. ' : ''}'
            'Los datos de invitado se mantienen en este dispositivo hasta que confirmes que la migración terminó bien.',
            style: AppText.body.copyWith(color: context.moody.textSecondary),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == null) {
      session.dismissMigration();
      return;
    }
    try {
      final report = await session.migrateGuest(
        controller,
        profileChoice: choice,
      );
      if (!mounted) return;
      final delete = await showMoodyDialog<bool>(
        context,
        barrierDismissible: false,
        builder: (dialogContext) => SheetScaffold(
          title: report.verifiedRemote
              ? 'Datos migrados'
              : 'Datos copiados a tu cuenta',
          icon: Icons.check_circle_rounded,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Conservar copia de invitado'),
            ),
            if (report.verifiedRemote)
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Borrar datos de invitado'),
              ),
          ],
          children: [
            Text(
              report.summary,
              style: AppText.body.copyWith(color: context.moody.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              report.verifiedRemote
                  ? 'La subida a tu cuenta quedó verificada. Puedes borrar la copia de invitado de este dispositivo o conservarla.'
                  : 'Los datos ya están en tu cuenta en este dispositivo, pero aún no se confirmó la subida a la nube. La copia de invitado se conserva.',
              style: AppText.caption.copyWith(
                color: context.moody.textSecondary,
              ),
            ),
          ],
        ),
      );
      if (delete == true) await GuestMigration.clearGuestData(session.device);
    } catch (_) {
      if (mounted) {
        AppFlows.showResult(
          context,
          const ActionResult.error(
            'No se pudo completar la migración. Tus datos de invitado siguen intactos.',
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    if (stageHost == this) stageHost = null;
    holdCelebrations.removeListener(_celebrate);
    _life.dispose();
    _barActive.dispose();
    _agendaWriting.dispose();
    _homeTone.dispose();
    _homeWide.dispose();
    _dayRequest.dispose();
    _taps?.cancel();
    _pageController.dispose();
    _light.dispose();
    _fade.dispose();
    _agendaLight.dispose();
    _agendaScroll.dispose();
    _progressScroll.dispose();
    _progressColor.dispose();
    _stageScroll.dispose();
    _selected.dispose();
    _creatingAt.dispose();
    super.dispose();
  }

  Future<void> _goTo(int index) async {
    if (!mounted || !_pageController.hasClients) return;
    dismissKeyboard();
    if (_selected.value != index) Haptics.selection();
    _selected.value = index;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
      return;
    }
    final from = _pageController.page ?? _selected.value.toDouble();
    if ((from - index).abs() > 1.5) {
      _jumping = true;
      unawaited(_light.animateTo(index.toDouble(), duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
      await _fade.animateTo(0, duration: const Duration(milliseconds: 100));
      if (!mounted) return;
      _programmaticJumps++;
      _pageController.jumpToPage(index);
      _programmaticJumps--;
      await _fade.animateTo(1, duration: const Duration(milliseconds: 200));
      _jumping = false;
      return;
    }
    _programmaticJumps++;
    await _pageController.animateToPage(index, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    _programmaticJumps--;
    if (_programmaticJumps == 0 && mounted && _pageController.hasClients) {
      _selected.value = _pageController.page?.round() ?? _selected.value;
    }
  }

  void _onPageChanged(int index) {
    if (_programmaticJumps > 0) return;
    dismissKeyboard();
    if (_selected.value != index) Haptics.selection();
    _selected.value = index;
  }

  /// Muestra la barra en la Agenda y la abre (con la hora, si viene de un
  /// espacio del día).
  void _writeInAgenda(DateTime? start, {String? category, bool note = false, DateTime? day}) {
    _agendaWriting.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final bar = _inputBarKey.currentState;
      if (bar == null) return;
      if (start == null) {
        bar.open(category: category, note: note, day: day);
      } else {
        bar.startAt(start);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final navSpace = keyboard > 0 ? 0.0 : MoodyBottomNav.spaceOf(context);
    final media = MediaQuery.of(context);
    return FlyTargets(
      onNavigate: _goTo,
      calendarNav: _calendarNavKey,
      homeNav: _homeNavKey,
      todayList: _todayListKey,
      pendingList: _pendingListKey,
      inputBar: _inputBarKey,
      energyRing: _energyRingKey,
      child: NavigatorPopHandler<Object?>(
        onPopWithResult: (_) => _inner.currentState?.maybePop(),
        child: Material(
          color: context.moody.background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Cada página deja libre, al final, lo que ocupa el menú.
              MediaQuery(
                data: media.copyWith(padding: media.padding.copyWith(bottom: navSpace)),
                child: Navigator(
                  key: _inner,
                  observers: _innerObservers,
                  onGenerateRoute: (settings) => PageRouteBuilder<void>(
                    settings: settings,
                    transitionDuration: Duration.zero,
                    pageBuilder: (_, _, _) => Builder(builder: _sections),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Offstage(
                  offstage: keyboard > 0,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([_selected, openSessions]),
                    builder: (context, _) => MoodyBottomNav(
                      destinations: MainScreen.destinations,
                      selectedIndex: openSessions.value > 0 ? MainScreen.homeIndex : _selected.value,
                      onSelect: _onMenu,
                      itemKeys: [_calendarNavKey, _homeNavKey],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Las tres secciones: el encabezado, la luz, la página y la barra.
  Widget _sections(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final controller = context.watch<AppController>();

    final navSpace = MediaQuery.paddingOf(context).bottom;
    Widget section(int index, Widget page) => _KeepAlive(child: SectionTransition(controller: _pageController, index: index, child: page));

    final pageView = PageView(
      controller: _pageController,
      onPageChanged: _onPageChanged,
      children: [
        section(
          0,
          InsideAgenda(
            light: _agendaLight,
            scroll: _agendaScroll,
            onAdd: ({category, note = false, day}) => _writeInAgenda(null, category: category, note: note, day: day),
            child: Navigator(
              key: _agenda,
              observers: _agendaObservers,
              onGenerateRoute: (settings) => PageRouteBuilder<void>(
                settings: settings,
                opaque: false,
                transitionDuration: Duration.zero,
                transitionsBuilder: (_, _, secondary, child) => LeavesQuickly(animation: secondary, child: child),
                pageBuilder: (_, _, _) => AgendaScreen(
                  openDay: _dayRequest,
                  creatingAt: _creatingAt,
                  onCreateAt: _writeInAgenda,
                  onAdd: (day) => _writeInAgenda(null, day: day),
                ),
              ),
            ),
          ),
        ),
        section(
          1,
          MoodyScreen(
            onOpenDay: (day, {focusId, unmarked = false}) {
              _agenda.currentState?.popUntil((route) => route.isFirst);
              _dayRequest.value = DayRequest(day, focusId: focusId, unmarked: unmarked);
              _goTo(0);
            },
            onTone: (tone) => _homeTone.value = tone,
            onWide: (wide) => _homeWide.value = wide,
            todayListKey: _todayListKey,
            pendingListKey: _pendingListKey,
            creatingAt: _creatingAt,
            onCreateAt: (start) => _inputBarKey.currentState?.startAt(start),
          ),
        ),
        section(
          2,
          NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) _progressScroll.value = notification.metrics.pixels;
              return false;
            },
            child: ProgressScreen(onColor: (color) => _progressColor.value = color),
          ),
        ),
      ],
    );
    final notificationService = controller.notifications;
    Widget headerFor(int index, int notificationBadge) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: AppHeader(
          sectionTitle: MainScreen.sectionTitles[index],
          isHome: index == MainScreen.homeIndex,
          streakDays: controller.streak.currentStreak,
          onStreak: _openAchievements,
          onNotifications: () => _openNotifications(controller),
          offline: controller.sync == null ? null : OfflineBadge(state: controller.sync!.state),
          notificationBadge: notificationBadge,
          energy: controller.displayedEnergy,
          focus: controller.energyCurve.inFocus(controller.now),
          onEnergy: () => AppFlows.openEnergy(_innerContext),
          spend: controller.lastSpend,
          energyKey: _energyRingKey,
          onAccount: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const AccountScreen())),
          initial: (controller.displayName ?? '').trim().isEmpty ? null : controller.displayName!.trim()[0].toUpperCase(),
        ),
      ),
    );
    // El punto de avisos se actualiza con el servicio de notificaciones.
    Widget header(int index) => notificationService == null
        ? headerFor(index, 0)
        : ListenableBuilder(
            listenable: notificationService,
            builder: (context, _) => headerFor(index, notificationService.unreadCount),
          );

    final inputBar = Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, keyboard > 0 ? 8 : 2),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          // Con un contexto bajo FlyTargets para poder navegar tras crear.
          child: Builder(
            builder: (context) => InputBar(
              key: _inputBarKey,
              categories: controller.activeCategories,
              now: () => controller.now,
              onCreatingAt: (start) => _creatingAt.value = start,
              active: _barActive,
              onPlan: (draft) => AppFlows.plan(context, draft),
              onRoutine: (draft, rule) => RoutineFlows.save(context, draft, rule),
              onSaveNote: (title, category) => AppFlows.saveNote(context, title, category: category),
            ),
          ),
        ),
      ),
    );

    return ValueListenableBuilder<int>(
        valueListenable: _selected,
        builder: (context, index, _) => PopScope<void>(
          canPop: index == MainScreen.homeIndex,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (index == 0 && (_agenda.currentState?.canPop() ?? false)) {
              _agenda.currentState!.pop();
            } else {
              _goTo(MainScreen.homeIndex);
            }
          },
          child: Scaffold(
            key: _scaffoldKey,
            backgroundColor: context.moody.background,
            resizeToAvoidBottomInset: false,
            body: ValueListenableBuilder<StageTone>(
              valueListenable: _homeTone,
              builder: (context, tone, stageChild) => ValueListenableBuilder<bool>(
                valueListenable: _barActive,
                builder: (context, writing, _) {
                  final dark = context.moody.isDark;
                  final home = tone.colorFor(dark);
                  // Al escribir en Moody, la luz solo baja un poco; no se mueve.
                  return TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: writing && index == MainScreen.homeIndex ? Color.lerp(home, context.moody.background, .35) : home),
                    duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
                    builder: (context, homeColor, _) => AnimatedBuilder(
                      animation: Listenable.merge([_light, _agendaLight, _progressColor, _homeWide]),
                      builder: (context, child) => _stage(context, homeColor ?? home, child!),
                      child: stageChild,
                    ),
                  );
                },
              ),
              child: FadeUnderSession(
                child: Padding(
                padding: EdgeInsets.only(bottom: keyboard),
                child: Column(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _barActive,
                        builder: (context, active, child) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: active ? () => _inputBarKey.currentState?.dismiss() : null,
                          child: AbsorbPointer(absorbing: active, child: child),
                        ),
                        child: Center(heightFactor: 1, child: header(index)),
                      ),
                    ),
                    // La barra flota sobre el contenido, que se desplaza debajo.
                    // Perfil no crea actividades, así que allí no aparece.
                    Expanded(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(child: FadeTransition(opacity: _fade, child: pageView)),
                          // Mientras se escribe, lo de atrás se desenfoca y no
                          // recibe toques: tocar fuera cierra la barra.
                          Positioned(
                            left: 0,
                            right: 0,
                            // También cubre el encabezado, sin corte.
                            top: -(MediaQuery.paddingOf(context).top + AppHeader.heightOf(context)),
                            bottom: 0,
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _barActive,
                              builder: (context, active, _) => IgnorePointer(
                                ignoring: !active || index == 2,
                                child: GestureDetector(
                                  key: const ValueKey('bar-barrier'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _inputBarKey.currentState?.dismiss(),
                                  child: _BarBlur(active: active && index != 2),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: navSpace,
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _agendaWriting,
                              builder: (context, writing, _) => Offstage(
                                offstage: index == 2 || (index == 0 && !writing),
                                // Hasta responder cómo dormiste, la barra queda bloqueada.
                                child: controller.needsDailyCheckIn && index == MainScreen.homeIndex ? const _LockedBar() : inputBar,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        ),
    );
  }

  /// La luz según dónde va la página: entre dos secciones, la mezcla de ambas.
  Widget _stage(BuildContext context, Color home, Widget child) {
    final dark = context.moody.isDark;
    final height = MediaQuery.sizeOf(context).height;
    final header = MediaQuery.paddingOf(context).top + AppHeader.heightOf(context);
    final agenda = _agendaLight.value;
    final blue = agenda.color ?? MainScreen.tones[0].colorFor(dark);
    final StageValues first;
    if (agenda.cover case final cover? when height > 0) {
      final total = header + cover + context.px(76);
      first = StageValues(blue, total / height, (header + cover) / total, .28, 2, blue, 1);
    } else {
      first = StageValues(blue, LightStage.agendaBand(context), .24, .28, 2, blue, 1);
    }
    final progress = _progressColor.value ?? MainScreen.tones[2].colorFor(dark);
    final stages = [
      first,
      _homeWide.value ? StageValues(home, .95, .68, .5, 1.3, home, 1) : StageValues(home, MainScreen.bands[1], .45, .5, 1, home, 1),
      StageValues(progress, MainScreen.bands[2], .5, .5, 1, progress, 0),
    ];
    final at = _light.value.clamp(0.0, 2.0);
    final low = at.floor().clamp(0, 1);
    return LightStage(
      values: StageValues.lerp(stages[low], stages[low + 1], at - low),
      riseSoft: true,
      scroll: _stageScroll,
      pinned: at < 1 ? header + agenda.pinned : header,
      child: child,
    );
  }
}

/// Desenfoque del contenido mientras la barra está activa.
class _BarBlur extends StatelessWidget {
  const _BarBlur({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: const ValueKey('bar-blur'),
    tween: Tween(end: active ? 1 : 0),
    duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
    curve: Curves.easeOutCubic,
    builder: (context, t, _) => t == 0
        ? const SizedBox.shrink()
        : BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 6 * t, sigmaY: 6 * t),
            child: ColoredBox(color: context.moody.background.withValues(alpha: 0.28 * t)),
          ),
  );
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// La barra mientras falta responder «¿Qué tal dormiste?».
class _LockedBar extends StatelessWidget {
  const _LockedBar();

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Opacity(
            opacity: .55,
            child: Container(
              key: const ValueKey('input-locked'),
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: moody.surface.withValues(alpha: .7),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: moody.stroke),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_rounded, size: 18, color: moody.textMuted),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Primero dime cómo dormiste', style: AppText.body.copyWith(color: moody.textSecondary))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
