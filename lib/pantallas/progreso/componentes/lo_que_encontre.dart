// Qué hace: 9 · «Lo que encontré»: las tarjetas de los módulos (PM), su carrusel,
//   las páginas «Ver qué hacer» (RE1–RE6) y cuánto falta sin datos (PR3).
// Usado por: pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: algoritmo/lo_que_encontre.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/carrete_deslizable.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/tema.dart,
//   comun/navegacion/abrir_sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart, modelos/perfil.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart, paquete provider
import 'package:flutter/material.dart';
import '../../../modelos/perfil.dart';
import 'package:provider/provider.dart';

import '../../../algoritmo/lo_que_encontre.dart';
import '../../../modelos/actividad.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/componentes/carrete_deslizable.dart';
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/sesion_con_moody.dart';
import '../../../comun/diseno/tema.dart';
import '../../listas/pantallas/lista_de_categoria.dart';
import '../../../comun/componentes/hoja_de_actividades.dart';
import '../../cuenta/pantallas/editar_preferencias.dart';
import 'tarjeta_lo_que_encontre.dart';

/// PM1–PM9 · «Lo que encontré»: los módulos en un carrusel que se desliza,
/// primero lo que conviene mejorar. «Tu registro» (PM9) va aparte, al final.
class ModulesCarousel extends StatefulWidget {
  const ModulesCarousel({super.key, required this.modules});

  final List<ProgressModule> modules;

  @override
  State<ModulesCarousel> createState() => _ModulesCarouselState();
}

