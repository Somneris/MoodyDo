// Qué hace: 7 · El día (AG3–AG5): la rejilla que se desplaza y lo que no tiene
//   hora.
// Usado por: pantallas/agenda/pantallas/pantalla_agenda.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/crear/componentes/barra_de_crear.dart, paquete provider
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';
import '../../../modelos/actividad.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import 'rejilla_del_dia.dart';
import '../../crear/componentes/barra_de_crear.dart' show kFloatingBarClearance;
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/navegacion/flujos.dart';

/// Rejilla de 24 horas de un día; empieza mostrando desde las 7.
class DayGridView extends StatefulWidget {
  const DayGridView({
    super.key,
    required this.day,
    required this.tasks,
    required this.creatingAt,
    required this.onCreateAt,
    required this.onOpenRoutine,
    this.focusId,
    this.showUnmarked = false,
  });

  final String? focusId;
  final bool showUnmarked;
  final DateTime day;
  final List<Task> tasks;
  final ValueListenable<DateTime?>? creatingAt;
  final ValueChanged<DateTime> onCreateAt;
  final ValueChanged<RoutineBlock> onOpenRoutine;

  @override
  State<DayGridView> createState() => _DayGridViewState();
}

class _DayGridViewState extends State<DayGridView> {
  late final _scroll = ScrollController(initialScrollOffset: _initial());

  /// Empieza en las 7, o una hora antes de lo que se viene a ver.
  double _initial() {
    for (final task in widget.tasks) {
      final start = task.scheduledStart;
      if (widget.focusId != null && task.id == widget.focusId && start != null) return ((start.hour - 1).clamp(0, 18)) * DayGrid.hourHeight;
    }
    return 7 * DayGrid.hourHeight;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    return ListView(
      key: const ValueKey('page-title-Calendario'),
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(12, 6, 16, kFloatingBarClearance + MediaQuery.paddingOf(context).bottom),
      children: [
        ValueListenableBuilder<DateTime?>(
          valueListenable: widget.creatingAt ?? const _NoSlot(),
          builder: (context, creatingAt, _) => DayGrid(
            day: widget.day,
            tasks: widget.tasks,
            now: controller.now,
            routines: controller.routinesOn(widget.day),
            creatingAt: creatingAt,
            onOpen: (task) => AppFlows.openTask(context, task),
            onCreateAt: widget.onCreateAt,
            onOpenRoutine: widget.onOpenRoutine,
            focusId: widget.focusId,
            showUnmarked: widget.showUnmarked,
          ),
        ),
      ],
    );
  }
}

/// Tarjeta delgada de una actividad sin hora, para no quitarle sitio a la rejilla.
class UntimedTile extends StatelessWidget {
  const UntimedTile({super.key, required this.task, required this.onOpen, required this.onToggle});

  final Task task;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = task.isEvent ? AppColors.electricBlue : AppColors.leafDeep;
    return MoodyCard(
      key: ValueKey('untimed-${task.id}'),
      depth: 0,
      color: moody.surfaceSunken,
      padding: EdgeInsets.zero,
      onTap: onOpen,
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            const SizedBox(width: 10),
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(
                  color: task.isCompleted ? moody.textMuted : moody.textPrimary,
                  fontSize: context.px(8.9),
                  decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            if (!task.isEvent)
              IconButton(
                key: ValueKey('untimed-check-${task.id}'),
                tooltip: task.isCompleted ? 'Marcar como pendiente' : 'Completar',
                visualDensity: VisualDensity.compact,
                onPressed: onToggle,
                icon: Icon(
                  task.isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: task.isCompleted ? AppColors.leafDeep : moody.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NoSlot extends ValueListenable<DateTime?> {
  const _NoSlot();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  DateTime? get value => null;
}
