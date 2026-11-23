// Qué hace: 8 · Una lista rápida (importantes, reprogramadas, todas) y la lista
//   vacía (LIS4).
// Usado por: pantallas/listas/pantallas/pantalla_listas.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart,
//   pantallas/agenda/componentes/fila_de_actividad.dart,
//   servicios/formato_de_hora.dart, paquete provider
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../agenda/componentes/fila_de_actividad.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../../comun/componentes/pagina_de_lista.dart';

/// Página de una lista rápida del Home, con una línea que explica para qué sirve.
class _ListPage extends StatelessWidget {
  const _ListPage({required this.title, required this.why, required this.children, required this.listKey});

  final String title;
  final String why;
  final List<Widget> children;
  final Key listKey;

  @override
  Widget build(BuildContext context) => ListPage(
    title: title,
    subtitle: why,
    children: [
      SizedBox(height: context.px(16)),
      Column(key: listKey, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ],
  );
}

/// Tareas y eventos abiertos según su prioridad.
/// «Todas»: lo atrasado, hoy, lo que viene y lo que no tiene fecha.
class AllActivitiesScreen extends StatelessWidget {
  const AllActivitiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final now = controller.now;
    final today = DateTime(now.year, now.month, now.day);
    final active = controller.tasks.where((task) => task.isActive && !task.isNote).toList()..sort(_byDate);
    DateTime? day(Task task) {
      final value = task.scheduledDate;
      return value == null ? null : DateTime(value.year, value.month, value.day);
    }

    final late = active.where(controller.isPastDue).toList();
    final rest = active.where((task) => !late.contains(task)).toList();
    final groups = [
      ('Atrasadas', late, true),
      ('Hoy', rest.where((task) => day(task) == today).toList(), false),
      ('Próximas', rest.where((task) => day(task)?.isAfter(today) ?? false).toList(), false),
      ('Sin fecha', rest.where((task) => day(task) == null).toList(), false),
    ];
    return _ListPage(
      title: 'Todas',
      listKey: const ValueKey('all-list'),
      why: '${active.length} ${active.length == 1 ? 'actividad pendiente' : 'actividades pendientes'}.',
      children: [
        if (active.isEmpty) const ListEmpty(title: 'No tienes nada pendiente', message: 'Lo que crees aparecerá aquí.'),
        for (final (title, tasks, warn) in groups)
          if (tasks.isNotEmpty) ...[
            ListGroupTitle('$title · ${tasks.length}', warn: warn),
            SizedBox(height: context.px(4)),
            for (final task in tasks) _tile(context, task),
          ],
      ],
    );
  }
}

Widget _tile(BuildContext context, Task task, {Widget? footer}) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: TaskTile(
    task: task,
    showDay: true,
    footer: footer,
    onOpen: () => AppFlows.openTask(context, task),
    onToggleComplete: () => AppFlows.toggleComplete(context, task),
  ),
);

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
      why: 'La prioridad es el factor que más pesa: lo importante va antes y en tus mejores momentos.',
      children: [
        if (active.isEmpty)
          const ListEmpty(title: 'Nada importante pendiente', message: 'Aquí verás lo que tiene importancia alta, media o baja.'),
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
      why: 'Lo que cambió de horario, desde cuándo y cuántas veces.',
      children: [
        if (tasks.isEmpty)
          const ListEmpty(title: 'Nada reprogramado', message: 'Aquí verás lo que cambió de horario y cuántas veces.'),
        for (final (title, group) in [
          ('Pendientes', tasks.where((task) => task.isActive).toList()),
          ('Completadas', tasks.where((task) => !task.isActive).toList()),
        ])
          if (group.isNotEmpty) ...[
            ListGroupTitle('$title · ${group.length}'),
            SizedBox(height: context.px(4)),
            for (final task in group)
              KeyedSubtree(
                key: ValueKey('rescheduled-${task.id}'),
                child: _tile(
                  context,
                  task,
                  footer: Text.rich(
                    TextSpan(
                      children: [
                        if (task.originalScheduledStart != null) ...[
                          TextSpan(text: moment(task.originalScheduledStart), style: const TextStyle(decoration: TextDecoration.lineThrough)),
                          const TextSpan(text: '  ·  '),
                        ],
                        TextSpan(text: '${task.reagendaCount > 0 ? 'no se hizo a tiempo' : 'la moviste'} ${task.rescheduleCount + task.reagendaCount} ${task.rescheduleCount + task.reagendaCount == 1 ? 'vez' : 'veces'}'),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(7.6)),
                  ),
                ),
              ),
          ],
      ],
    );
  }
}
