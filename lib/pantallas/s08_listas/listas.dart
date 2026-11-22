// Qué hace: 8 · Listas (LIS1): por resolver, todas, Notas, importantes,
//   reprogramadas y cada categoría.
// Usado por: pantallas/s07_agenda/agenda.dart
// Depende de: pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s08_listas/categoria_lista.dart,
//   pantallas/s08_listas/hoja_lista.dart, pantallas/s08_listas/lista_rapida.dart,
//   pantallas/s08_listas/notas.dart, services/haptics.dart,
//   state/app_controller.dart, paquete provider
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../services/haptics.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/tema.dart';
import 'hoja_lista.dart';
import '../s00_lenguaje_visual/luz.dart';
import '../s00_lenguaje_visual/componentes.dart';
import 'categoria_lista.dart';
import '../flujos.dart';
import 'notas.dart';
import 'lista_rapida.dart';

class ListsScreen extends StatelessWidget {
  const ListsScreen({super.key});

  void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final pastDue = controller.tasks.where((task) => controller.isPastDue(task) && !task.isNote).toList();
    final all = controller.tasks.where((task) => task.isActive && !task.isNote).length;
    return Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: StageTone.blue,
        band: .22,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('lists-back'),
                    tooltip: 'Volver',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 28),
                  ),
                  Text('Listas', style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 10),
              if (pastDue.isNotEmpty)
                _WarnRow(
                  count: pastDue.length,
                  onTap: () => showActivityList(
                    context,
                    title: 'Por resolver',
                    onOpen: (task) => AppFlows.complete(context, task),
                    empty: 'No tienes nada atrasado.',
                    sections: [
                      ('Atrasadas', [for (final task in pastDue) ActivityEntry.task(task, detail: TaskLabels.when(task))]),
                    ],
                  ),
                ),
              _Group(
                children: [
                  _Row(
                    key: const ValueKey('lists-all'),
                    icon: Icons.view_agenda_rounded,
                    label: 'Todas',
                    count: all,
                    onTap: () => showActivityList(
                      context,
                      title: 'Todas',
                      onOpen: (task) => AppFlows.openTask(context, task),
                      empty: 'No tienes nada pendiente.',
                      sections: [
                        (
                          'Pendientes',
                          [for (final task in controller.tasks.where((task) => task.isActive && !task.isNote)) ActivityEntry.task(task, detail: TaskLabels.when(task))],
                        ),
                      ],
                    ),
                  ),
                  _Row(
                    key: const ValueKey('quick-notes'),
                    icon: Icons.sticky_note_2_rounded,
                    label: 'Notas',
                    hint: 'cosas sin fecha',
                    count: controller.notes.length,
                    onTap: () => _open(context, const NotesScreen()),
                  ),
                  _Row(
                    key: const ValueKey('quick-important'),
                    icon: Icons.flag_rounded,
                    label: 'Importantes',
                    count: ImportantScreen.activeOf(controller).where((task) => task.importance == 3).length,
                    onTap: () => _open(context, const ImportantScreen()),
                  ),
                  _Row(
                    key: const ValueKey('quick-rescheduled'),
                    icon: Icons.update_rounded,
                    label: 'Reprogramadas',
                    count: RescheduledScreen.of(controller).where((task) => task.isActive).length,
                    onTap: () => _open(context, const RescheduledScreen()),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
                child: Text('CATEGORÍAS', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, letterSpacing: 1)),
              ),
              _Group(
                children: [
                  for (final category in controller.activeCategories)
                    _Row(
                      key: ValueKey('lists-category-$category'),
                      dot: TaskLabels.categoryColor(category),
                      label: category,
                      count: controller.tasks.where((task) => task.isActive && task.category == category).length,
                      onTap: () => _open(context, CategoryListScreen(category: category)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WarnRow extends StatelessWidget {
  const _WarnRow({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Color.alphaBlend(AppColors.amber.withValues(alpha: .14), context.moody.surfaceRaised),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: AppColors.amber.withValues(alpha: .55))),
      child: InkWell(
        key: const ValueKey('lists-overdue'),
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Expanded(child: Text('Por resolver', style: AppText.pill.copyWith(color: const Color(0xFFC46A00), fontSize: context.px(9.8)))),
              Text('$count ›', style: AppText.pill.copyWith(color: const Color(0xFFC46A00), fontSize: context.px(9.8))),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      decoration: BoxDecoration(color: moody.surfaceRaised, borderRadius: BorderRadius.circular(18), border: Border.all(color: moody.stroke)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: moody.stroke),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, this.icon, this.dot, required this.label, this.hint, required this.count, required this.onTap});

  final IconData? icon;
  final Color? dot;
  final String label;
  final String? hint;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return InkWell(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            if (icon != null)
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: moody.surfaceSunken, borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 17, color: moody.textSecondary),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Container(width: 11, height: 11, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: label),
                    if (hint != null) TextSpan(text: '  · $hint', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w600)),
                  ],
                ),
                style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
              ),
            ),
            Text('$count', style: AppText.pill.copyWith(color: moody.textMuted)),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: moody.textMuted),
          ],
        ),
      ),
    );
  }
}
