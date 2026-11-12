// Qué hace: Editor de categorías: porcentajes exactos con su total, barra de
//   distribución, color e icono, añadir y quitar.
// Usado por: screens/onboarding_screen.dart, screens/profile_screen.dart
// Depende de: algorithm/category_rules.dart, models/category.dart,
//   services/category_style.dart, theme/app_theme.dart
// Notas: No guarda nada; avisa de cada cambio.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../algorithm/category_rules.dart';
import '../models/category.dart';
import '../services/category_style.dart';
import '../theme/app_theme.dart';

/// Editor de categorías con porcentajes exactos: se escriben o se ajustan de 5
/// en 5, y el total indica si falta o sobra para llegar a 100 %. Cada categoría
/// tiene su color y su icono.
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
  final Map<String, TextEditingController> _fields = {};
  String? _error;

  @override
  void dispose() {
    _newName.dispose();
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  TextEditingController _fieldFor(CategoryPreference category) {
    final field = _fields.putIfAbsent(category.name, TextEditingController.new);
    final text = '${category.sharePercent}';
    // Un campo vacío mientras se escribe equivale a 0: no se rellena solo.
    if ((int.tryParse(field.text) ?? 0) != category.sharePercent) {
      field.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    }
    return field;
  }

  void _setShare(String name, int value) {
    final share = value.clamp(0, 100);
    widget.onChanged([
      for (final category in widget.categories)
        category.name == name ? category.copyWith(sharePercent: share) : category,
    ]);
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

  Future<void> _editStyle(CategoryPreference category) async {
    final chosen = await showDialog<(int, String)>(
      context: context,
      builder: (_) => _StyleDialog(category: category),
    );
    if (chosen == null) return;
    widget.onChanged([
      for (final item in widget.categories)
        item.name == category.name ? item.copyWith(colorValue: chosen.$1, icon: chosen.$2) : item,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final active = CategoryRules.active(widget.categories);
    final total = active.fold<int>(0, (sum, category) => sum + category.sharePercent);
    final ok = total == 100;
    Color colorOf(CategoryPreference category) =>
        category.colorValue == null ? CategoryStyle.defaultColor(category.name) : Color(category.colorValue!);
    IconData iconOf(CategoryPreference category) =>
        CategoryStyle.icons[category.icon ?? CategoryStyle.defaultIcon(category.name)] ?? Icons.label_rounded;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Distribución: cada categoría con su parte, separadas por un espacio.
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
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        color: colorOf(category),
                      ),
                    ),
                if (total < 100) Expanded(flex: 100 - total, child: Container(color: moody.surfaceSunken)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded, size: 16, color: ok ? AppColors.leafDeep : AppColors.flame),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                ok
                    ? 'Suma 100 %'
                    : total < 100
                    ? 'Suma $total % · faltan ${100 - total} %'
                    : 'Suma $total % · sobran ${total - 100} %',
                key: const ValueKey('share-total'),
                textAlign: TextAlign.center,
                style: AppText.pill.copyWith(color: ok ? AppColors.leafDeep : AppColors.flame, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final category in active)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Tooltip(
                  message: 'Color e icono',
                  child: InkWell(
                    key: ValueKey('category-style-${category.name}'),
                    customBorder: const CircleBorder(),
                    onTap: () => _editStyle(category),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: colorOf(category).withValues(alpha: 0.16)),
                      child: Icon(iconOf(category), size: 18, color: colorOf(category)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: widget.onOpen == null ? null : () => widget.onOpen!(category.name),
                    child: Text(
                      category.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('share-minus-${category.name}'),
                  tooltip: 'Menos 5 %',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                  onPressed: category.sharePercent <= 0 ? null : () => _setShare(category.name, category.sharePercent - 5),
                  icon: const Icon(Icons.remove_rounded, size: 18),
                ),
                SizedBox(
                  width: 52,
                  child: TextField(
                    key: ValueKey('share-field-${category.name}'),
                    controller: _fieldFor(category),
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                    style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(isDense: true, suffixText: '%', contentPadding: EdgeInsets.symmetric(vertical: 8)),
                    onChanged: (text) => _setShare(category.name, int.tryParse(text) ?? 0),
                  ),
                ),
                IconButton(
                  key: ValueKey('share-plus-${category.name}'),
                  tooltip: 'Más 5 %',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                  onPressed: category.sharePercent >= 100 ? null : () => _setShare(category.name, category.sharePercent + 5),
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
                if (active.length > CategoryRules.minActive)
                  IconButton(
                    key: ValueKey('archive-${category.name}'),
                    tooltip: 'Quitar ${category.name}',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                    onPressed: () => _archive(category.name),
                    icon: Icon(Icons.close_rounded, size: 18, color: moody.textMuted),
                  )
                else
                  const SizedBox(width: 32),
              ],
            ),
          ),
        if (active.length < CategoryRules.maxActive)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('category-add-field'),
                    controller: _newName,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(isDense: true, hintText: 'Nueva categoría'),
                    onSubmitted: (_) => _add(),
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

/// Elegir el color y el icono de una categoría.
class _StyleDialog extends StatefulWidget {
  const _StyleDialog({required this.category});

  final CategoryPreference category;

  @override
  State<_StyleDialog> createState() => _StyleDialogState();
}

class _StyleDialogState extends State<_StyleDialog> {
  late int _color = widget.category.colorValue ?? CategoryStyle.defaultColor(widget.category.name).toARGB32();
  late String _icon = widget.category.icon ?? CategoryStyle.defaultIcon(widget.category.name);

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = Color(_color);
    return AlertDialog(
      title: Text(widget.category.name, textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < CategoryStyle.palette.length; i++)
                  InkWell(
                    key: ValueKey('color-$i'),
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = CategoryStyle.palette[i].toARGB32()),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: CategoryStyle.palette[i],
                        border: Border.all(
                          color: CategoryStyle.palette[i].toARGB32() == _color ? moody.textPrimary : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final entry in CategoryStyle.icons.entries)
                  InkWell(
                    key: ValueKey('icon-${entry.key}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _icon = entry.key),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: entry.key == _icon ? color.withValues(alpha: 0.18) : moody.surfaceSunken,
                      ),
                      child: Icon(entry.value, color: entry.key == _icon ? color : moody.textSecondary, size: 20),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          key: const ValueKey('style-apply'),
          onPressed: () => Navigator.pop(context, (_color, _icon)),
          child: const Text('Aceptar'),
        ),
      ],
    );
  }
}
