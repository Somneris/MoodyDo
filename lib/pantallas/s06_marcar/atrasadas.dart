// Qué hace: 6 · La lista de atrasadas (AT1, AT4): se resuelven una por una y vuelve
//   a ella.
// Usado por: pantallas/s01_reposo/reposo.dart, pantallas/s08_listas/listas.dart,
//   pantallas/s11_notificaciones/panel.dart
// Depende de: models/task.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/escenario.dart,
//   pantallas/s00_lenguaje_visual/esfera.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, state/app_controller.dart, paquete
//   provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/task.dart';
import '../../state/app_controller.dart';
import '../flujos.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/escenario.dart';
import '../s00_lenguaje_visual/esfera.dart';
import '../s00_lenguaje_visual/luz.dart';
import '../s00_lenguaje_visual/sesion.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';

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
                      decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(Medidas.radioOpcion)), boxShadow: Superficie.sombra(context)),
                      child: InkWell(
                        key: ValueKey('overdue-${original.id}'),
                        borderRadius: BorderRadius.circular(context.px(Medidas.radioOpcion)),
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
