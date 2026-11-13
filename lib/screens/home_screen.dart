// Qué hace: Inicio: la hoja viva con hasta dos globos (uno pasajero y uno fijo con
//   X) que se vuelve el icono de lo que dice, luces azules y verdes que se mueven,
//   el resumen del día que brilla, la línea de avance, los accesos rápidos, el día
//   de hoy y lo que queda sin fecha.
// Usado por: screens/shell_screen.dart
// Depende de: algorithm/day_summary.dart, algorithm/energy_curve.dart,
//   models/task.dart, models/user_profile.dart, motion/motion.dart,
//   screens/flows.dart, screens/notes_screen.dart, screens/quick_lists_screen.dart,
//   services/haptics.dart, services/time_format.dart, state/app_controller.dart,
//   state/device_preferences.dart, theme/app_theme.dart,
//   widgets/activity_list_sheet.dart, widgets/day_timeline.dart,
//   widgets/home_components.dart, widgets/input_bar.dart, widgets/moody_leaf.dart,
//   widgets/ui_kit.dart, paquete provider
// Notas: La cabecera se pliega con un gesto; las luces también se ven plegada.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../algorithm/energy_curve.dart';
import '../algorithm/day_summary.dart';
import '../models/task.dart';
import '../motion/motion.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../state/device_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_list_sheet.dart';
import '../widgets/day_timeline.dart';
import '../widgets/home_components.dart';
import '../widgets/input_bar.dart' show kFloatingBarClearance;
import '../widgets/moody_leaf.dart';
import '../widgets/ui_kit.dart';
import 'flows.dart';
import 'notes_screen.dart';
import 'quick_lists_screen.dart';

LeafMood _moodOf(DayTone tone) => switch (tone) {
  DayTone.calm => LeafMood.calm,
  DayTone.good => LeafMood.good,
  DayTone.warning => LeafMood.warning,
  DayTone.bad => LeafMood.bad,
};

