// Qué hace: Pantalla principal: responde "¿Qué tengo que hacer hoy?" con esfera,
//   progreso, línea de tiempo, lo que quedó por resolver, pendientes y notas.
// Usado por: screens/shell_screen.dart
// Depende de: models/task.dart, models/user_profile.dart, screens/flows.dart,
//   services/haptics.dart, state/app_controller.dart, theme/app_theme.dart,
//   widgets/day_timeline.dart, widgets/home_components.dart,
//   widgets/input_bar.dart, widgets/moody_orb.dart, widgets/ui_kit.dart, paquete
//   provider
// Notas: No contiene reglas; lee el estado derivado del controlador.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/day_timeline.dart';
import '../widgets/home_components.dart';
import '../widgets/input_bar.dart' show kFloatingBarClearance;
import '../widgets/moody_orb.dart';
import '../widgets/ui_kit.dart';
import 'flows.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.todayListKey,
    this.pendingListKey,
    required this.onCreateAt,
    this.creatingAt,
  });

  /// Hora en la que se está creando una actividad, para señalarla en el día.
  final ValueListenable<DateTime?>? creatingAt;

  /// Destinos de la animación de "tarea programada".
  final GlobalKey? todayListKey;
  final GlobalKey? pendingListKey;

  /// Abre la creación con esa fecha y hora.
  final ValueChanged<DateTime> onCreateAt;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _orbTaps = 0;

  /// Rango disponible del día: del primer inicio al último fin declarados.
  static (int?, int?) _availability(UserProfile profile, DateTime day) {
    final weekday = Weekday.values[day.weekday - 1];
    final ranges = profile.usualAvailability.where((range) => range.weekdays.contains(weekday));
    if (ranges.isEmpty) return (null, null);
    final from = ranges.map((range) => range.startMinuteOfDay).reduce((a, b) => a < b ? a : b);
    final until = ranges.map((range) => range.endMinuteOfDay).reduce((a, b) => a > b ? a : b);
    return (from, until);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final now = controller.now;
    final today = controller.todayTasks;
    final done = controller.completedToday.length;
    final energy = controller.displayedEnergy;
    final (from, until) = _availability(controller.profile, now);
    final name = controller.displayName?.trim();
    final pastDue = controller.tasks
        .where((task) => controller.isPastDue(task) && !_sameDay(task.scheduledDate, now))
        .toList();
    final unscheduled = controller.unscheduledTasks
        .where((task) => !pastDue.contains(task))
        .toList();
    final notes = controller.notes;

    void open(Task task) => AppFlows.openTask(context, task);
    void toggle(Task task) => AppFlows.toggleComplete(context, task);

    Widget tile(Task task) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TaskTile(
        task: task,
        showDay: true,
        onOpen: () => open(task),
        onToggleComplete: () => toggle(task),
      ),
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          key: const ValueKey('home-scroll-view'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, kFloatingBarClearance),
          children: [
            Center(
              child: MoodyOrb(
                size: 64,
                energy: energy == null ? null : energy / 100,
                progress: controller.todayProgress,
                pulseToken: controller.celebration + _orbTaps,
                onTap: () {
                  Haptics.selection();
                  setState(() => _orbTaps++);
                },
              ),
            ),
            const SizedBox(height: 2),
            if (name != null && name.isNotEmpty)
              Text(
                'Hola, $name',
                textAlign: TextAlign.center,
                style: AppText.greetingSmall.copyWith(color: moody.textSecondary),
              ),
            Text(
              '¿Qué tengo que hacer hoy?',
              key: const ValueKey('home-question'),
              textAlign: TextAlign.center,
              style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: 22),
            ),
            const SizedBox(height: 8),
            if (today.isNotEmpty) ...[
              Center(
                child: SizedBox(
                  width: 180,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: controller.todayProgress),
                      duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => LinearProgressIndicator(
                        key: const ValueKey('home-progress'),
                        value: value,
                        minHeight: 6,
                        color: AppColors.leaf,
                        backgroundColor: moody.stroke,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$done de ${today.length} listas',
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: moody.textSecondary),
              ),
              const SizedBox(height: 10),
            ],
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
                  : today.isEmpty && from == null
                  ? const EmptyState(
                      icon: Icons.spa_rounded,
                      color: AppColors.leaf,
                      title: 'Tu día está libre',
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
                        onOpen: open,
                        onToggle: toggle,
                        onCreateAt: widget.onCreateAt,
                      ),
                    ),
            ),
            if (pastDue.isNotEmpty) ...[
              const _SectionTitle(title: 'Por resolver'),
              ...pastDue.take(3).map(tile),
            ],
            if (unscheduled.isNotEmpty) ...[
              _SectionTitle(key: widget.pendingListKey, title: 'Pendientes'),
              ...unscheduled.take(3).map(tile),
            ],
            if (notes.isNotEmpty) ...[
              const _SectionTitle(title: 'Notas'),
              for (final note in notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: MoodyCard(
                    key: ValueKey('note-${note.id}'),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    depth: 2,
                    onTap: () => open(note),
                    child: Row(
                      children: [
                        Icon(Icons.sticky_note_2_outlined, size: 17, color: moody.textMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(note.title, style: AppText.body.copyWith(color: moody.textPrimary)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  static bool _sameDay(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;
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
