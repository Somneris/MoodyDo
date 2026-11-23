// Qué hace: 10 · Categorías y prioridades (C&A2, C&A2b).
// Usado por: pantallas/s08_listas/categoria_lista.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/preferencias.dart
// Depende de: algorithm/category_rules.dart, models/category.dart,
//   pantallas/s00_lenguaje_visual/aviso_breve.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/category_style.dart,
//   services/haptics.dart, state/app_controller.dart
import 'package:flutter/material.dart';

import '../../algorithm/category_rules.dart';
import '../../models/category.dart';
import '../../services/category_style.dart';
import '../../services/haptics.dart';
import '../../state/app_controller.dart' show ActionResult;
import '../s00_lenguaje_visual/aviso_breve.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';

/// C&A2 · Categorías y prioridades: se ordenan arrastrando (la primera es la
/// más importante para ti). Cada una con su icono y su color. Tocar una o
/// «Nueva categoría» abre C&A2b.
///
/// El orden de la lista es la prioridad: ya no hay porcentajes.
class CategoryOrderEditor extends StatelessWidget {
  const CategoryOrderEditor({super.key, required this.categories, required this.onChanged, this.onRename, this.onEdited});

  /// Se creó, cambió o quitó una categoría (no solo el orden).
  final ValueChanged<List<CategoryPreference>>? onEdited;

  final List<CategoryPreference> categories;
  final ValueChanged<List<CategoryPreference>> onChanged;

  /// Cambiar el nombre toca también sus actividades: lo hace quien lo usa.
  final Future<ActionResult> Function(String from, String to)? onRename;

  void _reorder(int from, int to) {
    final active = [...CategoryRules.active(categories)];
    final archived = categories.where((c) => c.archived).toList();
    final moved = active.removeAt(from);
    active.insert(to, moved);
    Haptics.selection();
    onChanged([...active, ...archived]);
  }

  Future<void> _edit(BuildContext context, CategoryPreference? category) async {
    final result = await editCategory(context, categories, category, rename: onRename);
    if (result == null) return;
    onChanged(result.categories);
    onEdited?.call(result.categories);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final active = CategoryRules.active(categories);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: Superficie.sombra(context)),
          clipBehavior: Clip.antiAlias,
          child: ReorderableListView(
            key: const ValueKey('category-order'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            // El índice nuevo ya viene ajustado por el elemento que se quita.
            onReorderItem: _reorder,
            children: [
              for (final (i, category) in active.indexed)
                Material(
                  key: ValueKey('category-row-${category.name}'),
                  color: Superficie.de(context),
                  child: InkWell(
                    onTap: () => _edit(context, category),
                    child: Container(
                      padding: context.pad(11, 9, 6, 9),
                      decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: moody.textPrimary.withValues(alpha: .08)))),
                      child: Row(
                        children: [
                          Container(
                            width: context.px(22),
                            height: context.px(22),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: Superficie.marcada(context), borderRadius: BorderRadius.circular(context.px(7))),
                            child: Text('${i + 1}', key: ValueKey('category-rank-${category.name}'), style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(10.5))),
                          ),
                          SizedBox(width: context.px(9)),
                          Icon(CategoryStyle.iconFor(category), size: context.px(14), color: CategoryStyle.colorFor(category)),
                          SizedBox(width: context.px(6)),
                          Expanded(child: Text(category.name, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)))),
                          Container(width: context.px(10), height: context.px(10), decoration: BoxDecoration(shape: BoxShape.circle, color: CategoryStyle.colorFor(category))),
                          ReorderableDragStartListener(
                            index: i,
                            child: Padding(
                              padding: context.pad(10, 4, 8, 4),
                              child: Icon(Icons.drag_handle_rounded, key: ValueKey('category-drag-${category.name}'), size: context.px(16), color: moody.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: context.px(10)),
        if (active.length < CategoryRules.maxActive)
          MoodyButton.secondary(key: const ValueKey('category-new'), label: '+ Nueva categoría', onPressed: () => _edit(context, null)),
      ],
    );
  }
}