/// Energía por debajo de la cual se muestra un aviso breve.
const kLowEnergyNotice = 30.0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.todayListKey, this.pendingListKey, required this.onCreateAt, this.creatingAt});

  /// Hora en la que se está creando una actividad, para señalarla en el día.
  final ValueListenable<DateTime?>? creatingAt;

  /// Destinos de las listas del día y de pendientes.
  final GlobalKey? todayListKey;
  final GlobalKey? pendingListKey;

  /// Abre la creación con esa fecha y hora.
  final ValueChanged<DateTime> onCreateAt;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  int _leafTaps = 0;

  /// 0 desplegado, 1 plegado. No depende del desplazamiento: un gesto pequeño
  /// lo pliega o lo despliega del todo.
  late final AnimationController _collapse = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  /// Alto natural del bloque desplegado (saludo, resumen, energía y accesos).
  double _expandedHeight = 236;

  /// Globo pasajero de ahora y los que esperan turno; aparte, uno fijo (con
  /// X) que se queda hasta cerrarlo o hasta que llegue otro. Máximo 2.
  LeafSay? _bubble;
  LeafSay? _pinned;
  final List<LeafSay> _pending = [];
  Timer? _bubbleTimer;

  /// La hoja se transforma en el icono del globo mientras aparece.
  LeafSay? _morph;
  Timer? _morphTimer;

  void _morphTo(LeafSay say) {
    setState(() => _morph = say);
    _morphTimer?.cancel();
    _morphTimer = Timer(const Duration(milliseconds: 3400), () {
      if (mounted) setState(() => _morph = null);
    });
  }
  bool _greeted = false;
  AppController? _sayer;

  void _onSay() {
    final say = _sayer?.leafSay.value;
    if (say != null) _show(say);
  }

  /// Muestra un globo unos segundos; los siguientes esperan su turno.
  void _show(LeafSay say) {
    if (!mounted) return;
    if (say.pinned) {
      setState(() => _pinned = say);
      _morphTo(say);
      return;
    }
    if (_bubble != null) {
      _pending.add(say);
      return;
    }
    setState(() => _bubble = say);
    _morphTo(say);
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 3400), () {
      if (!mounted) return;
      setState(() => _bubble = null);
      if (_pending.isNotEmpty) {
        final next = _pending.removeAt(0);
        _bubbleTimer = Timer(const Duration(milliseconds: 450), () => _show(next));
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<AppController>();
    if (!identical(controller, _sayer)) {
      _sayer?.leafSay.removeListener(_onSay);
      _sayer = controller..leafSay.addListener(_onSay);
    }
  }

  /// Al abrir: el saludo y, si hay algo atrasado, un aviso después.
  void _greet(String? name, int pastDue) {
    if (_greeted) return;
    _greeted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _show(LeafSay(name == null || name.isEmpty ? '¡Hola!' : '¡Hola, $name!', SayTone.happy, 0));
      if (pastDue > 0) {
        _show(LeafSay('Tienes $pastDue ${pastDue == 1 ? 'pendiente' : 'pendientes'} de días anteriores', SayTone.worried, -2, pinned: true));
      }
      for (final say in [..._pending.where((s) => s.id == -1)]) {
        _pending.remove(say);
        _show(say);
      }
    });
  }

  bool get _collapsed => _collapse.value > 0.5 || _collapse.status == AnimationStatus.forward;

  void _setCollapsed(bool collapsed) {
    if (collapsed == _collapsed && !_collapse.isAnimating) return;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 320));
    if (duration == Duration.zero) {
      _collapse.value = collapsed ? 1 : 0;
    } else {
      collapsed ? _collapse.animateTo(1, curve: Curves.easeOutCubic) : _collapse.animateBack(0, curve: Curves.easeOutCubic);
    }
  }

  /// Desplazar la lista hacia arriba pliega; volver al inicio y tirar hacia
  /// abajo despliega.
  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    // La dirección del usuario cubre el dedo y la rueda del ratón, pero no los
    // desplazamientos automáticos.
    if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.reverse) _setCollapsed(true);
      if (notification.direction == ScrollDirection.forward && notification.metrics.pixels <= 24) _setCollapsed(false);
    } else if (notification is ScrollUpdateNotification && notification.dragDetails != null) {
      final delta = notification.scrollDelta ?? 0;
      if (delta > 4) _setCollapsed(true);
      if (delta < -4 && notification.metrics.pixels <= 24) _setCollapsed(false);
    } else if (notification is OverscrollNotification && notification.dragDetails != null) {
      if (notification.overscroll < -2) _setCollapsed(false);
      if (notification.overscroll > 2) _setCollapsed(true);
    }
    return false;
  }

  bool _lowEnergyShown = false;

  /// Rango disponible del día: del primer inicio al último fin.
  static (int?, int?) _availability(UserProfile profile, DateTime day) {
    final weekday = Weekday.values[day.weekday - 1];
    final ranges = profile.planningAvailability.where((range) => range.weekdays.contains(weekday));
    if (ranges.isEmpty) return (null, null);
    final from = ranges.map((range) => range.startMinuteOfDay).reduce((a, b) => a < b ? a : b);
    final until = ranges.map((range) => range.endMinuteOfDay).reduce((a, b) => a > b ? a : b);
    return (from, until);
  }

  @override
  void dispose() {
    _bubbleTimer?.cancel();
    _morphTimer?.cancel();
    _sayer?.leafSay.removeListener(_onSay);
    _collapse.dispose();
    super.dispose();
  }

  /// Con energía baja aparece un aviso breve que se va solo; no exige nada.
  void _maybeWarnLowEnergy(double? energy) {
    if (_lowEnergyShown || energy == null || energy >= kLowEnergyNotice) return;
    _lowEnergyShown = true;
    final say = LeafSay('Tu energía es ${EnergyCurve.levelWord(energy)} (${energy.round()} %). Tómate un respiro.', SayTone.worried, -1, pinned: true);
    // Antes del saludo, espera su turno; después, se dice enseguida.
    if (_greeted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show(say));
    } else {
      _pending.add(say);
    }
  }


  void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    // El formato de hora cambia los textos del resumen.
    context.select<DevicePreferences, bool>((prefs) => prefs.use24Hours);
    final now = controller.now;
    final today = controller.todayTasks;
    final energy = controller.displayedEnergy;
    final (from, until) = _availability(controller.profile, now);
    final name = controller.displayName?.trim();
    final pastDue = controller.tasks.where((task) => controller.isPastDue(task) && !_sameDay(task.scheduledDate, now)).toList();
    final unscheduled = controller.unscheduledTasks.where((task) => !pastDue.contains(task)).toList();
    final tomorrow = controller.tasksOn(DateTime(now.year, now.month, now.day + 1));
    final summary = summarizeDay(
      today: [...today, ...controller.completedToday.where((task) => !today.contains(task))],
      pastDue: pastDue,
      tomorrow: tomorrow,
      energy: energy,
      now: now,
      clock: TimeFormat.clock,
    );
    _maybeWarnLowEnergy(energy);
    if (controller.isLoaded) _greet(name, pastDue.length);

    void openTask(Task task) => AppFlows.openTask(context, task);
    void toggle(Task task) => AppFlows.toggleComplete(context, task);

    Widget tile(Task task) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TaskTile(task: task, showDay: true, onOpen: () => openTask(task), onToggleComplete: () => toggle(task)),
    );

    final quick = [
      _Quick(
        'quick-notes',
        Icons.sticky_note_2_rounded,
        AppColors.amber,
        'Notas',
        controller.notes.length,
        () => _open(context, const NotesScreen()),
      ),
      _Quick(
        'quick-important',
        Icons.flag_rounded,
        AppColors.red,
        'Importantes',
        ImportantScreen.activeOf(controller).where((t) => t.importance == 3).length,
        () => _open(context, const ImportantScreen()),
      ),
      _Quick(
        'quick-rescheduled',
        Icons.update_rounded,
        AppColors.electricBlue,
        'Reprogramadas',
        RescheduledScreen.of(controller).where((t) => t.isActive).length,
        () => _open(context, const RescheduledScreen()),
      ),
    ];

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Stack(
          children: [
            Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragEnd: (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity < -60) _setCollapsed(true);
                    if (velocity > 60) _setCollapsed(false);
                  },
                  child: AnimatedBuilder(
                    animation: _collapse,
                    builder: (context, _) => _HomeHeader(
                      bubble: _bubble,
                      pinned: _pinned,
                      morph: _morph,
                      onClosePinned: () => setState(() => _pinned = null),
                      t: Curves.easeInOut.transform(_collapse.value),
                      expandedHeight: _expandedHeight,
                      onMeasured: (height) {
                        if ((height - _expandedHeight).abs() > 0.5 && mounted) setState(() => _expandedHeight = height);
                      },
                      onToggle: () => _setCollapsed(!_collapsed),

                      name: name,
                      summary: summary,
                      energy: energy,
                      progress: controller.todayProgress,
                      progressDone: controller.completedToday.length,
                      progressTotal: today.length,
                      progressLabel: today.isEmpty ? null : '${controller.completedToday.length} de ${today.length} hechas',
                      pulse: controller.celebration + _leafTaps,
                      quick: quick,
                      onLeaf: () {
                        Haptics.selection();
                        setState(() => _leafTaps++);
                      },
                      onTomorrow: () => showActivityList(
                        context,
                        title: 'Mañana',
                        onOpen: openTask,
                        empty: 'Mañana no tienes nada programado.',
                        sections: [
                          (
                            'Programado',
                            [
                              for (final task in summary.tomorrow)
                                ActivityEntry.task(
                                  task,
                                  detail: task.scheduledStart == null ? 'Sin hora' : 'A las ${TimeFormat.clock(task.scheduledStart!)}',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: CustomScrollView(
                      key: const ValueKey('home-scroll-view'),
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, kFloatingBarClearance),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const _SectionTitle(title: 'Hoy', small: true),
                                KeyedSubtree(
                                  key: widget.todayListKey,
                                  child: controller.loadError != null
                                      ? EmptyState(
                                          icon: Icons.cloud_off_rounded,
                                          color: AppColors.red,
                                          title: controller.loadError!,
                                          actionLabel: 'Reintentar',
                                          onAction: controller.load,
                                        )
                                      : !controller.isLoaded
                                      ? const Padding(
                                          padding: EdgeInsets.all(24),
                                          child: Center(child: CircularProgressIndicator()),
                                        )
                                      : ValueListenableBuilder<DateTime?>(
                                          valueListenable: widget.creatingAt ?? ValueNotifier<DateTime?>(null),
                                          builder: (context, creatingAt, _) => DayTimeline(
                                            day: now,
                                            tasks: today,
                                            availableFrom: from,
                                            availableUntil: until,
                                            now: now,
                                            routines: controller.routinesOn(now),
                                            creatingAt: creatingAt,
                                            onOpen: openTask,
                                            onToggle: toggle,
                                            onCreateAt: widget.onCreateAt,
                                          ),
                                        ),
                                ),
                                if (pastDue.isNotEmpty) ...[const _SectionTitle(title: 'Por resolver'), ...pastDue.take(3).map(tile)],
                                if (unscheduled.isNotEmpty) ...[
                                  _SectionTitle(key: widget.pendingListKey, title: 'Sin fecha'),
                                  ...unscheduled.take(3).map(tile),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static bool _sameDay(DateTime? a, DateTime b) => a != null && a.year == b.year && a.month == b.month && a.day == b.day;
}

class _Quick {
  const _Quick(this.key, this.icon, this.color, this.label, this.count, this.onTap);

  final String key;
  final IconData icon;
  final Color color;
  final String label;
  final int count;
  final VoidCallback onTap;
}

/// Cabecera del Home con dos estados. Desplegada: hoja grande, saludo,
/// resumen del día, energía y accesos rápidos. Plegada: la hoja pequeña a la
/// izquierda y el saludo y el resumen a la derecha. [t] va de 0 (desplegada) a
/// 1 (plegada) y anima el paso entre ambos; no depende del desplazamiento.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.bubble,
    required this.pinned,
    required this.morph,
    required this.onClosePinned,
    required this.t,
    required this.expandedHeight,
    required this.onMeasured,
    required this.onToggle,
    required this.name,
    required this.summary,
    required this.energy,
    required this.progress,
    required this.progressLabel,
    required this.progressDone,
    required this.progressTotal,
    required this.pulse,
    required this.quick,
    required this.onLeaf,
    required this.onTomorrow,
  });

  /// Lo que dice la hoja ahora (se va solo), o `null`.
  final LeafSay? bubble;

  /// El globo fijo (con X), o `null`.
  final LeafSay? pinned;
  final VoidCallback onClosePinned;

  /// En qué icono se transforma la hoja ahora.
  final LeafSay? morph;
  final double t;
  final double expandedHeight;
  final ValueChanged<double> onMeasured;
  final VoidCallback onToggle;
  final String? name;
  final DaySummary summary;
  final double? energy;
  final double progress;
  final String? progressLabel;
  final int progressDone;
  final int progressTotal;
  final int pulse;
  final List<_Quick> quick;
  final VoidCallback onLeaf;
  final VoidCallback onTomorrow;

  static LeafExpression _expressionOf(SayTone tone) => switch (tone) {
    SayTone.happy => LeafExpression.happy,
    SayTone.worried => LeafExpression.worried,
    SayTone.sad => LeafExpression.sad,
    SayTone.thinking => LeafExpression.thinking,
  };

  static const _leafBig = 112.0;
  static const _leafSmall = 48.0;
  static const _min = 72.0;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final hasName = name != null && name!.isNotEmpty;
    final greeting = hasName ? 'Hola, $name' : 'Hola';
    final expandedOpacity = (1 - t * 2.5).clamp(0.0, 1.0);
    final compactOpacity = ((t - 0.5) / 0.5).clamp(0.0, 1.0);
    final mood = _moodOf(summary.tone);
    final full = _leafBig + 10 + expandedHeight + 4;
    final height = lerpDouble(full, _min, t)!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final size = lerpDouble(_leafBig, _leafSmall, t)!;
        final left = lerpDouble((width - size) / 2, 16, t)!;
        final top = lerpDouble(0, (_min - size) / 2, t)!;
        return SizedBox(
          key: const ValueKey('home-header'),
          height: height,
          child: ClipRect(
            child: DecoratedBox(
              // Sin fondo propio: se ve el mismo degradado de la pantalla.
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: moody.stroke.withValues(alpha: 0.6 * t)),
                ),
              ),
              child: Stack(
                children: [
                  // Luces azules y verdes que se mueven por toda la sección
                  // (también plegada); se entibian si hay un aviso.
                  Positioned.fill(
                    child: _HeaderLights(
                      warm: summary.tone == DayTone.warning || summary.tone == DayTone.bad || pinned?.tone == SayTone.worried,
                      good: summary.tone == DayTone.good || bubble?.tone == SayTone.happy,
                    ),
                  ),
                  // Bloque desplegado: se desvanece al plegarse.
                  if (t < 1)
                    Positioned(
                      left: 16,
                      right: 16,
                      top: _leafBig + 10 - (full - height),
                      child: IgnorePointer(
                        ignoring: expandedOpacity < 0.5,
                        child: Opacity(
                          opacity: expandedOpacity,
                          child: _MeasureSize(
                            onSize: (size) => onMeasured(size.height),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _SummaryCard(summary: summary, onTomorrow: onTomorrow),
                                const SizedBox(height: 10),
                                // El avance del día, donde antes iba la energía.
                                if (progressLabel != null) ...[
                                  _DayProgress(progress: progress, label: progressLabel!, color: mood.color),
                                  const SizedBox(height: 8),
                                ],
                                Row(
                                  children: [
                                    for (final item in quick) ...[
                                      if (item != quick.first) const SizedBox(width: 6),
                                      Expanded(child: _QuickChip(item: item)),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Bloque plegado: saludo y resumen a la derecha de la hoja.
                  if (t > 0)
                    Positioned(
                      left: left + size + 12,
                      right: 44,
                      top: 0,
                      height: _min,
                      child: IgnorePointer(
                        ignoring: compactOpacity < 0.5,
                        child: Opacity(
                          opacity: compactOpacity,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onToggle,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  greeting,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(color: moody.textSecondary),
                                ),
                                Text(
                                  summary.title,
                                  key: const ValueKey('home-compact-title'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Botón para plegar y desplegar.
                  Positioned(
                    right: 8,
                    top: lerpDouble(4, (_min - 40) / 2, t)!,
                    child: IconButton(
                      key: const ValueKey('home-collapse'),
                      tooltip: t > 0.5 ? 'Desplegar' : 'Plegar',
                      visualDensity: VisualDensity.compact,
                      onPressed: onToggle,
                      icon: Transform.rotate(
                        angle: math.pi * t,
                        child: Icon(Icons.keyboard_arrow_up_rounded, color: moody.textMuted),
                      ),
                    ),
                  ),
                  // Hasta dos globos: el pasajero a la derecha y el fijo a la izquierda.
                  if (t < 0.5) ...[
                    Positioned(
                      top: 10,
                      right: 16,
                      width: (width - _leafBig) / 2 - 10,
                      child: Opacity(
                        opacity: (1 - t * 2).clamp(0.0, 1.0),
                        child: _LeafBubble(say: bubble, fromLeft: true),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 16,
                      width: (width - _leafBig) / 2 - 10,
                      child: Opacity(
                        opacity: (1 - t * 2).clamp(0.0, 1.0),
                        child: _LeafBubble(say: pinned, fromLeft: false, onClose: onClosePinned),
                      ),
                    ),
                  ],
                  Positioned(
                    left: left,
                    top: top,
                    child: MoodyLeaf(
                      key: const ValueKey('home-leaf'),
                      // Sin insignia: mientras habla, la hoja se vuelve el icono.
                      morph: morph == null ? null : _expressionOf(morph!.tone),
                      rings: false,
                      ambient: true,
                      size: size,
                      mood: mood,
                      energy: energy == null ? null : energy! / 100,
                      pulseToken: pulse,
                      onTap: onLeaf,
                      semanticLabel: 'Hoja de MoodyDo: ${summary.title}',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Informa el tamaño de su hijo tras cada maquetación.
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasureSize(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasureSize renderObject) => renderObject.onSize = onSize;
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size != _last) {
      _last = size;
      final reported = size;
      WidgetsBinding.instance.addPostFrameCallback((_) => onSize(reported));
    }
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.onTomorrow});

  final DaySummary summary;
  final VoidCallback onTomorrow;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = _moodOf(summary.tone).color;
    return _Breathing(
      color: color,
      child: Container(
        key: const ValueKey('home-summary'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: BoxDecoration(color: moody.surface, borderRadius: BorderRadius.circular(18)),
        child: Column(
          children: [
            Text(
              summary.title,
              key: const ValueKey('home-question'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 16),
            ),
            const SizedBox(height: 3),
            Text(
              summary.detail,
              key: const ValueKey('home-summary-detail'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5),
            ),
            if (summary.free) TextButton(key: const ValueKey('home-tomorrow'), onPressed: onTomorrow, child: const Text('Ver mañana')),
          ],
        ),
      ),
    );
  }
}

/// Brillo suave del color del día que respira detrás de lo importante.
class _Breathing extends StatefulWidget {
  const _Breathing({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  State<_Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<_Breathing> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath
        ..stop()
        ..value = 0.5;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _breath,
    builder: (context, child) {
      final value = Curves.easeInOut.transform(_breath.value);
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.24 + 0.2 * value),
              blurRadius: 20 + 16 * value,
              spreadRadius: 2 + 3 * value,
            ),
            BoxShadow(
              color: AppColors.cyan.withValues(alpha: 0.10 + 0.08 * value),
              blurRadius: 34,
              spreadRadius: 1,
            ),
          ],
        ),
        child: child,
      );
    },
    child: widget.child,
  );
}

/// Globo de diálogo junto a la hoja: aparece con un rebote y se va
/// encogiéndose.
class _LeafBubble extends StatelessWidget {
  const _LeafBubble({required this.say, required this.fromLeft, this.onClose});

  final LeafSay? say;

  /// Solo los fijos: la X que lo cierra.
  final VoidCallback? onClose;

  /// La hoja está a la izquierda del globo (el piquito apunta hacia ella).
  final bool fromLeft;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final current = say;
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
      reverseDuration: AppMotion.duration(context, const Duration(milliseconds: 260)),
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack, reverseCurve: Curves.easeInBack),
        alignment: fromLeft ? Alignment.bottomLeft : Alignment.bottomRight,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: current == null
          ? const SizedBox.shrink(key: ValueKey('no-bubble'))
          : Container(
              key: ValueKey('leaf-bubble-${current.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: moody.surface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(fromLeft ? 4 : 14),
                  bottomRight: Radius.circular(fromLeft ? 14 : 4),
                ),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: moody.isDark ? 0.3 : 0.08), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: onClose == null
                  ? Text(
                      current.text,
                      key: const ValueKey('leaf-bubble'),
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: 12.5),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            current.text,
                            key: const ValueKey('leaf-bubble-pinned'),
                            textAlign: TextAlign.center,
                            style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                        ),
                        GestureDetector(
                          key: const ValueKey('leaf-bubble-close'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onClose,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Icon(Icons.close_rounded, size: 15, color: moody.textMuted),
                          ),
                        ),
                      ],
                    ),
            ),
    );
  }
}

/// El avance del día: «1 de 3 hechas» con una línea que se llena.
class _DayProgress extends StatelessWidget {
  const _DayProgress({required this.progress, required this.label, required this.color});

  final double progress;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: [
          Icon(Icons.task_alt_rounded, size: 17, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            key: const ValueKey('home-progress'),
            style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress.clamp(0.0, 1.0)),
                duration: AppMotion.duration(context, const Duration(milliseconds: 500)),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) =>
                    LinearProgressIndicator(value: value, minHeight: 7, color: color, backgroundColor: moody.surfaceSunken),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Luces suaves (azules y verdes, un toque cálido si hay aviso) que se
/// desplazan despacio por toda la sección de arriba. Sin shaders.
class _HeaderLights extends StatefulWidget {
  const _HeaderLights({required this.warm, required this.good});

  final bool warm;
  final bool good;

  @override
  State<_HeaderLights> createState() => _HeaderLightsState();
}

class _HeaderLightsState extends State<_HeaderLights> with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_time.isAnimating) _time.repeat();
    } else {
      _time
        ..stop()
        ..value = 0.15;
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        key: const ValueKey('home-lights'),
        painter: _LightsPainter(
          time: _time,
          warm: widget.warm,
          good: widget.good,
          dark: context.moody.isDark,
        ),
      ),
    ),
  );
}

class _LightsPainter extends CustomPainter {
  _LightsPainter({required this.time, required this.warm, required this.good, required this.dark}) : super(repaint: time);

  final Animation<double> time;
  final bool warm;
  final bool good;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value * 2 * math.pi;
    final strength = dark ? 0.22 : 0.16;
    final lights = [
      (AppColors.electricBlue, 0.25, 0.30, 1.0, 0.0),
      (good ? AppColors.leaf : AppColors.cyan, 0.75, 0.40, 1.3, 2.1),
      (AppColors.leaf, 0.50, 0.80, 0.8, 4.2),
      if (warm) (AppColors.amber, 0.65, 0.20, 1.1, 1.0),
    ];
    for (final (color, x, y, speed, phase) in lights) {
      final center = Offset(
        size.width * (x + 0.18 * math.sin(t * speed + phase)),
        size.height * (y + 0.14 * math.cos(t * speed * 0.8 + phase)),
      );
      final radius = size.shortestSide * (0.55 + 0.1 * math.sin(t * speed * 1.3 + phase));
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: strength), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(_LightsPainter old) => old.warm != warm || old.good != good || old.dark != dark;
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.item});

  final _Quick item;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Material(
      color: moody.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey(item.key),
        borderRadius: BorderRadius.circular(14),
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.icon, size: 17, color: item.color),
                  if (item.count > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: item.color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        '${math.min(item.count, 99)}',
                        style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              // El nombre completo se reduce en vez de cortarse.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({super.key, required this.title, this.small = false});

  final String title;

  /// Título pequeño (por ejemplo, «Hoy» sobre el día).
  final bool small;

  @override
  Widget build(BuildContext context) => Padding(
    padding: small ? const EdgeInsets.only(top: 6, bottom: 4) : const EdgeInsets.only(top: 14, bottom: 8),
    child: Text(
      title,
      textAlign: TextAlign.center,
      style: small
          ? AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.4)
          : AppText.sectionTitle.copyWith(color: context.moody.textPrimary, fontSize: 17),
    ),
  );
}
