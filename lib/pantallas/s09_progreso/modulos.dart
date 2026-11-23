// Qué hace: 9 · «Lo que encontré»: las tarjetas de los módulos (PM), su carrusel,
//   las páginas «Ver qué hacer» (RE1–RE6) y cuánto falta sin datos (PR3).
// Usado por: pantallas/s09_progreso/progreso.dart,
//   pantallas/s11_notificaciones/panel.dart
// Depende de: algorithm/progress_modules.dart, models/task.dart,
//   models/user_profile.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/esfera.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s08_listas/categoria_lista.dart,
//   pantallas/s08_listas/hoja_lista.dart, pantallas/s10_cuenta/preferencias.dart,
//   state/app_controller.dart, paquete provider
import 'package:flutter/material.dart';
import '../../models/user_profile.dart';
import 'package:provider/provider.dart';

import '../../algorithm/progress_modules.dart';
import '../../models/task.dart';
import '../../state/app_controller.dart';
import '../flujos.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/esfera.dart';
import '../s00_lenguaje_visual/luz.dart';
import '../s00_lenguaje_visual/sesion.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s08_listas/categoria_lista.dart';
import '../s08_listas/hoja_lista.dart';
import '../s10_cuenta/preferencias.dart';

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
        GestureDetector(
          onHorizontalDragEnd: items.length < 2
              ? null
              : (details) {
                  final v = details.primaryVelocity ?? 0;
                  if (v.abs() < 120) return;
                  setState(() => _page = (page + (v < 0 ? 1 : -1)) % items.length);
                },
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
            child: ModuleCard(key: ValueKey('module-${items[page].code}'), module: items[page]),
          ),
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

/// `.find` del artifact: el tipo («Mejorar», «Va bien»), el título, la cifra
/// grande, las dos cifras a comparar o el orden, el consejo y su acción.
class ModuleCard extends StatelessWidget {
  const ModuleCard({super.key, required this.module});

  final ProgressModule module;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF0B9A64);
    const amber = Color(0xFFC46A00);
    final warn = !module.good;
    final glow = module.code == 'PM9' ? null : (warn ? const Color(0xFFEE8516) : AppColors.leaf);
    final tone = warn ? (moody.isDark ? AppColors.amber : amber) : green;
    return Container(
      padding: context.pad(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Superficie.de(context),
        borderRadius: BorderRadius.circular(context.px(18)),
        border: glow == null ? null : Border.all(color: glow.withValues(alpha: .4)),
        boxShadow: [
          if (glow != null) BoxShadow(color: glow.withValues(alpha: .45), blurRadius: context.px(28), spreadRadius: -context.px(12), offset: Offset(0, context.px(12))),
          ...?Superficie.sombra(context),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(module.kicker.toUpperCase(), style: AppText.caption.copyWith(color: module.code == 'PM9' ? moody.textMuted : tone, fontWeight: FontWeight.w800, letterSpacing: context.px(.7), fontSize: context.px(8.5))),
              ),
              if (module.isNew) Text('NUEVO', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(8.5))),
            ],
          ),
          SizedBox(height: context.px(2)),
          Text(module.title, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(15), height: 1.2)),
          if (module.big != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(6)),
              child: Text(module.big!, key: ValueKey('module-big-${module.code}'), style: AppText.headline.copyWith(color: module.good ? green : tone, fontSize: context.px(18), height: 1.15)),
            ),
          if (module.pair case final pair?)
            Padding(
              padding: EdgeInsets.only(top: context.px(8)),
              child: Row(
                children: [
                  Expanded(child: _PairBox(label: pair.leftLabel, value: pair.left, color: pair.leftGood ? green : tone)),
                  SizedBox(width: context.px(6)),
                  Expanded(child: _PairBox(label: pair.rightLabel, value: pair.right, color: pair.rightGood ? green : tone)),
                ],
              ),
            ),
          if (module.text != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(4)),
              child: Text(module.text!, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10))),
            ),
          if (module.bars.isNotEmpty)
            // `.bars`: el puesto, el nombre y una barra con el tiempo dedicado.
            Padding(
              padding: EdgeInsets.only(top: context.px(7)),
              child: Column(
                children: [
                  for (final (place, name, ratio) in module.bars)
                    Padding(
                      padding: EdgeInsets.only(bottom: context.px(4)),
                      child: Row(
                        children: [
                          SizedBox(
                            width: context.px(20),
                            child: Text(place, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
                          ),
                          SizedBox(
                            width: context.px(78),
                            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(10))),
                          ),
                          SizedBox(width: context.px(6)),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: ratio.clamp(0.04, 1.0),
                                minHeight: context.px(6),
                                backgroundColor: moody.textPrimary.withValues(alpha: .07),
                                color: module.good ? AppColors.leaf : AppColors.amber,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (module.tip != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(8)),
              child: Text(module.tip!, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(12))),
            ),
          if (module.action != ModuleAction.none && module.actionLabel != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(8)),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: context.px(150),
                  child: module.code == 'PM9'
                      ? MoodyButton.secondary(key: ValueKey('module-action-${module.code}'), label: module.actionLabel!, onPressed: () => runModuleAction(context, module))
                      : MoodyButton(key: ValueKey('module-action-${module.code}'), label: module.actionLabel!, onPressed: () => runModuleAction(context, module)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PairBox extends StatelessWidget {
  const _PairBox({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: context.pad(8, 8, 8, 8),
    decoration: BoxDecoration(color: Superficie.fondo(context), borderRadius: BorderRadius.circular(context.px(12))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.caption.copyWith(color: context.moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(9))),
        Text(value, style: AppText.headline.copyWith(color: color, fontSize: context.px(16))),
      ],
    ),
  );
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
  final picked = await Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      fullscreenDialog: true,
      builder: (context) {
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
    ),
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

/// PR3 · Sin datos todavía: cuánto falta para que Moody pueda decir algo.
class ModulesNeedData extends StatelessWidget {
  const ModulesNeedData({super.key, required this.resolved, required this.days});

  final int resolved;
  final int days;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget bar(String label, int value, int goal, Key key) => Padding(
      padding: EdgeInsets.only(top: context.px(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label: $value de $goal', key: key, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(10.5))),
          SizedBox(height: context.px(4)),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: (value / goal).clamp(0, 1), minHeight: context.px(7), color: AppColors.leaf, backgroundColor: Superficie.marcada(context)),
          ),
        ],
      ),
    );
    return Container(
      key: const ValueKey('modules-need-data'),
      padding: context.pad(14, 12, 14, 14),
      decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: Superficie.sombra(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aún te estoy conociendo', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(15))),
          Text('No invento conclusiones: necesito un poco más de uso para decirte algo cierto.', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
          bar('Días de uso', days.clamp(0, ProgressModules.minDays), ProgressModules.minDays, const ValueKey('need-days')),
          bar('Actividades resueltas', resolved.clamp(0, ProgressModules.minResolved), ProgressModules.minResolved, const ValueKey('need-resolved')),
        ],
      ),
    );
  }
}