/// Abre C&A2b y aplica lo elegido sobre [categories]. Devuelve la lista nueva y
/// el nombre (`null` si se quitó), o `null` si se cerró.
Future<({List<CategoryPreference> categories, String? name})?> editCategory(
  BuildContext context,
  List<CategoryPreference> categories,
  CategoryPreference? category, {
  Future<ActionResult> Function(String from, String to)? rename,
}) async {
  final result = await showCategorySheet(context, category: category, canArchive: category != null && CategoryRules.active(categories).length > CategoryRules.minActive);
  if (result == null) return null;
  if (result.archive && category != null) {
    final next = CategoryRules.archive(categories, category.name);
    return next == null ? null : (categories: next, name: null);
  }
  var next = categories;
  var name = category?.name ?? result.name.trim();
  if (category == null) {
    final added = CategoryRules.add(categories, result.name);
    if (added == null) return null;
    next = added;
  } else {
    final wanted = result.name.trim();
    if (wanted.isNotEmpty && wanted != category.name && rename != null) {
      final renamed = await rename(category.name, wanted);
      if (!renamed.ok) {
        if (context.mounted) showBriefNotice(context, renamed.message, error: true);
        return null;
      }
      name = wanted;
      next = [for (final c in categories) c.name == category.name ? c.copyWith(name: wanted) : c];
    }
  }
  return (
    categories: [
      for (final c in next)
        if (c.name.trim().toLowerCase() == name.trim().toLowerCase()) c.copyWith(colorValue: result.color, icon: result.icon) else c,
    ],
    name: name,
  );
}

/// Lo que se eligió en C&A2b.
class CategoryEdit {
  const CategoryEdit({required this.name, required this.color, required this.icon, this.archive = false});

  final String name;
  final int color;
  final String icon;
  final bool archive;
}

/// C&A2b · Crear o editar una categoría: nombre (al crearla), icono y color.
/// El color se usa en la luz de su lista, en sus iconos y en el calendario.
Future<CategoryEdit?> showCategorySheet(BuildContext context, {CategoryPreference? category, bool canArchive = false}) => showModalBottomSheet<CategoryEdit>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Superficie.fondo(context),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(context.px(24)))),
  builder: (_) => _CategorySheet(category: category, canArchive: canArchive),
);

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({this.category, this.canArchive = false});

  final CategoryPreference? category;
  final bool canArchive;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late int _color = (widget.category == null ? CategoryStyle.palette.first : CategoryStyle.colorFor(widget.category!)).toARGB32();
  late String _icon = widget.category?.icon ?? CategoryStyle.defaultIcon(widget.category?.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = Color(_color);
    final creating = widget.category == null;
    final ready = !creating || _name.text.trim().isNotEmpty;
    Widget label(String text) => Padding(
      padding: EdgeInsets.only(top: context.px(12), bottom: context.px(6)),
      child: Text(text, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: context.pad(14, 10, 14, 16),
        child: Column(
          key: const ValueKey('category-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(creating ? 'Nueva categoría' : widget.category!.name, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(16))),
            ...[
              label('Nombre'),
              TextField(
                key: const ValueKey('category-name'),
                controller: _name,
                autofocus: creating,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Por ejemplo, Deporte'),
              ),
            ],
            label('Icono'),
            Wrap(
              spacing: context.px(6),
              runSpacing: context.px(6),
              children: [
                for (final entry in CategoryStyle.icons.entries)
                  InkWell(
                    key: ValueKey('icon-${entry.key}'),
                    borderRadius: BorderRadius.circular(context.px(10)),
                    onTap: () => setState(() => _icon = entry.key),
                    child: Container(
                      width: context.px(30),
                      height: context.px(30),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(context.px(10)),
                        color: entry.key == _icon ? color.withValues(alpha: .18) : Superficie.de(context),
                        border: Border.all(color: entry.key == _icon ? color : moody.stroke, width: entry.key == _icon ? 1.6 : 1),
                      ),
                      child: Icon(entry.value, color: entry.key == _icon ? color : moody.textSecondary, size: context.px(15)),
                    ),
                  ),
              ],
            ),
            label('Color'),
            Wrap(
              spacing: context.px(8),
              runSpacing: context.px(8),
              children: [
                for (var i = 0; i < CategoryStyle.palette.length; i++)
                  InkWell(
                    key: ValueKey('color-$i'),
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = CategoryStyle.palette[i].toARGB32()),
                    child: Container(
                      width: context.px(24),
                      height: context.px(24),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: CategoryStyle.palette[i],
                        border: Border.all(color: CategoryStyle.palette[i].toARGB32() == _color ? moody.textPrimary : Colors.transparent, width: 2.5),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: context.px(16)),
            MoodyButton(
              key: const ValueKey('style-apply'),
              label: creating ? 'Crear' : 'Guardar',
              onPressed: ready ? () => Navigator.pop(context, CategoryEdit(name: _name.text, color: _color, icon: _icon)) : null,
            ),
            if (widget.canArchive)
              MoodyButton.link(
                key: const ValueKey('category-archive'),
                label: 'Quitar esta categoría',
                onPressed: () => Navigator.pop(context, CategoryEdit(name: widget.category!.name, color: _color, icon: _icon, archive: true)),
              ),
          ],
        ),
      ),
    );
  }
}
