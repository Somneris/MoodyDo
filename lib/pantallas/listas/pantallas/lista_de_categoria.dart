// Qué hace: 8 · Una categoría (LIS2, LIS2b): la luz de su color, filtros y grupos
//   Atrasadas, Próximas y Notas.
// Usado por: pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart
// Depende de: algoritmo/reglas_de_categorias.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   comun/navegacion/flujos.dart, estado/controlador_de_la_app.dart,
//   modelos/actividad.dart, pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/listas/pantallas/lo_que_moody_sabe_de_categoria.dart, paquete
//   provider
// Notas: Abajo lleva a lo que Moody sabe de ella
//   (lo_que_moody_sabe_de_categoria.dart).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../modelos/actividad.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../../algoritmo/reglas_de_categorias.dart';
import '../../cuenta/componentes/editor_de_categorias.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import 'lo_que_moody_sabe_de_categoria.dart';
import '../../../comun/componentes/pagina_de_lista.dart';

/// Qué se ve en una categoría.
enum _Filter { pending, done, all }

/// LIS2 · Una categoría: la luz de arriba toma su color. Filtros Pendientes,
/// Completadas y Todas; agrupada en Atrasadas, Próximas y Notas. Abajo, lo que
/// Moody sabe de ella.
class CategoryListScreen extends StatefulWidget {
  const CategoryListScreen({super.key, required this.category});

  final String category;

  @override
  State<CategoryListScreen> createState() => _CategoryListScreenState();
}

class _CategoryListScreenState extends State<CategoryListScreen> {
  _Filter _filter = _Filter.pending;
  late String _name = widget.category;

  Future<void> _edit(AppController controller) async {
    final categories = controller.profile.categories.isEmpty ? CategoryRules.defaults() : controller.profile.categories;
    final category = categories.where((c) => c.name.trim().toLowerCase() == _name.trim().toLowerCase()).firstOrNull;
    if (category == null) return;
    final result = await editCategory(context, categories, category, rename: controller.renameCategory);
    if (result == null || !mounted) return;
    final saved = await controller.savePlanningPreferences(controller.profile.copyWith(categories: result.categories));
    if (!mounted) return;
    AppFlows.showResult(context, saved.ok ? const ActionResult('Categoría guardada.') : saved);
    if (result.name == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _name = result.name!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final name = _name;
    final now = controller.now;
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final mine = controller.tasks.where((t) => t.category?.trim().toLowerCase() == name.trim().toLowerCase() && !t.isClosed).toList();
    final pending = mine.where((t) => !t.isCompleted).toList();
    final doneWeek = mine.where((t) => t.isCompleted && (t.completedAt?.isAfter(monday) ?? false)).length;
    final shown = switch (_filter) {
      _Filter.pending => pending,
      _Filter.done => mine.where((t) => t.isCompleted).toList(),
      _Filter.all => mine,
    };
    final late = shown.where((t) => !t.isCompleted && controller.isPastDue(t)).toList();
    final undated = shown.where((t) => !t.isCompleted && (t.isNote || t.scheduledDate == null)).toList();
    final next = shown.where((t) => !late.contains(t) && !undated.contains(t)).toList()
      ..sort((a, b) => (a.scheduledStart ?? a.scheduledDate ?? now).compareTo(b.scheduledStart ?? b.scheduledDate ?? now));
    Widget group(String title, List<Task> tasks, {bool warn = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListGroupTitle(title, warn: warn),
        for (final task in tasks)
          ListRow(
            key: ValueKey('category-row-${task.id}'),
            task: task,
            warn: warn,
            line: task.isNote || task.scheduledDate == null ? 'Sin fecha ni hora' : TaskLabels.when(task),
            onTap: () => AppFlows.openTask(context, task),
          ),
      ],
    );
    return ListPage(
      key: const ValueKey('category-list'),
      title: name,
      subtitle: '${pending.length} ${pending.length == 1 ? 'pendiente' : 'pendientes'} · $doneWeek ${doneWeek == 1 ? 'completada' : 'completadas'} esta semana',
      color: TaskLabels.categoryColor(name),
      // El lápiz: nombre, icono y color, sin salir de la lista.
      trailing: IconButton(
        key: const ValueKey('category-edit'),
        tooltip: 'Editar la categoría',
        onPressed: () => _edit(controller),
        icon: Icon(Icons.edit_rounded, color: Colors.white, size: context.px(14)),
      ),
      children: [
        // `.fchips`: los filtros, sobre la luz.
        Padding(
          padding: EdgeInsets.only(left: context.px(10), bottom: context.px(8)),
          child: Wrap(
            spacing: context.px(5),
            children: [
              for (final (filter, label) in const [(_Filter.pending, 'Pendientes'), (_Filter.done, 'Completadas'), (_Filter.all, 'Todas')])
                Material(
                  color: _filter == filter ? Colors.white : Colors.white.withValues(alpha: .22),
                  shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: .35))),
                  child: InkWell(
                    key: ValueKey('category-filter-${filter.name}'),
                    customBorder: const StadiumBorder(),
                    onTap: () => setState(() => _filter = filter),
                    child: Padding(
                      padding: context.pad(9, 4, 9, 4),
                      child: Text(label, style: AppText.caption.copyWith(color: _filter == filter ? const Color(0xFF10141C) : Colors.white, fontWeight: FontWeight.w700, fontSize: context.px(10))),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: context.pad(6, 0, 6, 6),
          decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
          child: shown.isEmpty
              ? ListEmpty(
                  title: _filter == _Filter.done ? 'Nada completado aún' : 'Nada pendiente en $name',
                  message: 'Escribe una actividad en la barra y elige esta categoría.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (late.isNotEmpty) group('Atrasadas', late, warn: true),
                    if (next.isNotEmpty) group(_filter == _Filter.done ? 'Completadas' : 'Próximas', next),
                    if (undated.isNotEmpty) group('Notas', undated),
                  ],
                ),
        ),
        SizedBox(height: context.px(10)),
        Center(
          child: TextButton.icon(
            key: const ValueKey('category-insights'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: name))),
            icon: Icon(Icons.eco_rounded, size: context.px(12), color: AppColors.leafDeep),
            label: Text('Lo que Moody sabe de $name', style: AppText.pill.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
          ),
        ),
      ],
    );
  }
}
