// Qué hace: Tarjetas del Perfil y sección editable con lápiz, Guardar y Cancelar.
// Usado por: screens/profile_screen.dart
// Depende de: theme/app_theme.dart, widgets/ui_kit.dart
// Notas: El borrador vive en la sección y se descarta al cancelar.
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Tarjeta de sección del Perfil, en modo consulta.
class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
  });

  final String title;
  final IconData? icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MoodyCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: AppColors.electricBlue),
                    const SizedBox(width: 8),
                  ],
                  Expanded(child: Text(title, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15))),
                  ?trailing,
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.only(right: 6), child: child),
          ],
        ),
      ),
    );
  }
}

/// Encabezado que indica de dónde sale lo que viene debajo.
class SourceHeader extends StatelessWidget {
  const SourceHeader({super.key, required this.title, required this.source, required this.color, required this.icon});

  final String title;
  final String source;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 8),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Text(title, style: AppText.sectionTitle.copyWith(color: context.moody.textPrimary, fontSize: 18)),
        TonalChip(label: source, color: color, icon: icon, dense: true),
      ],
    ),
  );
}

/// Sección que se consulta y, con el lápiz, se edita sola: las demás no cambian.
/// El borrador se descarta al cancelar y se guarda con [onSave].
class EditableSection<T> extends StatefulWidget {
  const EditableSection({
    super.key,
    required this.id,
    required this.title,
    required this.icon,
    required this.begin,
    required this.viewBuilder,
    required this.editBuilder,
    required this.onSave,
    this.note,
    this.canSave,
  });

  /// Identifica los botones de la sección: `edit-<id>`, `save-<id>`, `cancel-<id>`.
  final String id;
  final String title;
  final IconData icon;

  /// Copia de trabajo al empezar a editar.
  final T Function() begin;
  final WidgetBuilder viewBuilder;
  final Widget Function(BuildContext context, T draft, ValueChanged<T> change) editBuilder;

  /// Guarda y devuelve `true` si salió bien; si falla, sigue en edición.
  final Future<bool> Function(T draft) onSave;
  final String? note;
  final bool Function(T draft)? canSave;

  @override
  State<EditableSection<T>> createState() => _EditableSectionState<T>();
}

class _EditableSectionState<T> extends State<EditableSection<T>> {
  bool _editing = false;
  bool _saving = false;
  late T _draft;

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await widget.onSave(_draft);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _editing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final valid = widget.canSave?.call(_editing ? _draft : widget.begin()) ?? true;
    return ProfileCard(
      title: widget.title,
      icon: widget.icon,
      trailing: _editing
          ? null
          : IconButton(
              key: ValueKey('edit-${widget.id}'),
              tooltip: 'Editar ${widget.title.toLowerCase()}',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() {
                _draft = widget.begin();
                _editing = true;
              }),
              icon: Icon(Icons.edit_rounded, size: 17, color: moody.textMuted),
            ),
      child: AnimatedSize(
        duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _editing
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.note != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(widget.note!, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12)),
                    ),
                  widget.editBuilder(context, _draft, (next) => setState(() => _draft = next)),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    children: [
                      TextButton(
                        key: ValueKey('cancel-${widget.id}'),
                        onPressed: _saving ? null : () => setState(() => _editing = false),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        key: ValueKey('save-${widget.id}'),
                        onPressed: _saving || !valid ? null : _save,
                        child: const Text('Guardar'),
                      ),
                    ],
                  ),
                ],
              )
            : SizedBox(width: double.infinity, child: widget.viewBuilder(context)),
      ),
    );
  }
}
