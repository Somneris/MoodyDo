// Qué hace: 8 · Listas (LIS1): por resolver, todas, Notas, importantes,
//   reprogramadas y cada categoría.
// Usado por: pantallas/agenda/pantallas/pantalla_agenda.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   comun/navegacion/dentro_de_agenda.dart, estado/controlador_de_la_app.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   servicios/vibracion.dart, paquete provider
import '../../cuenta/pantallas/editar_preferencias.dart' show RoutinesScreen;
import '../../../comun/diseno/superficies.dart';
import '../../../comun/navegacion/dentro_de_agenda.dart';
import '../../../comun/componentes/pagina_de_lista.dart';
import 'package:flutter/material.dart';
import '../../completar/pantallas/lista_de_atrasadas.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../servicios/vibracion.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import 'lista_de_categoria.dart';
import 'notas.dart';
import 'todas_importantes_y_reprogramadas.dart';

class ListsScreen extends StatelessWidget {
  const ListsScreen({super.key});

  void _open(BuildContext context, Widget page) => Navigator.of(context).push(pageRoute<void>(context, (_) => page));

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final pastDue = controller.tasks.where((task) => controller.isPastDue(task) && !task.isNote).toList();
    final all = controller.tasks.where((task) => task.isActive && !task.isNote && controller.inLists(task)).length;
    return ListPage(
      backKey: const ValueKey('lists-back'),
      title: 'Listas',
      canAdd: true,
      children: [
        SizedBox(height: context.px(6)),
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
                    key: const ValueKey('lists-routines'),
                    icon: Icons.repeat_rounded,
                    color: const Color(0xFF17A2B8),
                    label: 'Rutinas',
                    hint: 'lo que se repite',
                    count: controller.routines.length,
                    onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const RoutinesScreen())),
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
                      count: controller.tasks.where((task) => task.isActive && task.category == category && controller.inLists(task)).length,
                      onTap: () => _open(context, CategoryListScreen(category: category)),
                    ),
                ],
              ),
      ],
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
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xFFFFA51F), Color(0xFFFF7F1F)]),
        boxShadow: [BoxShadow(color: const Color(0xFFFF8A1F).withValues(alpha: .4), blurRadius: context.px(14), spreadRadius: -context.px(4), offset: Offset(0, context.px(3)))],
      ),
      child: Material(
        type: MaterialType.transparency,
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
                Icon(Icons.error_rounded, color: Colors.white, size: context.px(14)),
                SizedBox(width: context.px(8)),
                Expanded(child: Text('Por resolver', style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(11), fontWeight: FontWeight.w900))),
                Text('$count', style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(11), fontWeight: FontWeight.w900)),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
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
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(18), boxShadow: MoodySurface.shadow(context)),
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
