// Qué hace: Inicio: «Hola, nombre», resumen dinámico del día, hoja con aura, barra
//   de energía, accesos rápidos y la línea de tiempo con lo que quedó por resolver
//   y pendientes.
// Usado por: screens/shell_screen.dart
// Depende de: algorithm/day_summary.dart, models/task.dart,
//   models/user_profile.dart, screens/flows.dart, screens/notes_screen.dart,
//   screens/quick_lists_screen.dart, services/haptics.dart,
//   services/time_format.dart, state/app_controller.dart, theme/app_theme.dart,
//   widgets/activity_list_sheet.dart, widgets/day_timeline.dart,
//   widgets/home_components.dart, widgets/input_bar.dart,
//   widgets/moody_dialogs.dart, widgets/moody_leaf.dart, widgets/ui_kit.dart,
//   paquete provider
// Notas: Al desplazarse, la hoja se encoge a la izquierda y el saludo y el resumen
//   quedan a la derecha. No contiene reglas del algoritmo.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/day_summary.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_list_sheet.dart';
import '../widgets/day_timeline.dart';
import '../widgets/home_components.dart';
import '../widgets/input_bar.dart' show kFloatingBarClearance;
import '../widgets/moody_dialogs.dart' show energyColor;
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

class _HomeScreenState extends State<HomeScreen> {
  int _leafTaps = 0;
  bool _lowEnergyShown = false;
  bool _lowEnergyVisible = false;
  Timer? _lowEnergyTimer;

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
    _lowEnergyTimer?.cancel();
    super.dispose();
  }

  /// Con energía baja aparece un aviso breve que se va solo; no exige nada.
  void _maybeWarnLowEnergy(double? energy) {
    if (_lowEnergyShown || energy == null || energy >= kLowEnergyNotice) return;
    _lowEnergyShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _lowEnergyVisible = true);
      _lowEnergyTimer = Timer(const Duration(milliseconds: 2800), () {
        if (mounted) setState(() => _lowEnergyVisible = false);
      });
    });
  }

  void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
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
            LayoutBuilder(
              builder: (context, box) => CustomScrollView(
                key: const ValueKey('home-scroll-view'),
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _HomeHeader(
                      name: name,
                      summary: summary,
                      energy: energy,
                      progress: controller.todayProgress,
                      progressLabel: today.isEmpty ? null : '${controller.completedToday.length} de ${today.length} hechas',
                      pulse: controller.celebration + _leafTaps,
                      background: context.moody.background,
                      quick: quick,
                      onLeaf: () {
                        Haptics.selection();
                        setState(() => _leafTaps++);
                      },
                      onEnergy: () => AppFlows.openEnergy(context),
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
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, kFloatingBarClearance),
                    // Altura mínima: así el encabezado siempre puede plegarse del
                    // todo, aunque haya poco contenido debajo.
                    sliver: SliverToBoxAdapter(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (box.maxHeight - _HomeHeader.minHeight - kFloatingBarClearance - 4).clamp(0.0, double.infinity),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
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
                              _SectionTitle(key: widget.pendingListKey, title: 'Pendientes'),
                              ...unscheduled.take(3).map(tile),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: 8,
              child: IgnorePointer(
                child: AnimatedSlide(
                  offset: _lowEnergyVisible ? Offset.zero : const Offset(0, -0.6),
                  duration: AppMotion.duration(context, const Duration(milliseconds: 320)),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: _lowEnergyVisible ? 1 : 0,
                    duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
                    child: _LowEnergyNotice(energy: energy),
                  ),
                ),
              ),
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

/// Cabecera del Home. Desplegada: hoja grande, saludo, resumen del día,
/// energía y accesos rápidos. Al desplazar se pliega: la hoja se reduce a la
/// izquierda y el saludo y el resumen quedan a la derecha, siempre visibles.
class _HomeHeader extends SliverPersistentHeaderDelegate {
  _HomeHeader({
    required this.name,
    required this.summary,
    required this.energy,
    required this.progress,
    required this.progressLabel,
    required this.pulse,
    required this.background,
    required this.quick,
    required this.onLeaf,
    required this.onEnergy,
    required this.onTomorrow,
  });

  final String? name;
  final DaySummary summary;
  final double? energy;
  final double progress;
  final String? progressLabel;
  final int pulse;
  final Color background;
  final List<_Quick> quick;
  final VoidCallback onLeaf;
  final VoidCallback onEnergy;
  final VoidCallback onTomorrow;

  static const _leafBig = 112.0;
  static const _leafSmall = 48.0;
  static const _min = 76.0;
  static const minHeight = _min;
  static const _max = 370.0;

  @override
  double get minExtent => _min;

  @override
  double get maxExtent => _max;

  @override
  bool shouldRebuild(_HomeHeader old) =>
      old.summary.title != summary.title ||
      old.summary.detail != summary.detail ||
      old.summary.tone != summary.tone ||
      old.energy != energy ||
      old.progress != progress ||
      old.progressLabel != progressLabel ||
      old.pulse != pulse ||
      old.name != name ||
      old.background != background ||
      old.quick.map((q) => q.count).join() != quick.map((q) => q.count).join();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final moody = context.moody;
    final t = (shrinkOffset / (_max - _min)).clamp(0.0, 1.0);
    final hasName = name != null && name!.isNotEmpty;
    final greeting = hasName ? 'Hola, $name' : 'Hola';
    final expandedOpacity = (1 - t * 3).clamp(0.0, 1.0);
    final compactOpacity = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    final mood = _moodOf(summary.tone);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final size = lerpDouble(_leafBig, _leafSmall, t)!;
        final left = lerpDouble((width - size) / 2, 16, t)!;
        final top = lerpDouble(0, (_min - size) / 2, t)!;
        return ClipRect(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background.withValues(alpha: t * 0.94),
              border: Border(
                bottom: BorderSide(color: moody.stroke.withValues(alpha: t)),
              ),
            ),
            child: Stack(
              children: [
                // Bloque desplegado: sube y se desvanece al plegarse.
                Positioned(
                  left: 16,
                  right: 16,
                  top: _leafBig + 4 - shrinkOffset,
                  child: IgnorePointer(
                    ignoring: expandedOpacity < 0.5,
                    child: Opacity(
                      opacity: expandedOpacity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            greeting,
                            key: const ValueKey('home-greeting'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.greetingSmall.copyWith(color: moody.textSecondary),
                          ),
                          const SizedBox(height: 6),
                          _SummaryCard(summary: summary, progressLabel: progressLabel, onTomorrow: onTomorrow),
                          const SizedBox(height: 10),
                          _EnergyBar(energy: energy, onTap: onEnergy),
                          const SizedBox(height: 10),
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
                // Bloque plegado: saludo y resumen a la derecha de la hoja.
                // Sigue a la hoja: nunca se monta sobre ella.
                Positioned(
                  left: left + size + 12,
                  right: 16,
                  top: top + size / 2 - _min / 2,
                  height: _min,
                  child: IgnorePointer(
                    ignoring: compactOpacity < 0.5,
                    child: Opacity(
                      opacity: compactOpacity,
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: left,
                  top: top,
                  child: MoodyLeaf(
                    key: const ValueKey('home-leaf'),
                    size: size,
                    mood: mood,
                    energy: energy == null ? null : energy! / 100,
                    progress: progress,
                    pulseToken: pulse,
                    onTap: onLeaf,
                    semanticLabel: 'Hoja de MoodyDo: ${summary.title}',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.progressLabel, required this.onTomorrow});

  final DaySummary summary;
  final String? progressLabel;
  final VoidCallback onTomorrow;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = _moodOf(summary.tone).color;
    return Container(
      key: const ValueKey('home-summary'),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: moody.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.title,
                  key: const ValueKey('home-question'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 16),
                ),
                const SizedBox(height: 2),
                Text(
                  summary.detail,
                  key: const ValueKey('home-summary-detail'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5),
                ),
                if (progressLabel != null)
                  Text(
                    progressLabel!,
                    key: const ValueKey('home-progress'),
                    style: AppText.caption.copyWith(color: color, fontSize: 12, fontWeight: FontWeight.w800),
                  ),
              ],
            ),
          ),
          if (summary.free) TextButton(key: const ValueKey('home-tomorrow'), onPressed: onTomorrow, child: const Text('Ver mañana')),
        ],
      ),
    );
  }
}

class _EnergyBar extends StatelessWidget {
  const _EnergyBar({required this.energy, required this.onTap});

  final double? energy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = energyColor(energy);
    return Semantics(
      button: true,
      label: energy == null ? 'Energía: sin datos' : 'Energía: ${energy!.round()} %',
      child: InkWell(
        key: const ValueKey('energy-input'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              Icon(Icons.bolt_rounded, size: 18, color: color),
              const SizedBox(width: 4),
              Text(
                'Energía',
                style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: (energy ?? 0) / 100),
                    duration: AppMotion.duration(context, const Duration(milliseconds: 500)),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) =>
                        LinearProgressIndicator(value: value, minHeight: 8, color: color, backgroundColor: moody.surfaceSunken),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(energy == null ? '–' : '${energy!.round()} %', style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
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

class _LowEnergyNotice extends StatelessWidget {
  const _LowEnergyNotice({required this.energy});

  final double? energy;

  @override
  Widget build(BuildContext context) => Material(
    key: const ValueKey('low-energy-notice'),
    color: AppColors.red.withValues(alpha: 0.95),
    elevation: 6,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.battery_alert_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Tu energía está baja (${energy?.round() ?? 0} %). Prioriza lo esencial y date un respiro.',
              style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Text(
      title,
      textAlign: TextAlign.center,
      style: AppText.sectionTitle.copyWith(color: context.moody.textPrimary, fontSize: 17),
    ),
  );
}
