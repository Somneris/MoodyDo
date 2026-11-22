// Qué hace: 8 · Una lista rápida (importantes, reprogramadas, todas) y la lista
//   vacía (LIS4).
// Usado por: pantallas/s08_listas/listas.dart
// Depende de: models/task.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s07_agenda/fila_actividad.dart, services/time_format.dart,
//   state/app_controller.dart, paquete provider
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../models/task.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s07_agenda/fila_actividad.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../flujos.dart';

/// Página de una lista rápida del Home, con una línea que explica para qué sirve.
class _ListPage extends StatelessWidget {
  const _ListPage({required this.title, required this.why, required this.children, required this.listKey});

  final String title;
  final String why;
  final List<Widget> children;
  final Key listKey;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Scaffold(
      backgroundColor: moody.background,
      appBar: AppBar(
        backgroundColor: moody.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(title, style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            key: listKey,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: AppSurfaces.tonal(AppColors.electricBlue, radius: 14, alpha: 0.07),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.electricBlue),
                    const SizedBox(width: 8),
                    Expanded(child: Text(why, style: AppText.caption.copyWith(color: moody.textPrimary))),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Tareas y eventos abiertos según su prioridad.
class ImportantScreen extends StatelessWidget {
  const ImportantScreen({super.key});

  static List<Task> activeOf(AppController controller) =>
      controller.tasks.where((task) => task.isActive && !task.isNote && task.importance != null).toList();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final active = activeOf(controller);
    final groups = [
      for (final level in const [3, 2, 1])
        (level, active.where((task) => task.importance == level).toList()..sort(_byDate)),
    ];
    return _ListPage(
      title: 'Importantes',
      listKey: const ValueKey('important-list'),
      why: 'La prioridad es el factor que más pesa al recomendar un horario: lo importante se ubica antes y en tus mejores momentos.',
      children: [
        if (active.isEmpty)
          const EmptyState(icon: Icons.flag_rounded, title: 'No hay actividades pendientes con prioridad.'),
        for (final (level, tasks) in groups)
          if (tasks.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
              child: Row(
                children: [
                  Icon(Icons.flag_rounded, size: 18, color: AppColors.priority(level)),
                  const SizedBox(width: 6),
                  Text('Prioridad ${TaskLabels.priority(level).toLowerCase()}', style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8))),
                  const Spacer(),
                  Text('${tasks.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
                ],
              ),
            ),
            for (final task in tasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TaskTile(
                  task: task,
                  showDay: true,
                  onOpen: () => AppFlows.openTask(context, task),
                  onToggleComplete: () => AppFlows.toggleComplete(context, task),
                ),
              ),
          ],
      ],
    );
  }
}

int _byDate(Task a, Task b) {
  final x = a.scheduledStart ?? a.scheduledDate ?? a.deadline;
  final y = b.scheduledStart ?? b.scheduledDate ?? b.deadline;
  if (x == null && y == null) return 0;
  if (x == null) return 1;
  if (y == null) return -1;
  return x.compareTo(y);
}

/// Actividades cuyo horario cambió, con el original frente al actual.
class RescheduledScreen extends StatelessWidget {
  const RescheduledScreen({super.key});

  static List<Task> of(AppController controller) => controller.tasks
      .where((task) => !task.isNote && task.resolution != TaskResolution.cancelled && (task.rescheduleCount > 0 || task.reagendaCount > 0))
      .toList()
    ..sort(_byDate);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final tasks = of(controller);
    final today = controller.now;
    String moment(DateTime? value) =>
        value == null ? 'sin horario' : '${TaskLabels.day(value, today: today).toLowerCase()} ${TimeFormat.clock(value)}';
    return _ListPage(
      title: 'Reprogramadas',
      listKey: const ValueKey('rescheduled-list'),
      why: 'Actividades que cambiaron de horario. Si una categoría se mueve mucho, MoodyDo deja más margen y lo tiene en cuenta al proponer.',
      children: [
        if (tasks.isEmpty)
          const EmptyState(icon: Icons.update_rounded, title: 'Nada se ha reprogramado.'),
        for (final task in tasks)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MoodyCard(
              key: ValueKey('rescheduled-${task.id}'),
              depth: 2,
              onTap: () => AppFlows.openTask(context, task),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(task.title, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: AppSurfaces.tonal(task.reagendaCount > 0 ? AppColors.flame : AppColors.amber, radius: 10, alpha: 0.14),
                        child: Text(
                          task.reagendaCount > 0 ? 'Por no hacerla a tiempo' : 'Nueva planificación',
                          style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: context.px(7.2), fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.event_rounded, size: 15, color: moody.textMuted),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          moment(task.originalScheduledStart),
                          style: AppText.caption.copyWith(color: moody.textMuted, decoration: TextDecoration.lineThrough),
                        ),
                      ),
                      Icon(Icons.arrow_right_alt_rounded, size: 18, color: moody.textMuted),
                      Flexible(
                        child: Text(
                          moment(task.scheduledStart ?? task.scheduledDate),
                          style: AppText.caption.copyWith(color: AppColors.electricBlue, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Se movió ${task.rescheduleCount + task.reagendaCount} ${task.rescheduleCount + task.reagendaCount == 1 ? 'vez' : 'veces'}${task.isCompleted ? ' · completada' : ''}',
                    style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
