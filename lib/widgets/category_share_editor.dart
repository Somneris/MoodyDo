// Qué hace: editor visual de las categorías: barra de proporción, un deslizador por
//   categoría que reparte el resto para sumar 100 %, añadir y archivar.
// Usado por: screens/onboarding_screen.dart, screens/profile_screen.dart
// Depende de: algorithm/category_rules.dart, models/category.dart,
//   widgets/ui_kit.dart, theme/app_theme.dart
// Notas: no guarda nada; avisa de cada cambio con la lista completa.
import 'package:flutter/material.dart';

import '../algorithm/category_rules.dart';
import '../models/category.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

class CategoryShareEditor extends StatefulWidget {
  const CategoryShareEditor({
    super.key,
    required this.categories,
    required this.onChanged,
    this.onOpen,
  });

  final List<CategoryPreference> categories;
  final ValueChanged<List<CategoryPreference>> onChanged;

  /// Abre el detalle de una categoría, si se usa dentro de Perfil.
  final ValueChanged<String>? onOpen;

  @override
  State<CategoryShareEditor> createState() => _CategoryShareEditorState();
}

class _CategoryShareEditorState extends State<CategoryShareEditor> {
  final _newName = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  void _add() {
    final next = CategoryRules.add(widget.categories, _newName.text);
    if (next == null) {
      setState(() {
        _error = CategoryRules.active(widget.categories).length >= CategoryRules.maxActive
            ? 'Puedes tener hasta ${CategoryRules.maxActive} categorías.'
            : 'Escribe un nombre que no esté en la lista.';
      });
      return;
    }
    _newName.clear();
    setState(() => _error = null);
    widget.onChanged(next);
  }

  void _archive(String name) {
    final next = CategoryRules.archive(widget.categories, name);
    if (next == null) {
      setState(() => _error = 'Necesitas al menos ${CategoryRules.minActive} categorías.');
      return;
    }
    setState(() => _error = null);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final active = CategoryRules.active(widget.categories);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          key: const ValueKey('share-bar'),
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 14,
            child: Row(
              children: [
                for (final category in active)
                  if (category.sharePercent > 0)
                    Expanded(
                      flex: category.sharePercent,
                      child: AnimatedContainer(
                        duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
                        color: TaskLabels.categoryColor(category.name),
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final category in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: TaskLabels.categoryColor(category.name),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        onTap: widget.onOpen == null ? null : () => widget.onOpen!(category.name),
                        child: Text(
                          category.name,
                          key: ValueKey('category-open-${category.name}'),
                          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    Text(
                      '${category.sharePercent} %',
                      key: ValueKey('share-${category.name}'),
                      style: AppText.pill.copyWith(color: moody.textPrimary),
                    ),
                    if (active.length > CategoryRules.minActive)
                      IconButton(
                        key: ValueKey('archive-${category.name}'),
                        tooltip: 'Archivar',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _archive(category.name),
                        icon: Icon(Icons.close_rounded, size: 18, color: moody.textMuted),
                      ),
                  ],
                ),
                Slider(
                  key: ValueKey('share-slider-${category.name}'),
                  value: category.sharePercent.toDouble(),
                  max: 100,
                  divisions: 100,
                  activeColor: TaskLabels.categoryColor(category.name),
                  onChanged: (value) => widget.onChanged(
                    CategoryRules.setShare(widget.categories, category.name, value.round()),
                  ),
                ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('category-add-field'),
                controller: _newName,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _add(),
                decoration: const InputDecoration(isDense: true, hintText: 'Añadir otra categoría'),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filledTonal(
              key: const ValueKey('category-add'),
              tooltip: 'Añadir categoría',
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_error!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
          ),
      ],
    );
  }
}