class _ModulesCarouselState extends State<ModulesCarousel> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final items = widget.modules;
    if (items.isEmpty) return const SizedBox.shrink();
    final page = _page % items.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: context.pad(2, 0, 2, 6),
          child: Row(
            children: [
              Expanded(child: Text('Lo que encontré', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(14)))),
              Text('${page + 1} de ${items.length}', key: const ValueKey('modules-count'), style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(10))),
            ],
          ),
        ),
        SwipeReel(
          page: page,
          onPage: (page) => setState(() => _page = page),
          gap: context.px(12),
          children: [for (final module in items) ModuleCard(key: ValueKey('module-${module.code}'), module: module)],
        ),
        if (items.length > 1)
          Padding(
            padding: EdgeInsets.only(top: context.px(8)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _page = i),
                    child: AnimatedContainer(
                      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
                      margin: EdgeInsets.symmetric(horizontal: context.px(2.5)),
                      width: context.px(i == page ? 14 : 5),
                      height: context.px(5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: (items[i].good ? moody.textMuted : AppColors.amber).withValues(alpha: i == page ? 1 : .5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// La acción de un módulo: «Ver qué hacer» abre su RE; las demás van directo.
Future<void> runModuleAction(BuildContext context, ProgressModule module) async {
  switch (module.action) {
    case ModuleAction.seeWhatToDo:
      final advice = module.advice;
      if (advice != null) await showModuleAdvice(context, advice);
    case ModuleAction.changePeriods:
      await openPeriodsEditor(context);
    case ModuleAction.reviewSleep:
      await openSleepEditor(context);
    case ModuleAction.seeActivities:
      final controller = context.read<AppController>();
      final from = controller.now.subtract(const Duration(days: 7));
      final week = controller.tasks.where((t) => !t.isNote && (t.scheduledDate?.isAfter(from) ?? false) && !(t.scheduledDate?.isAfter(controller.now) ?? true)).toList();
      await showActivityList(
        context,
        title: 'Tu registro',
        onOpen: (task) => AppFlows.openTask(context, task),
        sections: [
          ('Como se planificó', [for (final t in week.where((t) => t.isCompleted && t.rescheduleCount == 0)) ActivityEntry.task(t, detail: TaskLabels.when(t))]),
          ('Reprogramadas', [for (final t in week.where((t) => t.rescheduleCount > 0)) ActivityEntry.task(t, detail: TaskLabels.when(t))]),
          ('No realizadas', [for (final t in week.where((t) => t.resolution == TaskResolution.notDone)) ActivityEntry.task(t, detail: TaskLabels.when(t))]),
        ],
      );
    case ModuleAction.none:
      break;
  }
}

/// RE1–RE6 · «Ver qué hacer»: la acción sugerida es el botón principal; no
/// lleva «Te recomiendo esta», porque no compara opciones. «Entendido» cierra y
/// la recomendación sigue en Progreso mientras el dato no cambie.
Future<void> showModuleAdvice(BuildContext context, ModuleAdvice advice) async {
  final picked = await openMoodySession<String>(
    context,
      (context) {
        final moody = context.moody;
        return SessionScaffold(
          key: ValueKey('advice-${advice.code}'),
          eyebrow: advice.topic,
          message: advice.title,
          detail: advice.text,
          orb: OrbMood.learn,
          tone: StageTone.purple,
          confirmClose: false,
          actions: [
            for (final (i, (key, label)) in advice.actions.indexed)
              if (i == 0 && key != 'ok')
                MoodyButton(key: ValueKey('advice-$key'), label: label, glow: StageTone.purple.colorFor(moody.isDark), onPressed: () => Navigator.pop(context, key))
              else if (key == 'ok')
                MoodyButton.link(key: const ValueKey('advice-ok'), label: label, onPressed: () => Navigator.pop(context, key))
              else
                MoodyButton.secondary(key: ValueKey('advice-$key'), label: label, onPressed: () => Navigator.pop(context, key)),
          ],
          body: const SizedBox.shrink(),
        );
      },
  );
  if (picked == null || picked == 'ok' || picked == 'ok-main' || picked == 'keep' || !context.mounted) return;
  final controller = context.read<AppController>();
  if (picked.startsWith('plan-category:')) {
    // Planifica lo primero pendiente de esa categoría; si no hay, abre su lista.
    final name = picked.substring('plan-category:'.length);
    final pending = controller.tasks.where((t) => t.isActive && !t.isNote && t.category == name && t.scheduledStart == null).toList();
    if (pending.isNotEmpty) {
      await AppFlows.plan(context, pending.first, startWithOptions: true);
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CategoryListScreen(category: name)));
    }
    return;
  }
  if (picked.startsWith('move-category:')) {
    // Las de los próximos 7 días que no están en una franja productiva.
    final name = picked.substring('move-category:'.length);
    final limit = controller.now.add(const Duration(days: 7));
    final periods = controller.profile.productivePeriods;
    final move = controller.tasks.where((t) => t.isActive && !t.isFixed && (t.category ?? 'Sin categoría') == name && (t.scheduledStart?.isAfter(controller.now) ?? false) && t.scheduledStart!.isBefore(limit) && !periods.contains(ProductivePeriod.ofHour(t.scheduledStart!.hour))).toList();
    await _rescheduleEach(context, move, 'Esta semana no hay nada de $name por mover.');
    return;
  }
  if (picked.startsWith('remind-duration:')) {
    final parts = picked.split(':');
    await controller.remindDuration(parts[1], int.parse(parts[2]));
    if (context.mounted) AppFlows.showResult(context, const ActionResult('Listo: te lo recuerdo al poner la duración.'));
    return;
  }
  switch (picked) {
    case 'separate':
      await _rescheduleEach(context, ProgressModules.crossings(controller.tasks, controller.now), 'Ya no hay cruces próximos.');
    case 'change-periods':
      await openPeriodsEditor(context);
    case 'reminder-off':
      await controller.turnOffMarkReminder();
      if (context.mounted) AppFlows.showResult(context, const ActionResult('Recordatorio apagado.'));
    case 'change-priorities':
      await openCategoriesEditor(context);
    case 'see-missed':
      final missed = controller.tasks.where((t) => t.resolution == TaskResolution.notDone || controller.isPastDue(t)).toList();
      await showActivityList(
        context,
        title: 'Dónde fallaron',
        onOpen: (task) => AppFlows.openTask(context, task),
        sections: [('Sin hacer', [for (final t in missed) ActivityEntry.task(t, detail: TaskLabels.when(t))])],
      );
    case 'plan-pending':
      final pending = controller.tasks.where((t) => t.isActive && (t.scheduledDate == null || controller.isPastDue(t))).toList();
      if (pending.isEmpty) {
        AppFlows.showResult(context, const ActionResult('No tienes nada pendiente por planificar.'));
      } else {
        await AppFlows.plan(context, pending.first.withoutSchedule().copyWith(durationMinutes: pending.first.durationMinutes));
      }
  }
}

/// Reprograma una por una; si se cierra una sin elegir, no sigue con las demás.
Future<void> _rescheduleEach(BuildContext context, List<Task> tasks, String none) async {
  if (tasks.isEmpty) return AppFlows.showResult(context, ActionResult(none));
  for (final task in tasks) {
    if (!context.mounted) return;
    if (!await AppFlows.plan(context, task, startWithOptions: true)) return;
  }
}
