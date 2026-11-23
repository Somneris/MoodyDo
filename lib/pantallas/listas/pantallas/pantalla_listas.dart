// Qué hace: 8 · Listas (LIS1): por resolver, todas, Notas, importantes,
//   reprogramadas y cada categoría.
// Usado por: pantallas/agenda/pantallas/pantalla_agenda.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/tema.dart,
//   estado/controlador_de_la_app.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   servicios/vibracion.dart, paquete provider
import 'package:flutter/material.dart';
import '../../completar/pantallas/lista_de_atrasadas.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../servicios/vibracion.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import 'lista_de_categoria.dart';
import 'notas.dart';
import 'todas_importantes_y_reprogramadas.dart';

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
      body: LightStage.agenda(
        tone: StageTone.blue,
        band: LightStage.agendaBand(context),
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, context.px(16), 16, 32 + MediaQuery.paddingOf(context).bottom),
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
              SizedBox(height: context.px(14)),
              if (pastDue.isNotEmpty)
                _WarnRow(
                  count: pastDue.length,
                  onTap: () => resolveOverdueList(context),
                ),
              _Group(
                children: [
                  _Row(
                    key: const ValueKey('lists-all'),
                    icon: Icons.view_agenda_rounded,
                    color: AppColors.electricBlue,
                    label: 'Todas',
                    count: all,
                    onTap: () => _open(context, const AllActivitiesScreen()),
                  ),
                  _Row(
                    key: const ValueKey('quick-notes'),
                    icon: Icons.sticky_note_2_rounded,
                    color: const Color(0xFF8660EE),
                    label: 'Notas',
                    hint: 'cosas sin fecha',
                    count: controller.notes.length,
                    onTap: () => _open(context, const NotesScreen()),
                  ),
                  _Row(
                    key: const ValueKey('quick-important'),
                    icon: Icons.flag_rounded,
                    color: AppColors.red,
                    label: 'Importantes',
                    count: ImportantScreen.activeOf(controller).where((task) => task.importance == 3).length,
                    onTap: () => _open(context, const ImportantScreen()),
                  ),
                  _Row(
                    key: const ValueKey('quick-rescheduled'),
                    icon: Icons.update_rounded,
                    color: AppColors.amber,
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
                      icon: TaskLabels.categoryIcon(category),
                      color: TaskLabels.categoryColor(category),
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
  const _Row({super.key, required this.icon, required this.color, required this.label, this.hint, required this.count, required this.onTap});

  final IconData icon;
  final Color color;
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
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: color),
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
