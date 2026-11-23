// Qué hace: 6 · La lista de atrasadas (AT1, AT4): se resuelven una por una y vuelve
//   a ella.
// Usado por: pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/notificaciones/pantallas/pantalla_notificaciones.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/esfera_moody.dart, comun/componentes/sesion_con_moody.dart,
//   comun/diseno/escala.dart, comun/diseno/luz_de_fondo.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   comun/navegacion/abrir_sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../modelos/actividad.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/sesion_con_moody.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// AT1–AT4: resolver lo atrasado. Con una sola, va directo a «¿La hiciste?»;
/// con varias, muestra la lista y vuelve a ella hasta terminar.
Future<void> resolveOverdueList(BuildContext context) async {
  final controller = context.read<AppController>();
  final overdue = controller.tasks.where((t) => !t.isNote && controller.isPastDue(t)).toList();
  if (overdue.isEmpty) return;
  if (overdue.length == 1) return AppFlows.complete(context, overdue.single);
  await openMoodySession<void>(context, (_) => OverdueListSession(tasks: overdue));
}

class OverdueListSession extends StatefulWidget {
  const OverdueListSession({super.key, required this.tasks});

  /// Las que estaban atrasadas al abrir, en orden.
  final List<Task> tasks;

  @override
  State<OverdueListSession> createState() => _OverdueListSessionState();
}

class _OverdueListSessionState extends State<OverdueListSession> {
  Future<void> _resolve(Task task) async {
    await AppFlows.complete(context, task);
    if (!mounted) return;
    final controller = context.read<AppController>();
    final left = widget.tasks.any((t) => _pending(controller, t));
    final route = ModalRoute.of(context);
    if (!left && route != null && route.isCurrent) Navigator.of(context).pop();
  }

  static bool _pending(AppController controller, Task task) {
    final current = controller.taskById(task.id);
    return current != null && controller.isPastDue(current);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final left = widget.tasks.where((t) => _pending(controller, t)).length;
    final started = left < widget.tasks.length;
    return SessionScaffold(
      key: const ValueKey('overdue-list'),
      eyebrow: 'Por resolver',
      message: started ? 'Te ${left == 1 ? 'falta' : 'faltan'} $left' : '$left actividades atrasadas',
      detail: 'Elige una. Al terminar, vuelves aquí.',
      orb: OrbMood.alert,
      tone: StageTone.orange,
      confirmClose: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final original in widget.tasks)
            () {
              final task = controller.taskById(original.id);
              final pending = task != null && controller.isPastDue(task);
              final shown = task ?? original;
              return Padding(
                padding: EdgeInsets.only(bottom: context.px(6)),
                child: Opacity(
                  opacity: pending ? 1 : .5,
                  child: Material(
                    color: Colors.transparent,
                    child: Ink(
                      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(DesignSizes.optionRadius)), boxShadow: MoodySurface.shadow(context)),
                      child: InkWell(
                        key: ValueKey('overdue-${original.id}'),
                        borderRadius: BorderRadius.circular(context.px(DesignSizes.optionRadius)),
                        onTap: pending ? () => _resolve(task) : null,
                        child: Padding(
                          padding: context.pad(12, 9, 12, 9),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      shown.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body.copyWith(color: pending ? AppColors.electricBlue : moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)),
                                    ),
                                    SizedBox(height: context.px(3)),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            TaskLabels.when(original),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppText.caption.copyWith(color: pending ? const Color(0xFFD9730C) : moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5)),
                                          ),
                                        ),
                                        TaskMiniIcons(task: shown),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: context.px(8)),
                              Text(
                                pending ? 'Resolver ›' : (task == null ? 'Quitada' : (task.isCompleted ? 'Hecha' : (task.isActive ? 'Reagendada' : 'Resuelta'))),
                                style: AppText.pill.copyWith(color: pending ? AppColors.leafDeep : moody.textMuted, fontSize: context.px(10)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}
