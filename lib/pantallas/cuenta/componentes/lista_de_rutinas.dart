// Qué hace: 10 · Las rutinas con las tarjetas de las listas, en la cuenta y en la
//   configuración inicial.
// Usado por: pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart
// Depende de: comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   modelos/actividad.dart, modelos/rutina.dart,
//   pantallas/agenda/componentes/fila_de_actividad.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   servicios/formato_de_hora.dart
import 'package:flutter/material.dart';

import '../../../comun/componentes/pagina_de_lista.dart';
import '../../../comun/diseno/escala.dart';
import '../../../modelos/actividad.dart';
import '../../../modelos/rutina.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../agenda/componentes/fila_de_actividad.dart';
import '../../agenda/pantallas/detalle_de_actividad.dart';

/// Las rutinas, con las mismas tarjetas de las listas. En lugar de la hora,
/// cada cuánto se repite.
class RoutineList extends StatelessWidget {
  const RoutineList({super.key, required this.routines, required this.categories, this.onChanged, this.onSave, this.onSaved, required this.onDelete});

  /// Guarda sin cerrar la hoja; [onSaved] sigue cuando ya se cerró.
  final Future<bool> Function(BuildContext context, Routine routine, Task edited, RoutineRule rule)? onSave;
  final ValueChanged<Routine>? onSaved;

  final List<Routine> routines;
  final List<String> categories;

  /// Se cambió una: lo editado y su regla.
  final void Function(Routine routine, Task edited, RoutineRule rule)? onChanged;
  final ValueChanged<Routine> onDelete;

  static String when(Routine routine) {
    final template = routine.template;
    if (!routine.timed) return template.allDay ? '${routine.rule.compact} · todo el día' : routine.rule.compact;
    final end = template.hasKnownDuration ? ' – ${TimeFormat.clockMinutes((routine.startMinute + routine.minutes) % 1440)}' : '';
    return '${routine.rule.compact} · ${TimeFormat.clockMinutes(routine.startMinute)}$end';
  }

  Future<void> _open(BuildContext context, Routine routine) async {
    final result = await showTaskDetail(context, routine.template, categories: categories, routine: routine, templateOnly: true, onSaveRoutine: onSave == null ? null : (sheet, edited, rule) => onSave!(sheet, routine, edited, rule ?? routine.rule));
    if (result == null || !context.mounted) return;
    if (result.action == TaskDetailAction.delete) {
      onDelete(routine);
    } else if (result.action == TaskDetailAction.save) {
      if (result.saved) {
        onSaved?.call(routine);
      } else {
        onChanged?.call(routine, result.task, result.rule ?? routine.rule);
      }
    }
  }

  @override
  Widget build(BuildContext context) => routines.isEmpty
      ? const SizedBox(key: ValueKey('routines-empty'), width: double.infinity)
      : ListGroup(
          title: 'Se repiten',
          icon: Icons.repeat_rounded,
          color: const Color(0xFF17A2B8),
          count: routines.length,
          children: [
            for (final routine in routines)
              Padding(
                key: ValueKey('routine-${routine.template.title}'),
                padding: EdgeInsets.only(bottom: context.px(4)),
                child: TaskTile(task: routine.template, boxed: true, whenText: when(routine), onOpen: () => _open(context, routine), onToggleComplete: () {}),
              ),
          ],
        );
}
